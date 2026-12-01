import 'dart:convert';
import 'dart:io';

import '../models.dart';

/// 一段日期区间的聚合结果。
class RecordRange {
  const RecordRange({required this.total, required this.days});

  /// 区间汇总：分项按 appKey 相加，小时桶逐格相加。
  final DailyRecord total;

  /// 每天一条，按日期升序；没有文件的日期补空记录。
  final List<DailyRecord> days;
}

/// 每日记录与配置的读写，全工程只有这里碰文件。
///
/// [root] 是应用支持目录：记录写在 `root/records/YYYY-MM-DD.json`，配置文件写在
/// `root/config.json`——刻意放在 records 之外，不会被 90 天清理误删。
/// 本类不依赖 Flutter，方便在独立进程里跑往返测试。
class RecordStore {
  RecordStore(this.root);

  final Directory root;

  /// 临时文件序号：同进程内并发写不同目标时也不会撞名。
  static int _tempSeq = 0;

  String _tempPath(File target) {
    _tempSeq++;
    return '${target.path}.$_tempSeq.$pid.tmp';
  }

  Directory get recordsDirectory => Directory(
    '${root.path}${Platform.pathSeparator}$kRecordsDirName',
  );

  /// 某一天的记录文件。
  File recordFile(String dateKey) => File(
    '${recordsDirectory.path}${Platform.pathSeparator}$dateKey.json',
  );

  /// 形象图片目录，与 records 平级。
  Directory get avatarsDirectory => Directory(
    '${root.path}${Platform.pathSeparator}$kAvatarsDirName',
  );

  /// 日志目录，与 records 平级。
  Directory get logsDirectory => Directory(
    '${root.path}${Platform.pathSeparator}$kLogDirName',
  );

  /// AI 娘自定义形象目录，与 records 平级。
  ///
  /// 项目不内置、不打包、不上传这里的任何图片；这里的文件完全由用户自己
  /// 放到本机，程序只读。问记娘不接受覆盖，见 [companionImagePath]。
  Directory get companionsDirectory => Directory(
    '${root.path}${Platform.pathSeparator}$kCompanionsDirName',
  );

  /// 集卡解锁记录文件：与 records 平级，不会被 [pruneOlderThan] 误删。
  File get companionUnlockFile => File(
    '${root.path}${Platform.pathSeparator}$kCompanionUnlockFileName',
  );

