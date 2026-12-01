import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models.dart';
import 'ai_companions.dart';
import 'ai_detector.dart';
import 'record_store.dart';
import 'win32_ffi.dart';

/// 每秒采样一次，产出不可变快照，并把上一个 1000ms 记到它当时归属的应用上。
///
/// 数据方向是 Recorder -> UI：界面只读 [snapshot]，不反过来驱动采样。
/// 累加在内存里进行，有改动就置脏，每 [kSaveIntervalMs] 落一次盘；不传 store
/// 时完全不碰文件（单测和脚本用这种模式）。
class Recorder extends ChangeNotifier {
  Recorder({AiDetector? detector, this.store})
    : _detector = detector ?? AiDetector();

  final AiDetector _detector;

  /// 落盘层；为 null 时完全不碰文件（单测和脚本用这种模式）。
  final RecordStore? store;

  /// 落盘定时器，只负责把脏数据刷到磁盘。
  Timer? _saveTimer;

  /// 所有写盘串成一条链：并发调用不会互相覆盖，退出时的收尾也不会被跳过。
  Future<void> _saveChain = Future<void>.value();

  /// 脏数据代次：保存期间又有新累加时代次会变，据此决定是否清脏标记。
  int _dirtyGeneration = 0;

  /// 自动快照：每 5 分钟检查一次，输入增量超过 60 秒立即落盘。
  Timer? _snapshotTimer;
  int _inputMillisAtLastFlush = 0;

  /// 连续写盘失败次数；到阈值后界面显示「保存失败」，成功一次就清零。
  int _saveFailures = 0;
  bool _saveFailed = false;
  bool _closed = false;

  /// 1000ms 采样。
  Timer? _timer;

  /// 16ms 输入轮询，只维护两个时间戳，不碰累加。
  Timer? _pollTimer;

  bool _paused = false;

  // 两个独立信号源：键盘按下时刻、指针真实活动时刻（毫秒时间戳）。
  // 启动即置为 now，避免首个 tick 因为时间戳为 0 被误判成「已离开」。
  int _lastKeyDownMs = DateTime.now().millisecondsSinceEpoch;
  int _lastPointerActivityMs = DateTime.now().millisecondsSinceEpoch;

  // 指针位移缓冲：(时间戳, 像素位移)，只保留最近 kPointerWindowMs 的样本。
  final List<(int, int)> _pointerSamples = <(int, int)>[];
  int? _lastCursorX;
  int? _lastCursorY;

  /// 最近一帧的原始位移（未过滤），只给日志看。
  int _lastPointerFramePx = 0;

  // 每 10 秒一行的指针汇总：本段原始位移最大值、被丢弃帧数、有效帧数。
  int _ptrRawMax = 0;
  int _ptrDropped = 0;
  int _ptrAccepted = 0;
  int _ptrSummaryAt = 0;
  bool _dirty = false;

  DailyRecord _today = DailyRecord.empty();
  DashboardSnapshot _snapshot = DashboardSnapshot(
    today: DailyRecord.empty(),
    selfForeground: false,
  );

  // 上一 tick 的四元组：归属应用、归类、是否可累加、当时探测到的 exe 基名。
  String? _prevAppKey;
  String? _prevDisplayName;
  TickCategory _prevCategory = TickCategory.none;
  bool _prevTickable = false;
  String? _prevProcessName;

  /// 上一 tick 采样时所在的小时桶，结算时用它而不是结算时刻的小时。
  int _prevHour = 0;

  // 连续输入与番茄钟：复用 1 秒采样 tick，不新增 Timer。
  int _continuousTypingSeconds = 0;
  int _pomodoroFocusSeconds = 0;
  int _pomodoroRestSeconds = 0;
  int _pomodoroSegment = 0;
  void Function(String message)? onReminder;

  /// 界面语言切换后的外部通知（如托盘重建菜单）；由 main 注入。
  void Function(String lang)? onLanguageChanged;

  /// 集卡：已解锁的 AI 娘 appKey。问记娘永远在场，不写入解锁文件。
  Set<String> _unlockedCompanions = <String>{kCompanionHostId};

  /// 首次运行 v2.7 的历史回填是否已尝试过，避免每次刷新都读一遍文件。
  bool _unlockMigrationTried = false;

  /// 新解锁一位 AI 娘时通知界面播放「初次见面」欢迎语；由 HomePage 注入。
  void Function(String appKey)? onCompanionUnlocked;

  /// 只读快照，供 UI 过滤角色排与图鉴。
  Set<String> get unlockedCompanions =>
      Set<String>.unmodifiable(_unlockedCompanions);

  bool isCompanionUnlocked(String appKey) =>
      appKey == kCompanionHostId || _unlockedCompanions.contains(appKey);

  // 最近一个非本程序的前台窗口。只记信息，不做存活检测，退出后也不清空。
  OperationTarget? _target;
  int _lastExternalHwnd = 0;
  bool _wasSelfForeground = false;

  /// 自己的 exe 基名，用来识别“前台是本程序”；取不到就永远不命中。
  late final String? _selfAppKey = _resolveSelfAppKey();

  DashboardSnapshot get snapshot => _snapshot;

  bool get isPaused => _paused;

  /// 当前生效的配置。按钮改的是这一份，下一 tick 立刻按它判定。
  AppConfig get config => _detector.config;

  /// 有累加但还没落盘。
  bool get hasPendingWrites => _dirty;

  /// 已存在的形象文件（键为 idle/typing/waiting/away/paused）。
  Set<String> get avatarKeys => _avatarKeys;
  Set<String> _avatarKeys = <String>{};

  /// 某个状态对应的形象图完整路径；没有该文件时返回 null。
  String? avatarPathFor(String key) {
    final store = this.store;
    if (store == null || !_avatarKeys.contains(key)) return null;
    final file = kAvatarFiles[key];
    if (file == null) return null;
    return '${store.avatarsDirectory.path}${Platform.pathSeparator}$file';
  }

  /// 启动前调用一次：恢复今天已有的记录、读配置、顺手清理过期文件。
  Future<void> initialize() async {
    final store = this.store;
    debugPrint('[INIT] enter store=${store != null}');
    Logger.info('init', 'recorder step 1 enter store=${store != null}');
    if (store == null) {
      debugPrint('[INIT] exit: 没有 store，不落盘');
      return;
    }

    var configExisted = false;
    try {
      configExisted = await store.configFile.exists();
      debugPrint('[INIT] config.json existed=$configExisted');
      final config = await store.loadConfig();
      _detector.updateConfig(config);
      debugPrint('[INIT] 配置来源=${configExisted ? "读取已有" : "新建默认"} allow=${config.allowlist} exclude=${config.excludelist}');

      // 首次运行就把默认配置写出来，之后按钮改配置只是覆盖它。
      if (!configExisted) {
        await store.saveConfig(config);
        final exists = await store.configFile.exists();
        final bytes = exists ? await store.configFile.length() : -1;
        debugPrint('[INIT] 默认配置已写入 exists=$exists bytes=$bytes');
      }
    } catch (error, stackTrace) {
      // 配置读写失败只影响本次运行内的默认值，绝不能连累今天的历史记录。
      debugPrint('[INIT] 配置载入失败 ${error.runtimeType}: $error');
      Logger.error('init', '配置载入失败（继续加载今日记录）', error, stackTrace);
    }

    try {
      final loaded = await store.load(formatDateKey(DateTime.now()));
      _today = loaded;
      _dirty = false;
      _inputMillisAtLastFlush = loaded.inputMillis;
      debugPrint('[INIT] 载入记录 date=${loaded.date} apps=${loaded.apps.length} input=${loaded.inputMillis} wait=${loaded.waitMillis} dirty=$_dirty');
      _checkNewestRecordMtime(store, loaded);
    } catch (error, stackTrace) {
      debugPrint('[INIT] 载入失败 ${error.runtimeType}: $error\n$stackTrace');
      // 原始异常写进日志：继续以空数据启动，不弹框、不退出。
      Logger.error('init', 'recorder 载入失败（原始异常）', error, stackTrace);
      _today = DailyRecord.empty();
      _dirty = false;
    }

    // 集卡：先恢复已解锁名单，再扫头像。读失败不影响启动。
    try {
      final saved = await store.loadCompanionUnlocks();
      _unlockedCompanions = <String>{
        kCompanionHostId,
        ...saved.where(kCompanionSpecs.containsKey),
      };
    } catch (error) {
      Logger.warn('recorder', '恢复 AI 娘解锁名单失败 $error');
    }

    await _scanAvatars(store);
    unawaited(_prune(store));
    unawaited(_pruneLogsByMtime(store));
    debugPrint('[INIT] exit');
  }

  /// 启动自检：最新日文件的 mtime 早于最后累计时刻时记一行 WARN，不做处理。
  void _checkNewestRecordMtime(RecordStore store, DailyRecord loaded) {
    try {
      final dir = store.recordsDirectory;
      if (!dir.existsSync()) return;
      File? newest;
      DateTime? newestMtime;
      for (final entity in dir.listSync()) {
        if (entity is! File ||
            !entity.uri.pathSegments.last.endsWith('.json')) {
          continue;
        }
        final mtime = entity.statSync().modified;
        if (newestMtime == null || mtime.isAfter(newestMtime)) {
          newest = entity;
          newestMtime = mtime;
        }
      }
      if (newest == null || newestMtime == null) return;
      var lastHour = -1;
      for (var hour = 0; hour < loaded.hourlyInput.length; hour++) {
        if (loaded.hourlyInput[hour] > 0 || loaded.hourlyWait[hour] > 0) {
          lastHour = hour;
        }
      }
      if (lastHour < 0) return;
      final now = DateTime.now();
      final moment = DateTime(now.year, now.month, now.day, lastHour, 59, 59);
      if (newestMtime.isBefore(moment)) {
        Logger.warn(
          'recorder',
          '最新日文件 mtime 早于最后累计时刻 ${newest.path} '
          'mtime=$newestMtime 累计时刻=$moment',
        );
      }
    } catch (error) {
      Logger.warn('recorder', '检查最新日文件 mtime 失败 $error');
    }
  }

  /// 按修改时间清理过期日志；任何失败只记 WARN。
  Future<void> _pruneLogsByMtime(RecordStore store) async {
    try {
      final removed = await store.pruneLogsByMtime(
        kLogCleanupDays,
        kLogCleanupMaxFiles,
      );
      if (removed > 0) Logger.info('prune', '按修改时间清理日志 $removed 个');
    } catch (error) {
      Logger.warn('prune', '按修改时间清理日志失败 $error');
    }
  }

  /// 启动时只创建空目录并扫描已有图片，不内置任何素材。
  Future<void> _scanAvatars(RecordStore store) async {
    try {
      final dir = store.avatarsDirectory;
      if (!await dir.exists()) await dir.create(recursive: true);
      final found = <String>{};
      for (final entry in kAvatarFiles.entries) {
        if (await File('${dir.path}${Platform.pathSeparator}${entry.value}').exists()) {
          found.add(entry.key);
        }
      }
      _avatarKeys = found;
      debugPrint('[AVATAR] dir=${dir.path} found=${found.length}');
    } catch (error, stackTrace) {
      Logger.warn('avatar', '扫描形象目录失败 $error');
      Logger.debug('avatar', '$stackTrace');
    }
  }