  /// 读已解锁的 appKey。文件不存在 / 损坏一律返回空集合，绝不抛异常。
  Future<Set<String>> loadCompanionUnlocks() async {
    final file = companionUnlockFile;
    try {
      if (!await file.exists()) return <String>{};
      final raw = await _readTextWithRetry(file, 'AI 娘解锁记录');
      if (raw == null) return <String>{};
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        Logger.warn('store', 'AI 娘解锁记录不是数组，按空集合处理');
        return <String>{};
      }
      return decoded.map((Object? e) => e.toString()).toSet();
    } catch (error, stackTrace) {
      Logger.error('store', '读取 AI 娘解锁记录失败', error, stackTrace);
      return <String>{};
    }
  }

  /// 写解锁记录，同样走临时文件 + 改名；排序后落盘便于手工查看与比对。
  Future<void> saveCompanionUnlocks(Iterable<String> keys) async {
    final target = companionUnlockFile;
    if (!await root.exists()) await root.create(recursive: true);
    final temp = File(_tempPath(target));
    final list = keys.toList()..sort();
    try {
      await temp.writeAsString(jsonEncode(list), flush: true);
      await temp.rename(target.path);
    } catch (error, stackTrace) {
      try {
        if (await temp.exists()) await temp.delete();
      } catch (_) {
        // 临时文件清理失败不影响主流程。
      }
      Logger.error('store', '写入 AI 娘解锁记录失败 ${target.path}', error, stackTrace);
      rethrow;
    }
  }

  /// 某 AI 娘某画风的自定义图片路径；不存在、超限或是问记娘时返回 null。
  /// 找不到就回退到内置立绘，界面永远不会因为缺图而空白。
  String? companionImagePath(String appKey, CompanionArtStyle style) {
    if (appKey == kCompanionHostId || appKey.isEmpty) return null;
    final base = companionFileName(appKey, style);
    final dir = companionsDirectory;
    for (final ext in kCompanionImageExts) {
      final file = File('${dir.path}${Platform.pathSeparator}$base$ext');
      try {
        if (file.existsSync() &&
            file.statSync().size <= kCompanionImageMaxBytes) {
          return file.path;
        }
      } catch (_) {
        // 坏文件当成没有，回退内置绘制。
      }
    }
    return null;
  }

  /// 删除某 AI 娘的全部自定义形象（两版画风 × 各扩展名），恢复内置绘制。
  /// 返回实际删掉的文件数；问记娘永远返回 0。
  int clearCompanionImages(String appKey) {
    if (appKey == kCompanionHostId || appKey.isEmpty) return 0;
    final dir = companionsDirectory;
    var removed = 0;
    for (final style in CompanionArtStyle.values) {
      final base = companionFileName(appKey, style);
      for (final ext in kCompanionImageExts) {
        final file = File('${dir.path}${Platform.pathSeparator}$base$ext');
        try {
          if (file.existsSync()) {
            file.deleteSync();
            removed++;
          }
        } catch (error) {
          Logger.warn('companion', '删除自定义形象失败 ${file.path} $error');
        }
      }
    }
    return removed;
  }

  File get configFile =>
      File('${root.path}${Platform.pathSeparator}$kConfigFileName');

  /// 启动最早调用：在任何文件打开或读取之前，把根目录及各子目录一次建好。
  ///
  /// 全新安装时支持目录还不存在，先建目录再碰文件，避免首启因目录缺失失败。
  void ensureDirectoriesSync() {
    for (final dir in <Directory>[
      root,
      recordsDirectory,
      logsDirectory,
      avatarsDirectory,
      companionsDirectory,
    ]) {
      try {
        if (!dir.existsSync()) dir.createSync(recursive: true);
      } catch (error, stackTrace) {
        Logger.error('store', '预建目录失败 ${dir.path}', error, stackTrace);
      }
    }
  }

  /// 打开文件失败时重试一次；两次都失败记 ERROR 并返回 null。
  Future<String?> _readTextWithRetry(File file, String label) async {
    for (var attempt = 1; attempt <= 2; attempt++) {
      try {
        return await file.readAsString();
      } catch (error, stackTrace) {
        Logger.error('store', '$label 第 $attempt 次读取失败 ${file.path}', error, stackTrace);
      }
    }
    return null;
  }

  /// 写当天记录。先写同目录临时文件再改名，避免写一半留下坏 JSON。
  Future<void> save(DailyRecord record) async {
    final directory = recordsDirectory;
    final target = recordFile(record.date);
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    final temp = File(_tempPath(target));
    try {
      final payload = jsonEncode(record.toJson());
      await temp.writeAsString(payload, flush: true);
      await temp.rename(target.path);
    } catch (error, stackTrace) {
      try {
        if (await temp.exists()) await temp.delete();
      } catch (cleanupError, cleanupStack) {
        Logger.warn('store', '临时文件清理失败 $cleanupError\n$cleanupStack');
      }
      Logger.error('store', '写入当日记录失败 ${target.path}', error, stackTrace);
      rethrow;
    }
  }

  /// 读某一天的记录；文件不存在或内容损坏都返回当天的空记录，不抛异常。
  Future<DailyRecord> load(String dateKey) async {
    final empty = DailyRecord(date: dateKey);
    final file = recordFile(dateKey);
    try {
      if (!await file.exists()) return empty;
      final raw = await _readTextWithRetry(file, '记录 $dateKey');
      if (raw == null) return empty;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        Logger.warn('store', '记录 $dateKey 不是 JSON 对象，按空记录处理');
        return empty;
      }
      return DailyRecord.fromJson(
        decoded.map((key, value) => MapEntry(key.toString(), value)),
      );
    } catch (error, stackTrace) {
      Logger.error('store', '读取记录 $dateKey 失败，按空记录处理', error, stackTrace);
      return empty;
    }
  }

  /// 读 [from]~[to]（含首尾，按本地日期）的每日记录并聚合。
  Future<RecordRange> loadRange(DateTime from, DateTime to) async {
    final days = <DailyRecord>[];
    var total = DailyRecord(date: formatDateKey(to));
    var cursor = DateTime(from.year, from.month, from.day);
    final end = DateTime(to.year, to.month, to.day);
    while (!cursor.isAfter(end)) {
      final record = await load(formatDateKey(cursor));
      days.add(record);
      total = total.merge(record);
      cursor = cursor.add(const Duration(days: 1));
    }
    return RecordRange(total: total, days: days);
  }

  /// 只保留最近 [days] 天（含今天），records 与 logs 共用同一窗口。
  ///
  /// 边界那天保留：今天是 D，保留 D-(days-1) 到 D，更早的才删。
  /// 两类文件分别计数返回。
  Future<({int records, int logs})> pruneOlderThan(int days) async {
    if (days <= 0) return (records: 0, logs: 0);
    final records = await _pruneDirectory(recordsDirectory, days, (name) {
      if (!name.endsWith('.json')) return null;
      return name.substring(0, name.length - 5);
    });
    final logs = await _pruneDirectory(logsDirectory, days, (name) {
      if (!name.startsWith(kLogFilePrefix) || !name.endsWith('.log')) {
        return null;
      }
      return name.substring(
        kLogFilePrefix.length,
        name.length - 4,
      );
    });
    return (records: records, logs: logs);
  }

  /// 按修改时间清理 logs 下早于 [days] 天的 app-*.log，单次最多 [maxFiles] 个。
  /// 单个文件删除失败只记 WARN，不中断整轮清理。
  Future<int> pruneLogsByMtime(int days, int maxFiles) async {
    final dir = logsDirectory;
    if (!await dir.exists()) return 0;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    var removed = 0;
    await for (final entity in dir.list()) {
      if (removed >= maxFiles) break;
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!name.startsWith(kLogFilePrefix) || !name.endsWith('.log')) continue;
      try {
        if (!(await entity.stat()).modified.isBefore(cutoff)) continue;
        await entity.delete();
        removed++;
      } catch (error) {
        Logger.warn('prune', '清理过期日志失败 $name $error');
      }
    }
    return removed;
  }

  Future<int> _pruneDirectory(
    Directory directory,
    int days,
    String? Function(String name) dateKeyOf,
  ) async {
    if (!await directory.exists()) return 0;

    final now = DateTime.now();
    final boundary = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: days - 1));
    final boundaryKey = formatDateKey(boundary);

    var removed = 0;
    await for (final entity in directory.list()) {
      if (entity is! File) continue;
      final key = dateKeyOf(entity.uri.pathSegments.last);
      if (key == null || DateTime.tryParse(key) == null) continue;
      if (key.compareTo(boundaryKey) >= 0) continue;
      try {
        await entity.delete();
        removed++;
      } catch (error, stackTrace) {
        Logger.error(
          'prune',
          '删除失败 ${entity.path}',
          error,
          stackTrace,
        );
      }
    }
    return removed;
  }

  /// 读配置；文件不存在、内容损坏、结构不对，一律回到默认配置。
  Future<AppConfig> loadConfig() async {
    final file = configFile;
    try {
      if (!await file.exists()) {
        // 首次启动即落盘默认配置：启动自检要求 config.json 存在，
        // 且后续各模块都假定它可读，缺文件时回落默认却不落盘会导致自检误报。
        const defaults = AppConfig();
        await saveConfig(defaults);
        return defaults;
      }
      final raw = await _readTextWithRetry(file, '配置');
      if (raw == null) return const AppConfig();
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        Logger.warn('store', '配置不是 JSON 对象，回落默认配置');
        return const AppConfig();
      }
      final config = AppConfig.fromJson(
        decoded.map((key, value) => MapEntry(key.toString(), value)),
      );
      // 老配置缺字段时补默认值并回写一次，之后不再重复写。
      const newKeys = <String>[
        'typingThresholdMs',
        'awayThresholdMs',
        'themeMode',
        'windowBindings',
        'autostartEnabled',
        'hasCompletedOnboarding',
        'silentStart',
        'hideTrayIcon',
        'tipRotationSec',
        'lang',
        'eggSelfViewShown',
        'launchCount',
        'settingsOpenCount',
        'tipsShownCount',
        'installAt',
        'eggAuthorNoteShown',
        'milestonesHit',
        'eggFound',
        'eggRevealed',
        'eggNightOwlSeen',
        'restRemindEnabled',
        'restRemindMinutes',
        'pomodoroEnabled',
        'pomodoroMinutes',
        'appAliases',
        'dailyGoalMinutes',
      ];
      // lang 非法时 AppConfig 会回落 zhCN，这里同样回写一次。
      final langNeedsWrite = decoded['lang'] != config.lang;
      if (langNeedsWrite || newKeys.any((key) => !decoded.containsKey(key))) {
        await saveConfig(config);
      }
      return config;
    } catch (error, stackTrace) {
      Logger.error('store', '解析配置失败，回落默认配置', error, stackTrace);
      return const AppConfig();
    }
  }

  /// 配置写盘串行化：并发调用按顺序落盘，最后一次调用一定是最终内容。
  Future<void> _configChain = Future<void>.value();

  /// 写配置，同样走临时文件 + 改名；并发的多次写会排队，不会互相踩临时文件。
  Future<void> saveConfig(AppConfig config) {
    final payload = jsonEncode(config.toJson());
    final task = _configChain.then((_) => _writeConfig(payload));
    _configChain = task.then((_) {}, onError: (Object _) {});
    return task;
  }

  Future<void> _writeConfig(String payload) async {
    final target = configFile;
    if (!await root.exists()) {
      await root.create(recursive: true);
    }
    final temp = File(_tempPath(target));
    try {
      await temp.writeAsString(payload, flush: true);
      await temp.rename(target.path);
    } catch (error, stackTrace) {
      try {
        if (await temp.exists()) await temp.delete();
      } catch (_) {
        // 临时文件清理失败不影响主流程。
      }
      Logger.error('store', '写入配置失败 ${target.path}', error, stackTrace);
      rethrow;
    }
  }
}