  Future<void> _prune(RecordStore store) async {
    try {
      final removed = await store.pruneOlderThan(kRetentionDays);
      debugPrint(
        '[PRUNE] 清理完成 records=${removed.records} logs=${removed.logs}',
      );
      Logger.info(
        'prune',
        '清理完成 records=${removed.records} logs=${removed.logs}',
      );
    } catch (error, stackTrace) {
      debugPrint('[PRUNE] 清理失败 ${error.runtimeType}: $error\n$stackTrace');
      Logger.error('prune', '清理失败', error, stackTrace);
    }
  }

  void start() {
    _pollTimer ??= Timer.periodic(
      const Duration(milliseconds: kKeyPollIntervalMs),
      (_) => _pollInput(),
    );
    _timer ??= Timer.periodic(
      const Duration(milliseconds: kSampleIntervalMs),
      (_) => _tick(),
    );
    _saveTimer ??= Timer.periodic(
      const Duration(milliseconds: kSaveIntervalMs),
      (_) => unawaited(_flush()),
    );
    _snapshotTimer ??= Timer.periodic(
      const Duration(milliseconds: kSnapshotCheckMs),
      (_) => _checkSnapshot(),
    );
    // 先采一次，界面不用等满一秒。
    _tick();
  }

  void stop() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _timer?.cancel();
    _timer = null;
    _saveTimer?.cancel();
    _saveTimer = null;
    _snapshotTimer?.cancel();
    _snapshotTimer = null;
  }

  /// 每 5 分钟检查一次：距上次落盘的输入增量超过阈值就立即落盘。
  void _checkSnapshot() {
    if (_closed || store == null) return;
    if (_today.inputMillis - _inputMillisAtLastFlush <= kSnapshotInputDeltaMs) {
      return;
    }
    unawaited(_flush());
  }

  /// 关窗到托盘等场景的立即落盘。
  Future<void> flushNow() => _flush();

  /// 把脏数据写下去。所有写入都排进同一条链，退出收尾不会被在途保存跳过。
  Future<void> _flush() async {
    final store = this.store;
    if (store == null) return;
    if (!_dirty) return;
    final record = _today;
    final generation = _dirtyGeneration;
    try {
      await _saveRecord(record);
      // 保存期间如果又累加了新数据，脏标记必须保留给下一轮。
      if (generation == _dirtyGeneration) _dirty = false;
      _inputMillisAtLastFlush =
          _today.date == record.date ? _today.inputMillis : 0;
      if (_saveFailures != 0) {
        _saveFailures = 0;
        _saveFailed = false;
        _notifyIfOpen();
      }
      debugPrint('[FLUSH] 写完 dirty=$_dirty');
    } catch (error, stackTrace) {
      _saveFailures++;
      debugPrint('[FLUSH] 写失败 第$_saveFailures次 ${error.runtimeType}: $error\n$stackTrace（保留脏标记）');
      Logger.error(
        'recorder',
        '写盘失败 第$_saveFailures次，保留脏标记',
        error,
        stackTrace,
      );
      if (_saveFailures >= kSaveFailureNotice && !_saveFailed) {
        _saveFailed = true;
        _notifyIfOpen();
        Logger.warn('recorder', '连续写盘失败 $_saveFailures 次，界面提示保存失败');
      }
    }
  }

  /// 把一次保存排进写盘队列；上一个任务失败也不会打断后续任务。
  Future<void> _saveRecord(DailyRecord record) {
    final store = this.store;
    if (store == null) return Future<void>.value();
    final task = _saveChain.then((_) => store.save(record));
    _saveChain = task.then((_) {}, onError: (Object _) {});
    return task;
  }

  /// 备份恢复后从磁盘重新载入当天记录，丢弃内存里尚未落盘的旧值。
  Future<void> reloadToday() async {
    final store = this.store;
    if (store == null) return;
    final loaded = await store.load(formatDateKey(DateTime.now()));
    _today = loaded;
    _dirty = false;
    _dirtyGeneration++;
    _inputMillisAtLastFlush = loaded.inputMillis;
    _clearPrev();
    _notifyIfOpen();
  }

  /// 16ms 轮询：只看“有没有键按下”和“指针动没动”，不累加、不发通知。
  ///
  /// 暂停时直接返回：两个时间戳都冻结，但定时器本身不停。
  void _pollInput() {
    if (_paused) return;

    final now = DateTime.now().millisecondsSinceEpoch;

    // 只扫一遍按键表：anyKeyDownHit 返回非空即视为有键按下。
    if (Win32Ffi.anyKeyDownHit() != null) {
      _lastKeyDownMs = now;
    }

    final cursor = Win32Ffi.cursorPosition();
    if (cursor != null) {
      final lastX = _lastCursorX;
      final lastY = _lastCursorY;
      if (lastX != null && lastY != null) {
        final moved = (cursor.$1 - lastX).abs() + (cursor.$2 - lastY).abs();
        _lastPointerFramePx = moved;
        if (moved > _ptrRawMax) _ptrRawMax = moved;
        // 单帧不到 3px 直接丢，抖动不进累计。
        if (moved >= kPointerMinFramePx) {
          _pointerSamples.add((now, moved));
          _ptrAccepted++;
        } else {
          _ptrDropped++;
        }
      }
      _lastCursorX = cursor.$1;
      _lastCursorY = cursor.$2;
    }

    // 每个 tick 都把滑出窗口的样本剔掉，缓冲只保留最近 1 秒。
    final cutoff = now - kPointerWindowMs;
    while (_pointerSamples.isNotEmpty && _pointerSamples.first.$1 < cutoff) {
      _pointerSamples.removeAt(0);
    }

    var total = 0;
    for (final sample in _pointerSamples) {
      total += sample.$2;
    }
    if (total >= kPointerActivityPx) _lastPointerActivityMs = now;

    if (_ptrSummaryAt == 0) _ptrSummaryAt = now;
    if (now - _ptrSummaryAt >= 10000) {
      if (kDebugMode) {
        debugPrint(
          '[PTR] 10s rawMax=$_ptrRawMax dropped=$_ptrDropped'
          ' accepted=$_ptrAccepted window=$total',
        );
      }
      _ptrRawMax = 0;
      _ptrDropped = 0;
      _ptrAccepted = 0;
      _ptrSummaryAt = now;
    }
  }

  /// 暂停期间不采样、不累加，状态位固定「已暂停」。
  void setPaused(bool value) {
    if (_paused == value) return;
    _paused = value;
    _tick();
  }

  /// 加入允许名单：本次运行内立即生效。
  void allowApp(String appKey) {
    if (appKey.isEmpty) return;
    _applyConfig(_detector.config.allow(appKey));
  }

  /// 排除：优先级高于自定义加入和内置名单。
  void excludeApp(String appKey) {
    if (appKey.isEmpty) return;
    _applyConfig(_detector.config.exclude(appKey));
  }

  /// 取消排除。
  void unexcludeApp(String appKey) {
    if (appKey.isEmpty) return;
    _applyConfig(_detector.config.unexclude(appKey));
  }

  /// 新增一条窗口绑定。
  void addWindowBinding(WindowBinding binding) =>
      _applyConfig(_detector.config.addWindowBinding(binding));

  /// 删除指定下标的窗口绑定。
  void removeWindowBindingAt(int index) =>
      _applyConfig(_detector.config.removeWindowBindingAt(index));

  /// 开机自启开关；关闭时连带关掉静默与隐藏托盘。
  void setAutostart(bool enabled) =>
      _applyConfig(_detector.config.withAutostart(enabled));

  /// 静默启动开关；依赖自启。
  void setSilentStart(bool enabled) =>
      _applyConfig(_detector.config.withSilentStart(enabled));

  /// 隐藏托盘开关；依赖静默启动。
  void setHideTrayIcon(bool hidden) =>
      _applyConfig(_detector.config.withHideTrayIcon(hidden));

  /// 引导完成标记，写完立即落盘。
  void setHasCompletedOnboarding(bool done) =>
      _applyConfig(_detector.config.copyWith(hasCompletedOnboarding: done));

  /// 退出/卸载前把内存里的数据与配置刷到磁盘；不删除任何文件。
  Future<void> flushForExit() async {
    await _persistConfig(_detector.config);
    await _flush();
  }

  /// 每个 tick 一行，三条分支都打，前台是谁、怎么归类一目了然。
  void _logTick(
    int nowMs,
    TickCategory category,
    String? appKey,
    String? processKey,
  ) {
    if (!kDebugMode) return;
    debugPrint(
      '[TICK] now=$nowMs keyAgeMs=${nowMs - _lastKeyDownMs}'
      ' ptrAgeMs=${nowMs - _lastPointerActivityMs} ptrRaw=$_lastPointerFramePx'
      ' cat=${category.name} appKey=$appKey proc=${processKey ?? "-"}',
    );
  }

  /// 收尾过程中可能已经 dispose，避免对着已销毁的 notifier 发通知。
  void _notifyIfOpen() {
    if (_closed) return;
    notifyListeners();
  }

  /// 调整打字判定阈值（500~5000ms），立即生效并落盘。
  void setTypingThreshold(int millis) {
    final value = millis.clamp(kTypingMinMs, kTypingMaxMs);
    if (value == _detector.config.typingThresholdMs) return;
    _applyConfig(_detector.config.copyWith(typingThresholdMs: value));
  }

  /// 调整小贴士轮播间隔（3~60 秒），立即生效并落盘。
  void setTipRotationSec(int seconds) {
    final value = seconds.clamp(kTipRotationMinSec, kTipRotationMaxSec);
    if (value == _detector.config.tipRotationSec) return;
    _applyConfig(_detector.config.copyWith(tipRotationSec: value));
  }

  /// 切换界面语言，立即通知界面并落盘。
  void setLang(String value) {
    if (value == _detector.config.lang) return;
    _applyConfig(_detector.config.copyWith(lang: value));
    onLanguageChanged?.call(value);
  }

  // --- 彩蛋计数与标记 -----------------------------------------------------
  void incrementLaunchCount() =>
      _applyConfig(_detector.config.copyWith(
        launchCount: _detector.config.launchCount + 1,
      ));

  void incrementSettingsOpenCount() =>
      _applyConfig(_detector.config.copyWith(
        settingsOpenCount: _detector.config.settingsOpenCount + 1,
      ));

  void incrementTipsShownCount() =>
      _applyConfig(_detector.config.copyWith(
        tipsShownCount: _detector.config.tipsShownCount + 1,
      ));

  void markSelfViewShown() =>
      _applyConfig(_detector.config.copyWith(eggSelfViewShown: true));

  void markAuthorNoteShown() =>
      _applyConfig(_detector.config.copyWith(eggAuthorNoteShown: true));

  void setInstallAt(String date) {
    if (_detector.config.installAt.isNotEmpty) return;
    _applyConfig(_detector.config.copyWith(installAt: date));
  }

  void addMilestone(String value) {
    final hit = _detector.config.milestonesHit;
    if (hit.contains(value)) return;
    _applyConfig(
      _detector.config.copyWith(milestonesHit: <String>[...hit, value]),
    );
  }

  void markEggFound(String id) {
    final found = _detector.config.eggFound;
    if (found.contains(id)) return;
    _applyConfig(_detector.config.copyWith(eggFound: <String>[...found, id]));
  }

  void markEggRevealed(List<String> ids) {
    final revealed = _detector.config.eggRevealed;
    final next = <String>{...revealed, ...ids}.toList()..sort();
    if (next.length == revealed.length) return;
    _applyConfig(_detector.config.copyWith(eggRevealed: next));
  }

  void resetEggRecords() => _applyConfig(
        _detector.config.copyWith(
          eggFound: const <String>[],
          eggRevealed: const <String>[],
          eggNightOwlSeen: false,
        ),
      );

  void markNightOwlSeen() {
    if (_detector.config.eggNightOwlSeen) return;
    _applyConfig(_detector.config.copyWith(eggNightOwlSeen: true));
  }

  void setRestRemindEnabled(bool value) =>
      _applyConfig(_detector.config.copyWith(restRemindEnabled: value));

  void setRestRemindMinutes(int value) => _applyConfig(
        _detector.config.copyWith(restRemindMinutes: value.clamp(20, 120)),
      );

  void setPomodoroEnabled(bool value) =>
      _applyConfig(_detector.config.copyWith(pomodoroEnabled: value));

  void setPomodoroMinutes(int value) => _applyConfig(
        _detector.config.copyWith(pomodoroMinutes: value.clamp(10, 60)),
      );

  void setDailyGoalMinutes(int value) => _applyConfig(
        _detector.config.copyWith(dailyGoalMinutes: value.clamp(30, 600)),
      );

  /// 网页端 AI 识别开关（读浏览器标题按白名单匹配，标题不落盘）。
  void setWebAiDetectionEnabled(bool value) => _applyConfig(
        _detector.config.copyWith(webAiDetectionEnabled: value),
      );

  /// 是否显示 AI 娘（小贴士台词由角色说出）。关闭后回到纯文本小贴士卡片。
  void setCompanionEnabled(bool value) {
    if (value == _detector.config.companionEnabled) return;
    _applyConfig(_detector.config.copyWith(companionEnabled: value));
  }

  /// 切换 Q 版 / 正常比例立绘。
  void setCompanionArtStyle(CompanionArtStyle style) {
    if (style == _detector.config.companionArtStyle) return;
    _applyConfig(_detector.config.copyWith(companionArtStyle: style));
  }

  /// 桌宠（试行）总开关。默认关闭；关闭时桌宠窗口立即收起。
  void setPetTrialEnabled(bool value) {
    if (value == _detector.config.petTrialEnabled) return;
    _applyConfig(_detector.config.copyWith(petTrialEnabled: value));
  }

  /// 选择桌宠动作模板；传 [kPetMotionAuto] 回到自动触发。
  void setPetMotionId(String id) {
    if (id == _detector.config.petMotionId) return;
    _applyConfig(_detector.config.copyWith(petMotionId: id));
  }

  /// 往桌面加 / 移走一只桌宠（问记娘不可移除）。
  void setPetRoster(String appKey, {required bool add}) {
    final next = _detector.config.withPet(appKey, add: add);
    if (identical(next, _detector.config)) return;
    _applyConfig(next);
  }

  /// 集卡首次迁移：解锁文件还不存在时，把已有历史记录里出现过的 AI 娘
  /// 静默解锁（不弹欢迎语），避免老用户升级后角色一夜之间全部消失。
  /// 之后严格只按运行期检测逐个解锁。
  Future<void> migrateCompanionUnlocks(List<DailyRecord> history) async {
    final store = this.store;
    if (store == null || _unlockMigrationTried) return;
    _unlockMigrationTried = true;
    try {
      if (await store.companionUnlockFile.exists()) return;
      final keys = <String>{..._unlockedCompanions};
      for (final day in history) {
        for (final app in day.apps.values) {
          if (kCompanionSpecs.containsKey(app.appKey)) keys.add(app.appKey);
        }
      }
      _unlockedCompanions = keys;
      await store.saveCompanionUnlocks(
        keys.where((String key) => key != kCompanionHostId),
      );
      _notifyIfOpen();
      Logger.info('companion', '首次迁移：按历史记录静默解锁 ${keys.length} 位');
    } catch (error) {
      Logger.warn('companion', '首次迁移解锁名单失败 $error');
    }
  }

  /// 首次检测到某 AI 软件时解锁对应角色；返回是否是「新」解锁。
  /// 未知 appKey / 没有角色的应用 / 问记娘一律不解锁。
  bool _tryUnlockCompanion(String? appKey) {
    if (appKey == null || appKey.isEmpty || appKey == kCompanionHostId) {
      return false;
    }
    if (!kCompanionSpecs.containsKey(appKey)) return false;
    if (_unlockedCompanions.contains(appKey)) return false;
    _unlockedCompanions.add(appKey);
    final store = this.store;
    if (store != null) {
      unawaited(
        store
            .saveCompanionUnlocks(
              _unlockedCompanions.where((String k) => k != kCompanionHostId),
            )
            .catchError((Object error) {
          Logger.warn('companion', '解锁记录落盘失败 $error');
        }),
      );
    }
    _notifyIfOpen();
    return true;
  }

  /// 某 AI 娘某画风的自定义图片路径；null 表示用内置立绘。
  /// 直接查文件系统，用户放进目录后刷新界面即生效，不需要额外缓存或重启。
  String? companionImageFor(String appKey, CompanionArtStyle style) =>
      store?.companionImagePath(appKey, style);

  /// 恢复某 AI 娘的内置形象（删掉本机两版自定义图片）。返回删除的文件数。
  int clearCompanionImagesFor(String appKey) =>
      store?.clearCompanionImages(appKey) ?? 0;

  /// 打开本机 AI 娘形象目录，方便用户放图 / 查看命名规则。
  Future<void> openCompanionsFolder() async {
    final dir = store?.companionsDirectory;
    if (dir == null) return;
    try {
      if (!await dir.exists()) await dir.create(recursive: true);
      await Process.start('explorer.exe', <String>[dir.path]);
    } catch (error) {
      Logger.warn('companion', '打开形象目录失败 $error');
    }
  }

  void setAppAlias(String appKey, String name) {
    final aliases = Map<String, String>.of(_detector.config.appAliases);
    if (name.trim().isEmpty) {
      aliases.remove(appKey);
    } else {
      aliases[appKey] = name.trim();
    }
    _applyConfig(_detector.config.copyWith(appAliases: aliases));
  }

  /// 复用采样 tick：输入累加，离开清零；到点发一次提醒并清零。
  void _updateRestAndPomodoro(TickCategory category, AppConfig config) {
    if (category == TickCategory.none) {
      _continuousTypingSeconds = 0;
      return;
    }
    if (_pomodoroRestSeconds > 0) {
      _pomodoroRestSeconds--;
      return;
    }
    if (category != TickCategory.input) return;
    _continuousTypingSeconds++;
    _pomodoroFocusSeconds++;
    if (config.restRemindEnabled &&
        _continuousTypingSeconds >= config.restRemindMinutes * 60) {
      _continuousTypingSeconds = 0;
      onReminder?.call('rest:${config.restRemindMinutes}');
    }
    if (config.pomodoroEnabled &&
        _pomodoroFocusSeconds >= config.pomodoroMinutes * 60) {
      _pomodoroSegment++;
      _pomodoroFocusSeconds = 0;
      _pomodoroRestSeconds = 5 * 60;
      onReminder?.call('pomodoro:$_pomodoroSegment');
    }
  }

  /// 切换主题（旧字段，v2.4 起外观由 [setSkin] 决定，保留避免旧调用失效）。
  void setThemeMode(AppThemeMode mode) {
    if (mode == _detector.config.themeMode) return;
    _applyConfig(_detector.config.copyWith(themeMode: mode));
  }

  /// 切换界面皮肤，立即落盘；外层 ListenableBuilder 会重建整棵 UI。
  void setSkin(AppSkin skin) {
    if (skin == _detector.config.skin) return;
    _applyConfig(_detector.config.copyWith(skin: skin));
  }

  /// 布局变化后由 main 注入，用来同步窗口尺寸与最小尺寸。
  void Function(AppLayout layout)? onLayoutChanged;

  /// 切换主界面排布，立即落盘并通知窗口层调整尺寸。
  void setLayout(AppLayout layout) {
    if (layout == _detector.config.layout) return;
    _applyConfig(_detector.config.copyWith(layout: layout));
    onLayoutChanged?.call(layout);
  }

  /// 调整离开判定阈值（30~600 秒），立即生效并落盘。
  void setAwayThreshold(int millis) {
    final value = millis.clamp(kAwayMinMs, kAwayMaxMs);
    if (value == _detector.config.awayThresholdMs) return;
    _applyConfig(_detector.config.copyWith(awayThresholdMs: value));
  }

  /// 按范围取聚合数据：今天直接用内存里的实时记录，其它范围读盘再合并。
  Future<RecordRange> loadRange(StatsRange range) async {
    final now = DateTime.now();
    if (range == StatsRange.today) {
      return RecordRange(
        total: _today,
        days: <DailyRecord>[_today],
      );
    }
    final store = this.store;
    if (store == null) {
      return RecordRange(total: _today, days: <DailyRecord>[_today]);
    }
    final from = switch (range) {
      StatsRange.week => now.subtract(Duration(days: now.weekday - 1)),
      StatsRange.month => DateTime(now.year, now.month, 1),
      StatsRange.today => now,
    };
    final rangeData = await store.loadRange(from, now);
    // 今天的文件可能落后于内存，用内存记录替换最后一天。
    if (rangeData.days.isNotEmpty) {
      final withoutToday = rangeData.days
          .where((d) => d.date != _today.date)
          .toList(growable: false);
      var total = DailyRecord(date: _today.date);
      for (final day in withoutToday) {
        total = total.merge(day);
      }
      total = total.merge(_today);
      return RecordRange(
        total: total,
        days: <DailyRecord>[...withoutToday, _today],
      );
    }
    return rangeData;
  }

  /// 导出最近 90 天的日记录到 CSV，返回文件完整路径；没有 store 时返回 null。
  /// 上一整周（周一至周日）的聚合，用于周报对比。
  Future<RecordRange> loadPreviousWeek() async {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final store = this.store;
    if (store == null) {
      return RecordRange(
        total: DailyRecord.empty(),
        days: const <DailyRecord>[],
      );
    }
    return store.loadRange(
      monday.subtract(const Duration(days: 7)),
      monday.subtract(const Duration(days: 1)),
    );
  }

  Future<String?> exportCsv() async {
    final store = this.store;
    if (store == null) return null;
    final now = DateTime.now();
    final from = now.subtract(const Duration(days: kRetentionDays - 1));
    final range = await store.loadRange(from, now);
    final days = <DailyRecord>[
      ...range.days.where((d) => d.date != _today.date),
      _today,
    ]..sort((a, b) => a.date.compareTo(b.date));

    final buffer = StringBuffer('date,appKey,name,inputMillis,waitMillis\n');
    for (final day in days) {
      for (final app in day.sortedApps) {
        final name = app.displayName.replaceAll('"', '""');
        buffer.writeln(
          '${day.date},${app.appKey},"$name",'
          '${app.inputMillis},${app.waitMillis}',
        );
      }
    }

    final home = Platform.environment['USERPROFILE'] ??
        Platform.environment['HOME'] ??
        Directory.current.path;
    final dir = Directory('$home${Platform.pathSeparator}Downloads');
    if (!await dir.exists()) await dir.create(recursive: true);
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = '${now.year}${two(now.month)}${two(now.day)}';
    final file = File(
      '${dir.path}${Platform.pathSeparator}aik_export_$stamp.csv',
    );
    await file.writeAsString(buffer.toString(), flush: true);
    return file.path;
  }

  void _applyConfig(AppConfig config) {
    _detector.updateConfig(config);
    unawaited(_persistConfig(config));
    notifyListeners();
  }

  Future<void> _persistConfig(AppConfig config) async {
    try {
      await store?.saveConfig(config);
    } catch (_) {
      // 配置写失败不影响本次运行内的判定。
    }
  }

  /// 收尾：停定时器 -> 把最后一段落盘 -> 真正释放。
  ///
  /// `ChangeNotifier.dispose` 的返回类型是 void，没法异步等它，所以这里另起
  /// 一个 Future 版本；退出流程 await 它，框架直接销毁时走 [dispose] 兜底。
  /// 落盘最多等 30 秒，超时就放弃这一次（文件是临时文件 + 改名，不会留半个
  /// JSON，脏标记还在，但进程已退出，最坏丢最后不到 15 秒的数据）。
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    stop();
    try {
      // 先冲一次脏数据，再等排队中的写盘全部收尾，避免退出时半截写入。
      await _flush().then((_) => _saveChain).timeout(
            const Duration(seconds: 30),
          );
      debugPrint('[CLOSE] 收尾完成 dirty=$_dirty');
    } on TimeoutException {
      debugPrint('[CLOSE] 落盘超过 30 秒，放弃本次写入 dirty=$_dirty');
    } catch (error, stackTrace) {
      debugPrint('[CLOSE] 收尾失败 ${error.runtimeType}: $error\n$stackTrace');
    }
  }

  @override
  void dispose() {
    // Flutter 侧的销毁路径：不能 await，交给 close() 走同一条收尾。
    unawaited(close());
    super.dispose();
  }

  /// 一个 tick 一个 try：单次失败只产出一份「读取失败」快照，定时器继续跑。
  void _tick() {
    if (_closed) return;
    DashboardSnapshot next;
    try {
      next = _buildSnapshot();
    } catch (error, stackTrace) {
      debugPrint('采样失败: $error\n$stackTrace');
      // 读失败就把上一 tick 的归属丢掉，避免下一 tick 把同一段 1000ms 记两次。
      _prevAppKey = null;
      _prevDisplayName = null;
      _prevCategory = TickCategory.none;
      _prevTickable = false;
      next = DashboardSnapshot(
        today: _today,
        selfForeground: false,
        target: _target,
        note: '读取失败',
      );
    }
    _snapshot = next;
    _notifyIfOpen();
  }

  DashboardSnapshot _buildSnapshot() {
    final now = DateTime.now();
    final dateKey = formatDateKey(now);
    if (_today.date != dateKey) {
      // 跨零点：先把上一段结算进旧的一天并落盘，再换新的空记录。
      _settlePrev();
      _clearPrev();
      final oldDay = _today;
      _today = DailyRecord.empty(now);
      _dirty = false;
      _dirtyGeneration++;
      _inputMillisAtLastFlush = 0;
      if (store != null) {
        unawaited(
          _saveRecord(oldDay).catchError((Object error, StackTrace stackTrace) {
            Logger.warn('recorder', '跨零点落盘旧记录失败 $error');
          }),
        );
      }
    } else {
      // a. 结算上一 tick：固定 1000ms，只进一个桶。
      _settlePrev();
    }

    if (_paused) {
      _clearPrev();
      _logTick(now.millisecondsSinceEpoch, TickCategory.none, null, null);
      return DashboardSnapshot(
        today: _today,
        status: statusFor(
          nowMs: now.millisecondsSinceEpoch,
          lastKeyDownMs: _lastKeyDownMs,
          lastPointerActivityMs: _lastPointerActivityMs,
          paused: true,
          selfForeground: false,
          inWhitelist: false,
          typingThresholdMs: _detector.config.typingThresholdMs,
          awayThresholdMs: _detector.config.awayThresholdMs,
        ),
        selfForeground: false,
        target: _target,
      );
    }

    // b. 采样：日期、前台窗口、PID、进程名、空闲毫秒。
    final hwnd = Win32Ffi.foregroundWindow();
    final pid = hwnd == 0 ? 0 : Win32Ffi.windowProcessId(hwnd);
    final processKey = pid == 0 ? null : Win32Ffi.processKey(pid);

    if (processKey != null && _selfAppKey != null && processKey == _selfAppKey) {
      // 本程序刚拿到焦点：只在这一刻读一次上一个前台窗口的标题。
      if (!_wasSelfForeground) _captureTargetTitle();
      _wasSelfForeground = true;
      _clearPrev();
      _logTick(now.millisecondsSinceEpoch, TickCategory.none, null, processKey);
      return DashboardSnapshot(
        today: _today,
        status: statusFor(
          nowMs: now.millisecondsSinceEpoch,
          lastKeyDownMs: _lastKeyDownMs,
          lastPointerActivityMs: _lastPointerActivityMs,
          paused: false,
          selfForeground: true,
          inWhitelist: true,
          typingThresholdMs: _detector.config.typingThresholdMs,
          awayThresholdMs: _detector.config.awayThresholdMs,
        ),
        selfForeground: true,
        target: _target,
      );
    }
    _wasSelfForeground = false;

    // 任一非本程序的前台进程都能成为操作对象，这里不看白名单。
    if (hwnd != 0 && processKey != null) {
      _lastExternalHwnd = hwnd;
      final current = _target;
      if (current == null ||
          current.appKey != processKey ||
          current.pid != pid) {
        _target = OperationTarget(
          appKey: processKey,
          processName: processKey,
          pid: pid,
        );
      }
    }

    final config = _detector.config;

    // 标题只在「有标题类绑定」或「浏览器窗口且开启网页识别」时读一次，
    // 用于绑定匹配和网页端 AI 识别；既不落盘也不进日志。
    // 浏览器判定同时看窗口类名，覆盖没列进名单的 Chromium/Gecko 分支
    // （Tabbit、夸克、Arc 等都是 Chrome_WidgetWin_1）。
    final windowClass =
        hwnd == 0 ? null : Win32Ffi.windowClassName(hwnd);
    String? titleForBinding;
    if (hwnd != 0 &&
        _detector.needsWindowTitle(processKey, windowClass: windowClass)) {
      titleForBinding = Win32Ffi.windowTitle(hwnd);
    }

    final detected = _detector.detect(
      processKey,
      windowTitle: titleForBinding,
      windowClass: windowClass,
    );

    // 集卡：只有真正在前台检测到对应 AI 软件时才解锁，且只触发一次。
    if (_tryUnlockCompanion(detected?.appKey)) {
      onCompanionUnlocked?.call(detected!.appKey);
    }

    // 两个时间戳各走各的来源：键盘来自 16ms 轮询的按下状态，指针来自
    // 1 秒窗口内的累计位移，不再共用一个变量。
    final category = classifyTick(
      nowMs: now.millisecondsSinceEpoch,
      lastKeyDownMs: _lastKeyDownMs,
      lastPointerActivityMs: _lastPointerActivityMs,
      paused: _paused,
      selfForeground: false,
      inWhitelist: detected != null,
      typingThresholdMs: config.typingThresholdMs,
      awayThresholdMs: config.awayThresholdMs,
      windowBindings: config.windowBindings,
      processKey: processKey,
      windowTitle: titleForBinding,
      excludedAppKeys: config.excludelist,
    );
    final status = statusFor(
      nowMs: now.millisecondsSinceEpoch,
      lastKeyDownMs: _lastKeyDownMs,
      lastPointerActivityMs: _lastPointerActivityMs,
      paused: false,
      selfForeground: false,
      inWhitelist: detected != null,
      typingThresholdMs: config.typingThresholdMs,
      awayThresholdMs: config.awayThresholdMs,
      windowBindings: config.windowBindings,
      processKey: processKey,
      windowTitle: titleForBinding,
      excludedAppKeys: config.excludelist,
    );

    _updateRestAndPomodoro(category, config);

    _logTick(
      now.millisecondsSinceEpoch,
      category,
      detected?.appKey,
      processKey,
    );

    // c. 更新 prev 四元组。
    _prevAppKey = detected?.appKey;
    _prevDisplayName = detected?.displayName;
    _prevCategory = category;
    _prevTickable = category != TickCategory.none;
    _prevProcessName = processKey;
    _prevHour = now.hour;

    // d. 生成快照。
    return DashboardSnapshot(
      today: _today,
      status: status,
      selfForeground: false,
      currentAppName: detected?.displayName,
      target: _target,
      note: _saveFailed ? '保存失败' : null,
    );
  }


  /// 结算上一 tick：固定 1000ms，只进一个桶；小时桶用采样时刻而不是结算时刻。
  void _settlePrev() {
    if (!_prevTickable || _prevAppKey == null) return;
    final tickCategory =
        _pomodoroRestSeconds > 0 ? TickCategory.none : _prevCategory;
    _accumulate(
      _prevAppKey!,
      tickCategory,
      kSampleIntervalMs,
      _prevProcessName ?? '',
      _prevDisplayName,
      _prevHour,
    );
  }

  /// 把一段固定 1000ms 记到 appKey 上，只会进输入或等待其中之一。
  void _accumulate(
    String appKey,
    TickCategory category,
    int millis,
    String processName,
    String? displayName,
    int hour,
  ) {
    if (category == TickCategory.none) return;

    final inputAdd = category == TickCategory.input ? millis : 0;
    final waitAdd = category == TickCategory.wait ? millis : 0;
    // 第一次出现时建一行，并且带上本次探测到的 exe 基名；已经有行但进程名
    // 为空时也在这里补上。绑定命中的条目用绑定里填的显示名。
    final base = _today.apps[appKey] ??
        AppUsage(
          appKey: appKey,
          displayName:
              (displayName == null || displayName.isEmpty)
                  ? displayNameFor(appKey)
                  : displayName,
        );
    final usage = base.mergeTick(
      inputMillis: inputAdd,
      waitMillis: waitAdd,
      processName: processName,
    );
    final apps = Map<String, AppUsage>.of(_today.apps)..[appKey] = usage;

    _today = _today
        .copyWith(
          inputMillis: _today.inputMillis + inputAdd,
          waitMillis: _today.waitMillis + waitAdd,
          apps: Map<String, AppUsage>.unmodifiable(apps),
        )
        .addHour(hour, input: inputAdd, wait: waitAdd);
    _dirty = true;
    _dirtyGeneration++;
  }

  /// 只在本程序获得焦点的那一刻读上一个前台窗口的标题，读一次就够。
  void _captureTargetTitle() {
    final target = _target;
    if (target == null || _lastExternalHwnd == 0) return;
    final title = Win32Ffi.windowTitle(_lastExternalHwnd);
    if (title == null) return;
    // 日志只留前两字符，完整标题既不落盘也不写日志。
    Logger.debug('target', '前台标题=${maskWindowTitle(title)}');
    _target = target.copyWith(windowTitle: title);
  }

  void _clearPrev() {
    _prevAppKey = null;
    _prevDisplayName = null;
    _prevCategory = TickCategory.none;
    _prevTickable = false;
    _prevProcessName = null;
  }


  static String? _resolveSelfAppKey() {
    try {
      return processNameFromPath(Platform.resolvedExecutable);
    } catch (_) {
      return null;
    }
  }
}