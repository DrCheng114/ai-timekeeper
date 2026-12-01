import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;

import '../crash_reporter.dart';
import '../egg_timeline.dart';
import '../i18n.dart';
import '../models.dart';
import '../usage_tips.dart';
import '../services/ai_companions.dart';
import '../services/backup_service.dart';
import '../services/export_service.dart';
import '../services/insights_service.dart';
import '../services/notification_service.dart';
import '../services/pet_motions.dart';
import '../services/record_store.dart';
import '../services/recorder.dart';
import '../services/win32_ffi.dart';
import 'app_theme.dart';
import 'companion_card.dart';
import 'companion_gallery.dart';
import 'companion_painter.dart';

/// 调色板、渐变背景与装饰层统一放在 app_theme.dart。

typedef AppKeyAction = void Function(String appKey);
typedef CsvExporter = Future<String?> Function();

/// 语言标签固定为本族文字，不随界面语言变化。
const List<(AppLang, String)> _languageChoices = <(AppLang, String)>[
  (AppLang.zhCN, '简体中文'),
  (AppLang.zhTW, '繁體中文'),
  (AppLang.en, 'English'),
];

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.recorder,
    required this.trayAvailable,
    required this.portable,
    required this.bannerTrigger,
    required this.onTogglePause,
    required this.onAllowTarget,
    required this.onExcludeTarget,
    required this.onUnexcludeTarget,
    required this.onExportCsv,
    required this.onAddWindowBinding,
    required this.onRemoveWindowBinding,
    required this.onSetAutostart,
    required this.onSetSilentStart,
    required this.onSetHideTrayIcon,
    required this.onSetPetTrial,
    required this.onOpenPet,
    required this.onExitApp,
  });

  final Recorder recorder;
  final bool trayAvailable;
  final bool portable;
  final ValueNotifier<int> bannerTrigger;
  final VoidCallback onTogglePause;
  final AppKeyAction onAllowTarget;
  final AppKeyAction onExcludeTarget;
  final AppKeyAction onUnexcludeTarget;
  final CsvExporter onExportCsv;
  final ValueChanged<WindowBinding> onAddWindowBinding;
  final ValueChanged<int> onRemoveWindowBinding;
  final ValueChanged<bool> onSetAutostart;
  final ValueChanged<bool> onSetSilentStart;
  final ValueChanged<bool> onSetHideTrayIcon;
  final ValueChanged<bool> onSetPetTrial;
  final VoidCallback onOpenPet;
  final VoidCallback onExitApp;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  StatsRange _range = StatsRange.today;
  RecordRange? _rangeData;
  bool _loading = false;
  double? _typingDraft;
  double? _awayDraft;
  int? _tipRotationDraft;
  int? _restDraft;
  int? _pomodoroDraft;
  int? _goalDraft;
  late bool _guideOpen;
  late String _uninstallerPath;
  late bool _uninstallerAvailable;

  // 横幅只活在页面状态里：可见性、序号和收起计时都不进 config。
  bool _bannerVisible = false;
  int _bannerEpoch = 0;
  Timer? _bannerTimer;

  // 小贴士轮播：单条随机，候选池随今日数据变化。
  // Timer 是单次自调度：每轮触发后按当时 config.tipRotationSec 重排下一轮。
  Timer? _tipsTimer;
  List<SpokenTip> _tipCandidates = const <SpokenTip>[];
  String? _tipCandidateKey;
  SpokenTip _currentSpoken = SpokenTip.empty;

  /// 用户在角色排里手动点选的说话者；null 表示跟随自动轮播。
  String? _selectedSpeakerKey;

  /// 集卡：鼠标是否悬停在 AI 娘卡片区域（悬停时锁住该栏的垂直滚动）。
  bool _companionHover = false;

  /// 刚解锁的角色，用于卡片顶部横幅；8 秒后自动消失。
  String? _justUnlockedKey;
  Timer? _unlockBannerTimer;

  /// 本届名册（正主 + 全部客人），由年度记录聚合，初始化给空名册。
  late CompanionRoster _companionRoster;

  /// 旧代码仍读纯文本小贴士；空贴士返回空串，让占位文案正常显示。
  String get _currentTip =>
      _currentSpoken.text.isEmpty ? '' : _currentSpoken.formatted;

  /// 语言切换后的兜底：候选池里若残留旧语言文本，按当前语言重新取同应用的贴士。
  SpokenTip _localizeSpoken(SpokenTip tip, String lang) {
    if (tip.text.isEmpty || tip.lang.isEmpty || tip.lang == lang) return tip;
    final tips = tipsForApp(tip.appKey, lang, tip.speakerName);
    final text = tips.isNotEmpty ? tips.first.text : genericTipsFor(lang).first;
    return tip.withText(text).withLang(lang);
  }

  /// 周/月视图的兜底刷新节流：数据来自磁盘，运行时不会自动跟着 tick 变化。
  DateTime? _lastRangeRefresh;
  int _loadToken = 0;

  // 年度热力图数据只在初始化时聚合一次，切换周期不重建。
  Map<String, int> _annualInput = const <String, int>{};

  /// 最近 30 天每个 appKey 的累计毫秒，用来把「以前用过、今天还没用」的
  /// 应用也纳入贴士候选池，避免用户刚打开软件时看不到自己应用的贴士。
  Map<String, int> _recentAppMillis = const <String, int>{};
  int _prevWeekMillis = 0;
  int _daysAway = 0;
  int _lastTotalHours = 0;
  bool _startupBannerVisible = false;

  @override
  void initState() {
    super.initState();
    _guideOpen = !widget.recorder.config.hasCompletedOnboarding;
    _uninstallerPath = _resolveUninstallerPath();
    _uninstallerAvailable = File(_uninstallerPath).existsSync();
    widget.bannerTrigger.addListener(_onBannerTriggered);
    _installReminderHandler();
    widget.recorder.incrementSettingsOpenCount();
    widget.recorder.onCompanionUnlocked = _onCompanionUnlocked;
    // 启动先取一条，避免切到英文后卡片正文留空。
    _companionRoster = buildCompanionRoster(
      const <DailyRecord>[],
      now: DateTime.now(),
      aliases: widget.recorder.config.appAliases,
    );
    _tipCandidates = _buildTipCandidates(
      widget.recorder.snapshot.today,
      widget.recorder.config.lang,
    );
    _currentSpoken = _pickTip();
    final initLang = widget.recorder.config.lang;
    if (_currentSpoken.text.isEmpty) {
      final tag = Strings.fromId(initLang).tipsTagGeneric;
      _currentSpoken = SpokenTip(
        appKey: 'generic',
        speakerName: tag,
        text: genericTipsFor(initLang).first,
        lang: initLang,
      );
    }
    _resetTipsTimer();
    _reload();
    unawaited(_loadAnnual());
    final hour = DateTime.now().hour;
    if ((hour >= 23 || hour <= 4) &&
        !widget.recorder.config.eggNightOwlSeen) {
      widget.recorder.markNightOwlSeen();
      widget.recorder.markEggFound('3');
    }
  }

  @override
  void dispose() {
    widget.bannerTrigger.removeListener(_onBannerTriggered);
    widget.recorder.onReminder = null;
    widget.recorder.onCompanionUnlocked = null;
    _bannerTimer?.cancel();
    _tipsTimer?.cancel();
    _unlockBannerTimer?.cancel();
    super.dispose();
  }

  /// 当前生效的轮播间隔：读运行期 config，并夹到 3~60。
  Duration _tipInterval() {
    final seconds = widget.recorder.config.tipRotationSec.clamp(
      kTipRotationMinSec,
      kTipRotationMaxSec,
    );
    return Duration(seconds: seconds);
  }

  /// 拖动结束时调用：取消旧 Timer，按新秒数重建一次。
  void _resetTipsTimer() {
    _tipsTimer?.cancel();
    _tipsTimer = Timer(_tipInterval(), _onTipsTick);
  }

  /// 每轮 tick 都按当时 config 重排下一轮，运行期改动无需重建。
  void _onTipsTick() {
    if (!mounted) return;
    final intervalSec = _tipInterval().inSeconds;
    final configSec = widget.recorder.config.tipRotationSec;
    Logger.info(
      'tips',
      '轮播触发 at=${DateTime.now()} intervalSec=$intervalSec configSec=$configSec',
    );
    final picked = _pickTip();
    // 兜底也要按当前语言取，避免英文界面弹出简体贴士。
    final lang = widget.recorder.config.lang;
    final tag = Strings.fromId(lang).tipsTagGeneric;
    final next = picked.text.isEmpty
        ? SpokenTip(
            appKey: 'generic',
            speakerName: tag,
            text: genericTipsFor(lang).first,
            lang: lang,
          )
        : picked;
    setState(() {
      _currentSpoken = next;
      // 自动轮播恢复，清掉用户上次的手动点选。
      _selectedSpeakerKey = null;
    });
    widget.recorder.incrementTipsShownCount();
    _checkMilestones();
    _tipsTimer = Timer(_tipInterval(), _onTipsTick);
  }

  /// 输入时长跨过里程碑时，用一轮贴士展示纪念文字并落盘去重。
  void _checkMilestones() {
    final config = widget.recorder.config;
    // 里程碑是「累计输入时长」，必须用年度累计值；用今日时长最多 24 小时，
    // 永远到不了 100/500/1000 小时，导致纪念贴士和彩蛋 4 成为死代码。
    final hours = _lastTotalHours;
    final s = Strings.fromId(config.lang);
    for (final value in const <String>['100', '500', '1000']) {
      if (hours < int.parse(value)) continue;
      if (config.milestonesHit.contains(value)) continue;
      setState(() => _currentSpoken = SpokenTip(
            appKey: 'generic',
            speakerName: s.tipsTagGeneric,
            text: s.milestoneText(value),
            lang: config.lang,
          ));
      widget.recorder.markEggFound('4');
      widget.recorder.addMilestone(value);
      break;
    }
  }

  /// 从候选池随机取一条，排除当前正在显示的；池里只有一条时允许重复。
  SpokenTip _pickTip() {
    final pool = _tipCandidates;
    if (pool.isEmpty) return SpokenTip.empty;
    if (pool.length == 1) return pool.first;
    final others = pool
        .where((tip) => tip.text != _currentSpoken.text)
        .toList();
    final source = others.isEmpty ? pool : others;
    return source[math.Random().nextInt(source.length)];
  }

  /// 候选池：今天用过的应用 + 最近 30 天用过的应用 + 通用贴士 + 数据派生。
  ///
  /// v2.4 起门槛从「今日满 10 分钟」降到「有记录就进池」，并用 [tipsForApp]
  /// 给没有专属贴士的应用生成带应用名的通用贴士，保证任何用户都能看到
  /// 自己正在用的那个 AI 的贴士。
  List<SpokenTip> _buildTipCandidates(DailyRecord today, String lang) {
    final pool = <SpokenTip>[];
    final generic = genericTipsFor(lang);
    final genericTag = Strings.fromId(lang).tipsTagGeneric;

    // appKey -> 当天毫秒；今天没用过但近 30 天用过的也补进来（记 0）。
    final used = <String, int>{};
    for (final app in today.apps.values) {
      if (app.totalMillis > 0) used[app.appKey] = app.totalMillis;
    }
    for (final key in _recentAppMillis.keys) {
      used.putIfAbsent(key, () => 0);
    }
    final order = used.keys.toList()
      ..sort((a, b) => (used[b] ?? 0).compareTo(used[a] ?? 0));

    for (final appKey in order) {
      final display = today.apps[appKey]?.displayName ??
          widget.recorder.config.appAliases[appKey] ??
          appKey;
      final name = localizedDisplayName(appKey, display, lang);
      for (final tip in tipsForApp(appKey, lang, name)) {
        pool.add(SpokenTip(
            appKey: appKey, speakerName: name, text: tip.text, lang: lang));
      }
    }

    for (final text in generic) {
      pool.add(SpokenTip(
          appKey: 'generic',
          speakerName: genericTag,
          text: text,
          lang: lang));
    }
    if (today.inputMillis > 0 &&
        today.waitMillis / today.inputMillis > 1.5) {
      pool.add(SpokenTip(
          appKey: 'generic',
          speakerName: genericTag,
          text: waitHeavyTip(lang),
          lang: lang));
    }
    for (final app in today.apps.values) {
      if (app.totalMillis > 60 * 60 * 1000) {
        pool.add(SpokenTip(
          appKey: 'generic',
          speakerName: genericTag,
          text: longUseTip(lang, (app.totalMillis / 60000).round()),
          lang: lang,
        ));
        break;
      }
    }
    return pool;
  }


  /// 休息/番茄钟提醒：优先系统通知，失败才降级为贴士卡片显示一轮。
  void _installReminderHandler() {
    widget.recorder.onReminder = (message) async {
      // 不依赖 BuildContext：回调可能在页面销毁后触发，语言直接读当时的配置。
      final s = Strings.fromId(widget.recorder.config.lang);
      final parts = message.split(':');
      final text = parts.first == 'rest'
          ? s.restBubble(int.tryParse(parts.last) ?? 0)
          : s.pomodoroBubble(int.tryParse(parts.last) ?? 0);
      final sent = await NotificationService.show(s.windowTitle, text);
      if (!sent && mounted) {
        setState(() => _currentSpoken = SpokenTip(
              appKey: 'generic',
              speakerName: s.tipsTagGeneric,
              text: text,
              lang: widget.recorder.config.lang,
            ));
      }
    };
  }

  Directory? get _dataRoot => widget.recorder.store?.root;

  /// 年度报告入口：加载全年记录，算年报 + 效率洞察，展示并可导出分享图。
  Future<void> _showAnnualReport() async {
    final s = Strings.of(context);
    final store = widget.recorder.store;
    final nowYear = DateTime.now().year;
    final boundaryKey = GlobalKey();

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.annualReportTitle),
        content: SizedBox(
          width: 460,
          child: FutureBuilder<(AnnualReport, EfficiencyInsight)?>(
            future: store == null
                ? null
                : _computeAnnual(store, nowYear),
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text(s.annualLoading)),
                );
              }
              final data = snap.data;
              if (data == null || data.$1.activeDays == 0) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text(s.annualEmpty)),
                );
              }
              return SingleChildScrollView(
                child: RepaintBoundary(
                  key: boundaryKey,
                  child: _AnnualReportCard(
                    report: data.$1,
                    insight: data.$2,
                    strings: s,
                  ),
                ),
              );
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(s.close),
          ),
          TextButton(
            onPressed: () => unawaited(_saveAnnualImage(boundaryKey, s)),
            child: Text(s.annualShareImage),
          ),
        ],
      ),
    );
  }

  Future<(AnnualReport, EfficiencyInsight)?> _computeAnnual(
    RecordStore store,
    int year,
  ) async {
    final range = await store.loadRange(
      DateTime(year, 1, 1),
      DateTime(year, 12, 31),
    );
    final report = InsightsService.annual(
      range.days,
      year: year,
      lang: widget.recorder.config.lang,
    );
    final insight = InsightsService.efficiency(range.days);
    return (report, insight);
  }

  Future<void> _saveAnnualImage(GlobalKey key, Strings s) async {
    final root = _dataRoot;
    if (root == null) return;
    final boundary = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    try {
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final dir = ExportService.exportDir(root);
      final file = File(
        '${dir.path}${Platform.pathSeparator}'
        'wenji-annual-${DateTime.now().year}.png',
      );
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      if (mounted) _showSnack(context, s.annualSaved);
    } catch (error) {
      Logger.warn('annual', '导出分享图失败: $error');
    }
  }

  void _showExportPanel() {
    final s = Strings.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.exportData),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              title: Text(s.exportCsvItem),
              onTap: () {
                Navigator.of(dialogContext).pop();
                unawaited(_exportStatsCsv());
              },
            ),
            ListTile(
              title: Text(s.copyWeekly),
              onTap: () {
                Navigator.of(dialogContext).pop();
                unawaited(_copyWeekly());
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportStatsCsv() async {
    final root = _dataRoot;
    if (root == null) return;
    final range = await widget.recorder.loadRange(_range);
    final path = await ExportService.exportCsv(root, range.days);
    unawaited(Process.start('explorer.exe', <String>['/select,"$path"']));
  }

  Future<void> _copyWeekly() async {
    final s = Strings.of(context);
    final current = await widget.recorder.loadRange(StatsRange.week);
    final previous = await widget.recorder.loadPreviousWeek();
    await ExportService.copyToClipboard(
      ExportService.weeklyReport(s, current, previous),
    );
    if (mounted) _showSnack(context, s.weeklyCopied);
  }

  Future<void> _backup() async {
    final root = _dataRoot;
    if (root == null) return;
    final s = Strings.of(context);
    try {
      final path = await BackupService.backup(root);
      unawaited(Process.start('explorer.exe', <String>['/select,"$path"']));
    } catch (error, stackTrace) {
      Logger.error('backup', '备份失败', error, stackTrace);
      if (mounted) _showSnack(context, s.backupFailed);
    }
  }

  void _restore() {
    final s = Strings.of(context);
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.restoreData),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: '.zip'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(s.close),
          ),
          TextButton(
            onPressed: () async {
              final path = controller.text.trim();
              if (path.isEmpty) return;
              final version = BackupService.readBackupVersion(path);
              final prompt = version == null
                  ? s.restoreNoVersionPrompt
                  : (BackupService.compareMajorMinor(version, kAppVersion) < 0
                      ? s.restoreOldPrompt(version)
                      : null);
              if (prompt != null) {
                final ok = await showDialog<bool>(
                  context: dialogContext,
                  builder: (confirmContext) => AlertDialog(
                    title: Text(prompt),
                    actions: <Widget>[
                      TextButton(
                        onPressed: () => Navigator.of(confirmContext).pop(false),
                        child: Text(s.close),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(confirmContext).pop(true),
                        child: Text(s.restoreData),
                      ),
                    ],
                  ),
                );
                if (ok != true) return;
              }
              final root = _dataRoot;
              if (root == null) return;
              // 恢复期间暂停采样并先落盘，恢复完成后从磁盘重载当天数据，
              // 否则内存里的旧记录会在下一次自动保存时把恢复的内容覆盖掉。
              final wasPaused = widget.recorder.isPaused;
              widget.recorder.setPaused(true);
              await widget.recorder.flushNow();
              final done = await BackupService.restore(root, path);
              if (done) {
                await widget.recorder.reloadToday();
                widget.recorder.setPaused(wasPaused);
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
                if (mounted) {
                  _showSnack(context, s.restoreRestart);
                  unawaited(_reload());
                  unawaited(_loadAnnual());
                }
              } else {
                widget.recorder.setPaused(wasPaused);
                if (mounted) _showSnack(context, s.restoreFailed);
              }
            },
            child: Text(s.restoreData),
          ),
        ],
      ),
    );
  }

  void _showAliases() {
    final s = Strings.of(context);
    final keys = <String>{
      ...widget.recorder.snapshot.today.apps.keys,
      ...widget.recorder.config.appAliases.keys,
    }.toList()
      ..sort();
    final controllers = <String, TextEditingController>{
      for (final key in keys)
        key: TextEditingController(
          text: widget.recorder.config.appAliases[key] ?? '',
        ),
    };
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.aliasEntry),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final key in keys)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 130,
                          child: Text(key, style: const TextStyle(fontSize: 11)),
                        ),
                        Expanded(
                          child: TextField(
                            controller: controllers[key],
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: key,
                            ),
                            onSubmitted: (value) {
                              widget.recorder.setAppAlias(key, value);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(s.close),
          ),
        ],
      ),
    );
  }

  /// 彩蛋 5：数据在哪里。
  void _showDataSovereignty() {
    widget.recorder.markEggFound('5');
    final s = Strings.of(context);
    final p = context.palette;
    final dataPath = widget.recorder.store?.root.path ?? '';
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.eggDataTitle),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final line in <String>[
                s.eggDataStorage,
                s.eggDataRead,
                s.eggDataNetwork,
                s.eggDataDelete,
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    line,
                    style: TextStyle(fontSize: 12, color: p.muted, height: 1.5),
                  ),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () {
              unawaited(Process.start('explorer.exe', <String>[dataPath]));
            },
            child: Text(s.eggDataOpenDir),
          ),
        ],
      ),
    );
  }

  /// 彩蛋 6：按累计输入时长折算经度与公里数。
  void _showGeographicView() {
    widget.recorder.markEggFound('6');
    final s = Strings.of(context);
    final p = context.palette;
    final millis = widget.recorder.snapshot.today.inputMillis;
    final totalMinutes = millis ~/ 60000;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    const originLon = 114.53;
    const latitude = 35.76;
    final degrees = millis / 1000 * 360 / 86400;
    final km = degrees * 111.32 * math.cos(latitude * math.pi / 180);
    final circles = degrees ~/ 360;
    final rest = degrees % 360;
    final landing = (originLon + rest) % 360;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.eggGeoTitle),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                s.eggGeoNote,
                style: TextStyle(fontSize: 11, color: p.muted, height: 1.4),
              ),
              const SizedBox(height: 10),
              Text(s.eggGeoHours(hours, minutes),
                  style: const TextStyle(fontSize: 13)),
              Text(s.eggGeoEast(degrees, km),
                  style: const TextStyle(fontSize: 13)),
              Text(s.eggGeoOrbit(circles, rest, landing),
                  style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(s.close),
          ),
        ],
      ),
    );
  }

  /// 彩蛋 7：用构建时抄录的真实提交时间线，不在运行时调用 git。
  void _showOpenSourceTimeline() {
    widget.recorder.markEggFound('7');
    final s = Strings.of(context);
    final p = context.palette;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.eggTimelineTitle),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                s.eggTimelineNote,
                style: TextStyle(fontSize: 11, color: p.muted),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < kEggTimeline.length; i++)
                () {
                  final entry = kEggTimeline[i];
                  final showVersion =
                      i == 0 || entry.version != kEggTimeline[i - 1].version;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SizedBox(
                          width: 48,
                          child: Text(
                            showVersion ? entry.version : '',
                            style: TextStyle(
                              fontSize: 12,
                              color: p.accent,
                              fontWeight: FontWeight.w600,
                              height: 1.5,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 84,
                          child: Text(
                            entry.date,
                            style: TextStyle(
                              fontSize: 12,
                              color: p.muted,
                              height: 1.5,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            entry.noteFor(widget.recorder.config.lang),
                            style: TextStyle(
                              fontSize: 12,
                              color: p.ink,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }(),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(s.close),
          ),
        ],
      ),
    );
  }

  /// 彩蛋面板：先把未发现的编号标为已提示，再展示七项状态。
  void _showEggPanel() {
    final s = Strings.of(context);
    final p = context.palette;
    final reveal = <String>[];
    for (var id = 1; id <= 8; id++) {
      if (!widget.recorder.config.eggFound.contains('$id')) reveal.add('$id');
    }
    widget.recorder.markEggRevealed(reveal);
    final config = widget.recorder.config;
    final independent = config.eggFound
        .where((id) => !config.eggRevealed.contains(id))
        .length;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.eggPanelTitle),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                s.eggPanelIndependent(independent),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 10),
              for (var id = 1; id <= 8; id++)
                () {
                  final found = config.eggFound.contains('$id');
                  final revealed = config.eggRevealed.contains('$id');
                  final (String label, Color color) = found && !revealed
                      ? (s.eggPanelFound, p.accent)
                      : found && revealed
                          ? (s.eggPanelRevealed, p.muted)
                          : revealed
                              ? (s.eggPanelKnown, p.muted)
                              : (
                                  s.eggPanelUnknown,
                                  p.muted.withValues(alpha: 0.5)
                                );
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Text(
                              '$id. ${s.eggName(id)}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: p.ink,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              label,
                              style: TextStyle(fontSize: 10, color: color),
                            ),
                          ],
                        ),
                        Text(
                          s.eggHint(id),
                          style: TextStyle(fontSize: 11, color: p.muted),
                        ),
                      ],
                    ),
                  );
                }(),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: dialogContext,
                builder: (confirmContext) => AlertDialog(
                  title: Text(s.eggPanelResetConfirm),
                  actions: <Widget>[
                    TextButton(
                      onPressed: () => Navigator.of(confirmContext).pop(false),
                      child: Text(s.close),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(confirmContext).pop(true),
                      child: Text(s.eggPanelReset),
                    ),
                  ],
                ),
              );
              if (confirm == true) widget.recorder.resetEggRecords();
            },
            child: Text(s.eggPanelReset),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(s.eggPanelClose),
          ),
        ],
      ),
    );
  }

  /// 作者留言：首次连点置位，之后仍可从设置区随时重看。
  void _showAuthorNote() {
    widget.recorder.markEggFound('2');
    widget.recorder.markAuthorNoteShown();
    final s = Strings.of(context);
    final p = context.palette;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.eggAuthorNoteTitle),
        content: SingleChildScrollView(
          child: Text(
            s.eggAuthorNoteBody,
            style: TextStyle(fontSize: 12, color: p.muted, height: 1.5),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(s.close),
          ),
        ],
      ),
    );
  }

  /// 长按「今日概览」标题：弹出问记的自我记录，无关闭按钮，点外部关闭。
  void _showSelfRecord() {
    widget.recorder.markEggFound('1');
    final config = widget.recorder.config;
    final s = Strings.of(context);
    final runtime =
        widget.recorder.snapshot.today.inputMillis + widget.recorder.snapshot.today.waitMillis;
    final hours = runtime ~/ 3600000;
    final minutes = (runtime % 3600000) ~/ 60000;
    final installAt = config.installAt.isEmpty
        ? formatDateKey(DateTime.now())
        : config.installAt;
    widget.recorder.markSelfViewShown();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.surface,
      isScrollControlled: true,
      builder: (sheetContext) {
        final sp = sheetContext.palette;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  s.eggSelfViewTitle,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: sp.ink,
                  ),
                ),
                const SizedBox(height: 12),
                for (final line in <String>[
                  s.eggSelfViewLaunch(config.launchCount),
                  s.eggSelfViewRuntime(hours, minutes),
                  s.eggSelfViewSettings(config.settingsOpenCount),
                  s.eggSelfViewTips(config.tipsShownCount),
                  s.eggSelfViewDays(_daysSince(installAt)),
                  s.eggSelfViewInstallAt(installAt),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      line,
                      style: TextStyle(fontSize: 13, color: sp.muted),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 集卡：前台检测到新 AI 软件并解锁后，立刻让新角色出场说欢迎语。
  void _onCompanionUnlocked(String appKey) {
    if (!mounted) return;
    final config = widget.recorder.config;
    final strings = Strings.fromId(config.lang);
    final display = widget.recorder.snapshot.currentAppName ?? appKey;
    final name = localizedDisplayName(appKey, display, config.lang);
    setState(() {
      _justUnlockedKey = appKey;
      _selectedSpeakerKey = appKey;
      _currentSpoken = SpokenTip(
        appKey: appKey,
        speakerName: name,
        text: strings.companionWelcome(appKey),
        lang: config.lang,
      );
    });
    _unlockBannerTimer?.cancel();
    _unlockBannerTimer = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _justUnlockedKey = null);
    });
    // 给欢迎语一整轮展示时间，之后自动轮播再接着走。
    _resetTipsTimer();
  }

  /// 「全部」面板：列出今天与最近 30 天用过的每个 AI 应用的贴士，
  /// 按用时降序分组；没有专属贴士的应用用带名字的通用贴士兜底。
  /// 点角色头像：让她念一条自己的贴士，并让这一轮轮播多停留一会儿。
  void _onCompanionSelect(String appKey) {
    // 未解锁的角色不可被点选说话（角色排本来就不会显示，这里再兜一层）。
    if (appKey != kCompanionHostId &&
        !widget.recorder.isCompanionUnlocked(appKey)) {
      return;
    }
    final own = _tipCandidates.where((t) => t.appKey == appKey).toList();
    final generic = _tipCandidates
        .where((t) => t.appKey == 'generic')
        .toList();
    final pool = own.isNotEmpty
        ? own
        : (generic.isNotEmpty ? generic : _tipCandidates);
    if (!mounted || pool.isEmpty) return;
    setState(() {
      _selectedSpeakerKey = appKey;
      _currentSpoken = pool.first;
    });
    _resetTipsTimer();
  }

  /// 本机形象管理。问记娘那行的「替换」是彩蛋入口，不会真的换掉她。
  void _showCompanionManage() {
    final recorder = widget.recorder;
    final s = Strings.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => CompanionManageDialog(
        roster: _companionRoster,
        style: recorder.config.companionArtStyle,
        strings: s,
        imageFor: recorder.companionImageFor,
        onOpenFolder: recorder.openCompanionsFolder,
        onClear: recorder.clearCompanionImagesFor,
        onHostReplaceAttempt: _showHostJealousEgg,
      ),
    );
  }

  /// AI 娘图鉴：全部角色一览，可切换 Q 版 / 正常比例。
  void _showCompanionGallery() {
    final recorder = widget.recorder;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => CompanionGalleryDialog(
        roster: _companionRoster,
        style: recorder.config.companionArtStyle,
        strings: Strings.of(context),
        unlockedKeys: recorder.unlockedCompanions,
        imageFor: recorder.companionImageFor,
      ),
    );
  }

  /// 彩蛋 8：试图替换问记娘时，她宣示主权并吃醋。
  void _showHostJealousEgg() {
    widget.recorder.markEggFound('8');
    final s = Strings.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => CompanionJealousDialog(
        host: _companionRoster.host,
        style: widget.recorder.config.companionArtStyle,
        strings: s,
      ),
    );
  }

  void _showAllTips(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    final config = widget.recorder.config;
    final lang = config.lang;
    final todayApps = widget.recorder.snapshot.today.apps;

    // 排序权重：今天用过的按今天时长，其余按最近 30 天时长。
    final used = <String, int>{};
    for (final app in todayApps.values) {
      if (app.totalMillis > 0) used[app.appKey] = app.totalMillis;
    }
    for (final entry in _recentAppMillis.entries) {
      used.putIfAbsent(entry.key, () => entry.value);
    }
    final order = used.keys.toList()
      ..sort((a, b) => (used[b] ?? 0).compareTo(used[a] ?? 0));

    final groups = <(String name, List<UsageTip> tips)>[];
    for (final appKey in order) {
      final display = todayApps[appKey]?.displayName ??
          config.appAliases[appKey] ??
          appKey;
      final name = localizedDisplayName(appKey, display, lang);
      final tips = tipsForApp(appKey, lang, name);
      if (tips.isEmpty) continue;
      groups.add((name, tips));
    }
    final generic = genericTipsFor(lang);
    final heading = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: p.ink,
    );
    final genericTag = s.tipsTagGeneric;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.75,
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: <Widget>[
              Text(
                s.allTipsTitle,
                style: TextStyle(fontSize: 15, color: p.ink),
              ),
              const SizedBox(height: 8),
              if (groups.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    s.tipsNoAppYet,
                    style: TextStyle(fontSize: 12, height: 1.5, color: p.muted),
                  ),
                ),
              for (final group in groups) ...<Widget>[
                Text(group.$1, style: heading),
                const SizedBox(height: 8),
                for (final tip in group.$2)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: RichText(
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      text: TextSpan(
                        style: TextStyle(fontSize: 12, color: p.ink, height: 1.4),
                        children: _tipSpans(
                          '[${group.$1}] ${tip.text}',
                          p,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
              ],
              Text(genericTag, style: heading),
              const SizedBox(height: 8),
              if (generic.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    s.tipsEmpty,
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                )
              else
                for (final text in generic)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: RichText(
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      text: TextSpan(
                        style: TextStyle(fontSize: 12, color: p.ink, height: 1.4),
                        children: _tipSpans(
                          '[$genericTag] $text',
                          p,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  /// 托盘左键：重置 3 秒计时并换 key 重建横幅，始终只有一条。
  void _onBannerTriggered() {
    _bannerTimer?.cancel();
    setState(() {
      _bannerEpoch++;
      _bannerVisible = true;
    });
    _bannerTimer = Timer(const Duration(seconds: 3), _dismissBanner);
  }

  void _dismissBanner() {
    _bannerTimer?.cancel();
    _bannerTimer = null;
    if (!mounted) return;
    setState(() => _bannerVisible = false);
  }

  /// 安装目录来自 Uninstall 键的 InstallLocation，缺失时用 exe 所在目录。
  static String _resolveUninstallerPath() {
    final registered = Win32Ffi.uninstallLocation(kUninstallAppId);
    final exe = Platform.resolvedExecutable;
    final separator = Platform.pathSeparator;
    final exeDir = exe.substring(0, exe.lastIndexOf(separator));
    final base = (registered == null || registered.trim().isEmpty)
        ? exeDir
        : registered.trim();
    return '$base$separator$kUninstallerFileName';
  }

  void _openGuide() {
    widget.recorder.setHasCompletedOnboarding(false);
    if (!mounted) return;
    setState(() => _guideOpen = true);
  }

  void _finishGuide() {
    widget.recorder.setHasCompletedOnboarding(true);
    if (!mounted) return;
    setState(() => _guideOpen = false);
  }

  Future<void> _requestUninstall() async {
    final s = Strings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.uninstallDialogTitle),
        content: Text(s.uninstallDialogContent),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(s.uninstallCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(s.uninstallConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // 1) 先把内存里的数据和配置落盘；2) 写一个自删的 cmd 交给系统执行。
    await widget.recorder.flushForExit();
    final cmd = File(
      '${Platform.environment['TEMP'] ?? Directory.systemTemp.path}'
      '${Platform.pathSeparator}$kUninstallLaunchFileName',
    );
    final base = _uninstallerPath.substring(
      0,
      _uninstallerPath.lastIndexOf(Platform.pathSeparator),
    );
    final script = <String>[
      '@echo off',
      'timeout /t 2 >nul',
      'start "" "$_uninstallerPath"',
      'del "%~f0"',
    ].join('\r\n');
    try {
      await cmd.writeAsString(script, flush: true);
      // 3) 隐藏启动 cmd，4) 本进程立即退出；base 仅用于日志，不参与删除。
      Logger.info('uninstall', '启动卸载脚本 ${cmd.path} dir=$base');
      final launched = Win32Ffi.shellExecuteOpen(cmd.path);
      if (!launched) {
        Logger.error('uninstall', 'shellExecute 拒绝执行卸载脚本 ${cmd.path}');
        if (!mounted) return;
        _showSnack(context, s.uninstallLaunchFailed.replaceAll(r'$base', base));
        return;
      }
    } catch (error, stackTrace) {
      Logger.error('uninstall', '启动卸载脚本失败', error, stackTrace);
      if (!mounted) return;
      _showSnack(context, s.uninstallLaunchFailed.replaceAll(r'$base', base));
      return;
    }
    Win32Ffi.exitNow();
  }

  Widget _weekCompareLine(Strings s, AppPalette p) {
    final previous = _prevWeekMillis;
    if (previous == 0) {
      return Text(
        s.weekNoData,
        style: TextStyle(fontSize: 11, color: p.muted),
      );
    }
    final diff = (_rangeData?.total.inputMillis ?? 0) - previous;
    if (diff == 0) {
      return Text(
        s.weekCompareSame,
        style: TextStyle(fontSize: 11, color: p.muted),
      );
    }
    final abs = diff.abs();
    final hours = abs ~/ 3600000;
    final minutes = (abs % 3600000) ~/ 60000;
    final color = diff > 0 ? p.accent : p.muted;
    return Row(
      children: <Widget>[
        Icon(
          diff > 0 ? Icons.arrow_upward : Icons.arrow_downward,
          size: 13,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          diff > 0
              ? s.weekCompareMore(hours, minutes)
              : s.weekCompareLess(hours, minutes),
          style: TextStyle(fontSize: 11, color: color),
        ),
      ],
    );
  }

  /// 一次性聚合全年日记录与上一周数据，并算出启动横幅所需的两项数字。
  Future<void> _loadAnnual() async {
    final store = widget.recorder.store;
    if (store == null) return;
    final now = DateTime.now();
    final year = await store.loadRange(DateTime(now.year, 1, 1), now);
    // 集卡首次迁移：老用户按历史记录静默解锁，避免升级后角色一夜清空。
    await widget.recorder.migrateCompanionUnlocks(year.days);
    final map = <String, int>{
      for (final day in year.days) day.date: day.inputMillis,
    };
    // 最近 30 天各应用累计：贴士候选池据此覆盖「以前用过、今天还没用」的应用。
    final recent = <String, int>{};
    final cutoff = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 29));
    for (final day in year.days) {
      final parsed = DateTime.tryParse(day.date);
      if (parsed == null || parsed.isBefore(cutoff)) continue;
      for (final app in day.apps.values) {
        recent[app.appKey] = (recent[app.appKey] ?? 0) + app.totalMillis;
      }
    }
    final roster = buildCompanionRoster(
      year.days,
      now: now,
      aliases: widget.recorder.config.appAliases,
    );
    final previous = await widget.recorder.loadPreviousWeek();
    if (!mounted) return;
    setState(() {
      _annualInput = map;
      _companionRoster = roster;
      _recentAppMillis = recent;
      _prevWeekMillis = previous.total.inputMillis;
      _daysAway = _computeDaysAway(map, now);
      _lastTotalHours = map.values.fold<int>(
        0,
        (sum, millis) => sum + millis,
      ) ~/ 3600000;
      _startupBannerVisible = _daysAway > 3;
    });
    if (_startupBannerVisible) {
      Timer(const Duration(seconds: 6), () {
        if (mounted) setState(() => _startupBannerVisible = false);
      });
    }
  }

  int _computeDaysAway(Map<String, int> map, DateTime now) {
    var cursor = DateTime(now.year, now.month, now.day).subtract(
      const Duration(days: 1),
    );
    while (cursor.year == now.year) {
      final key = formatDateKey(cursor);
      if ((map[key] ?? 0) > 0) {
        return DateTime(now.year, now.month, now.day)
            .difference(cursor)
            .inDays;
      }
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return 0;
  }

  /// 从今天（或昨天）往前数连续达标天数。
  int _streakFor(int goalMillis) {
    final now = DateTime.now();
    var cursor = DateTime(now.year, now.month, now.day);
    if ((_annualInput[formatDateKey(cursor)] ?? 0) < goalMillis) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var count = 0;
    while ((_annualInput[formatDateKey(cursor)] ?? 0) >= goalMillis) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  Future<void> _reload() async {
    final token = ++_loadToken;
    final range = _range;
    setState(() => _loading = true);
    final data = await widget.recorder.loadRange(range);
    // 快速切换范围时只接受最后一次请求的结果。
    if (!mounted || token != _loadToken || range != _range) return;
    setState(() {
      _rangeData = data;
      _loading = false;
    });
  }

  void _selectRange(StatsRange range) {
    if (range == _range) return;
    _lastRangeRefresh = DateTime.now();
    setState(() => _range = range);
    _reload();
  }

  Future<void> _exportCsv() async {
    final path = await widget.onExportCsv();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            path == null ? Strings.of(context).csvFailed : Strings.of(context).exportSuccess(path),
          ),
          duration: const Duration(seconds: 4),
        ),
      );
  }

  /// 卡片之间统一插 12px 间隔，横竖版共用。
  static List<Widget> _withGaps(List<Widget> cards) {
    final out = <Widget>[];
    for (final card in cards) {
      if (out.isNotEmpty) out.add(const SizedBox(height: 12));
      out.add(card);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    return SkinBackdrop(
      child: Stack(
        children: <Widget>[
          Scaffold(
            backgroundColor: Colors.transparent,
            body: ListenableBuilder(
              listenable: widget.recorder,
              builder: (context, _) {
                final snapshot = widget.recorder.snapshot;
                final isPaused = widget.recorder.isPaused;
                final config = widget.recorder.config;

                final total = _range == StatsRange.today
                    ? snapshot.today
                    : (_rangeData?.total ?? DailyRecord.empty());
                final days = _range == StatsRange.today
                    ? <DailyRecord>[snapshot.today]
                    : (_rangeData?.days ?? <DailyRecord>[]);

                final typingValue =
                    _typingDraft ?? config.typingThresholdMs.toDouble();
                final awayValue = _awayDraft ?? (config.awayThresholdMs / 1000);
                final status = isPaused ? TrackingStatus.paused : snapshot.status;

                // 候选池在数据派生条件变化时重建；build 不碰贴士文字。
                // 签名必须覆盖 _buildTipCandidates 用到的全部条件（含最近
                // 30 天用过的应用），否则贴士池不会在条件变化时刷新。
                final usedKeys = <String>{
                  ...snapshot.today.apps.values
                      .where((app) => app.totalMillis > 0)
                      .map((app) => app.appKey),
                  ..._recentAppMillis.keys,
                }.toList()
                  ..sort();
                final todayRecord = snapshot.today;
                final waitHeavy =
                    todayRecord.inputMillis > 0 &&
                    todayRecord.waitMillis / todayRecord.inputMillis > 1.5;
                final hasLongUseApp = todayRecord.apps.values.any(
                  (app) => app.totalMillis > 60 * 60 * 1000,
                );
                final tipSignature =
                    '${config.lang}|${usedKeys.join(',')}|$waitHeavy|$hasLongUseApp';
                if (tipSignature != _tipCandidateKey) {
                  _tipCandidateKey = tipSignature;
                  _tipCandidates = _buildTipCandidates(snapshot.today, config.lang);
                  final picked = _pickTip();
                  _currentSpoken = picked.text.isEmpty
                      ? SpokenTip(
                          appKey: 'generic',
                          speakerName: Strings.fromId(config.lang).tipsTagGeneric,
                          text: genericTipsFor(config.lang).first,
                          lang: config.lang,
                        )
                      : picked;
                }

                // 语言切换后残留的旧语言贴士，在显示前按当前语言校正。
                if (_currentSpoken.lang.isNotEmpty &&
                    _currentSpoken.lang != config.lang) {
                  _currentSpoken = _localizeSpoken(_currentSpoken, config.lang);
                }

                // 周/月数据来自磁盘，停在页面上不会跟着采样自动刷新。
                if (_range != StatsRange.today) {
                  final now = DateTime.now();
                  final last = _lastRangeRefresh;
                  if (!_loading &&
                      (last == null || now.difference(last).inSeconds >= 10)) {
                    _lastRangeRefresh = now;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && _range != StatsRange.today) {
                        unawaited(_reload());
                      }
                    });
                  }
                }

                // 卡片只构造一次：竖版按添加顺序单栏排，横版拆成左右两栏
                // 并各自独立滚动。彩蛋触发点全部在 _Header / _OverviewCard /
                // _SettingsCard 里，两种布局都完整保留。
                final all = <Widget>[];
                final left = <Widget>[];
                final right = <Widget>[];
                void addCard(Widget card, {required bool toLeft}) {
                  all.add(card);
                  (toLeft ? left : right).add(card);
                }

                if (widget.recorder.avatarKeys.isNotEmpty) {
                  addCard(
                    _AvatarStage(
                      status: status,
                      selfForeground: snapshot.selfForeground,
                      recorder: widget.recorder,
                    ),
                    toLeft: true,
                  );
                }
                addCard(
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      s.streakLine(
                        _streakFor(config.dailyGoalMinutes * 60000),
                      ),
                      style: TextStyle(fontSize: 11, color: p.accent),
                    ),
                  ),
                  toLeft: true,
                );
                if (_range == StatsRange.week) {
                  addCard(_weekCompareLine(s, p), toLeft: true);
                }
                addCard(
                  _OverviewCard(
                    range: _range,
                    record: total,
                    onLongPress: _showSelfRecord,
                  ),
                  toLeft: true,
                );
                addCard(
                  config.companionEnabled
                      ? CompanionCard(
                          spoken: _currentSpoken,
                          roster: _companionRoster,
                          style: config.companionArtStyle,
                          strings: s,
                          selectedKey: _selectedSpeakerKey,
                          onSelect: _onCompanionSelect,
                          onShowAll: () => _showAllTips(context),
                          onManage: _showCompanionManage,
                          onGallery: _showCompanionGallery,
                          onHoverChanged: (bool hovering) {
                            if (_companionHover != hovering && mounted) {
                              setState(() => _companionHover = hovering);
                            }
                          },
                          imageFor: widget.recorder.companionImageFor,
                          unlockedKeys: widget.recorder.unlockedCompanions,
                          justUnlockedKey: _justUnlockedKey,
                        )
                      : _UsageTipsCard(
                          tip: _currentTip,
                          onShowAll: () => _showAllTips(context),
                        ),
                  toLeft: false,
                );
                addCard(
                  _CurrentStatus(
                    status: status,
                    currentAppName: snapshot.currentAppName,
                    selfForeground: snapshot.selfForeground,
                    note: snapshot.note,
                  ),
                  toLeft: true,
                );
                addCard(
                  _DistributionCard(range: _range, days: days),
                  toLeft: true,
                );
                addCard(
                  _AppUsageCard(
                    record: total,
                    lang: config.lang,
                    aliases: config.appAliases,
                  ),
                  toLeft: false,
                );
                addCard(
                  _SettingsCard(
                    target: snapshot.target,
                    trayAvailable: widget.trayAvailable,
                    skin: config.skin,
                    onSkinChanged: widget.recorder.setSkin,
                    layout: config.layout,
                    onLayoutChanged: widget.recorder.setLayout,
                    typingMs: typingValue,
                    awaySeconds: awayValue,
                    onTypingChanged: (v) => setState(() => _typingDraft = v),
                    onTypingEnd: (v) {
                      widget.recorder.setTypingThreshold(v.round());
                      setState(() => _typingDraft = null);
                    },
                    onAwayChanged: (v) => setState(() => _awayDraft = v),
                    onAwayEnd: (v) {
                      widget.recorder.setAwayThreshold((v * 1000).round());
                      setState(() => _awayDraft = null);
                    },
                    onAllow: widget.onAllowTarget,
                    onExclude: widget.onExcludeTarget,
                    onUnexclude: widget.onUnexcludeTarget,
                    windowBindings: config.windowBindings,
                    onAddBinding: widget.onAddWindowBinding,
                    onRemoveBinding: widget.onRemoveWindowBinding,
                    portable: widget.portable,
                    autostartEnabled: config.autostartEnabled,
                    onAutostart: widget.onSetAutostart,
                    silentStart: config.silentStart,
                    onSilentStart: widget.onSetSilentStart,
                    hideTrayIcon: config.hideTrayIcon,
                    onHideTrayIcon: widget.onSetHideTrayIcon,
                    tipRotationSec: _tipRotationDraft ?? config.tipRotationSec,
                    onTipRotationChanged: (value) {
                      final seconds = value.round();
                      _tipRotationDraft = seconds;
                      setState(() {});
                      widget.recorder.setTipRotationSec(seconds);
                    },
                    onTipRotationEnd: () {
                      final seconds = _tipRotationDraft;
                      if (seconds != null) {
                        widget.recorder.setTipRotationSec(seconds);
                      }
                      _tipRotationDraft = null;
                      _resetTipsTimer();
                      setState(() {});
                    },
                    lang: config.lang,
                    onLangChanged: (value) {
                      widget.recorder.setLang(value);
                      setState(() {});
                    },
                    onShowGuide: _openGuide,
                    onExitApp: widget.onExitApp,
                    onUninstall: _requestUninstall,
                    uninstallerAvailable: _uninstallerAvailable,
                    onAuthorNote: _showAuthorNote,
                    onDataSovereignty: _showDataSovereignty,
                    onTimeline: _showOpenSourceTimeline,
                    onEggPanel: _showEggPanel,
                    nightOwlSeen: config.eggNightOwlSeen,
                    onExport: _showExportPanel,
                    onBackup: _backup,
                    onRestore: _restore,
                    onAliases: _showAliases,
                    onAnnualReport: _showAnnualReport,
                    restRemindEnabled: config.restRemindEnabled,
                    restRemindMinutes:
                        _restDraft ?? config.restRemindMinutes,
                    pomodoroEnabled: config.pomodoroEnabled,
                    pomodoroMinutes:
                        _pomodoroDraft ?? config.pomodoroMinutes,
                    onRestToggle: widget.recorder.setRestRemindEnabled,
                    onRestChanged: (value) =>
                        setState(() => _restDraft = value.round()),
                    onRestMinutes: (value) {
                      widget.recorder.setRestRemindMinutes(value);
                      setState(() => _restDraft = null);
                    },
                    onPomodoroToggle: widget.recorder.setPomodoroEnabled,
                    onPomodoroChanged: (value) =>
                        setState(() => _pomodoroDraft = value.round()),
                    onPomodoroMinutes: (value) {
                      widget.recorder.setPomodoroMinutes(value);
                      setState(() => _pomodoroDraft = null);
                    },
                    dailyGoalMinutes: _goalDraft ?? config.dailyGoalMinutes,
                    onGoalChanged: (value) =>
                        setState(() => _goalDraft = value.round()),
                    onGoalMinutes: (value) {
                      widget.recorder.setDailyGoalMinutes(value);
                      setState(() => _goalDraft = null);
                    },
                    webAiDetectionEnabled: config.webAiDetectionEnabled,
                    onWebAiDetectionToggle:
                        widget.recorder.setWebAiDetectionEnabled,
                    companionEnabled: config.companionEnabled,
                    onCompanionToggle: widget.recorder.setCompanionEnabled,
                    companionArtStyle: config.companionArtStyle,
                    onCompanionStyleChanged:
                        widget.recorder.setCompanionArtStyle,
                    petTrialEnabled: config.petTrialEnabled,
                    onPetTrialToggle: widget.onSetPetTrial,
                    onOpenPet: widget.onOpenPet,
                    petMotionId: config.petMotionId,
                    onPetMotionChanged: widget.recorder.setPetMotionId,
                  ),
                  toLeft: false,
                );
                addCard(
                  _HeatmapCard(
                    inputByDate: _annualInput,
                    goalMinutes: config.dailyGoalMinutes,
                    layout: config.layout,
                  ),
                  toLeft: false,
                );

                // 鼠标停在 AI 娘卡片上时，锁住「所在那一栏」的垂直滚动，
                // 让滚轮只用于横向切换角色；移开后立刻恢复页面滚动。
                final companionPhysics = _companionHover
                    ? const NeverScrollableScrollPhysics()
                    : null;
                final content = config.layout.isLandscape
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(20, 2, 7, 20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: _withGaps(left),
                              ),
                            ),
                          ),
                          Expanded(
                            child: SingleChildScrollView(
                              physics: companionPhysics,
                              padding: const EdgeInsets.fromLTRB(7, 2, 20, 20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: _withGaps(right),
                              ),
                            ),
                          ),
                        ],
                      )
                    : SingleChildScrollView(
                        physics: companionPhysics,
                        padding: const EdgeInsets.fromLTRB(20, 2, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _withGaps(all),
                        ),
                      );

                return Column(
                  children: <Widget>[
                    if (_bannerVisible)
                      _SummaryBanner(
                        key: ValueKey<int>(_bannerEpoch),
                        lines: <String>[
                          '${s.bannerInput}${formatMinuteSecond(snapshot.today.inputMillis)}',
                          '${s.bannerWait}${formatMinuteSecond(snapshot.today.waitMillis)}',
                          '${s.bannerTotal}${formatMinuteSecond(snapshot.today.totalMillis)}',
                        ],
                        onDismiss: _dismissBanner,
                      ),
                    AnimatedOpacity(
                      opacity: _startupBannerVisible ? 1 : 0,
                      duration: const Duration(milliseconds: 400),
                      child: _startupBannerVisible
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                              child: Text(
                                s.startupLine(_daysAway, _lastTotalHours),
                                style: TextStyle(fontSize: 11, color: p.muted),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    _Header(
                      isPaused: isPaused,
                      onTogglePause: widget.onTogglePause,
                      onExportCsv: _exportCsv,
                      onTitleTap: _showGeographicView,
                    ),
                    if (!widget.trayAvailable)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                        child: const _TrayErrorBanner(),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                      child: _RangeSwitcher(
                        value: _range,
                        loading: _loading,
                        onChanged: _selectRange,
                      ),
                    ),
                    Expanded(child: content),
                  ],
                );
              },
            ),
          ),
          if (_guideOpen)
            _GuidePage(
              portable: widget.portable,
              autostartEnabled: widget.recorder.config.autostartEnabled,
              onAutostart: widget.onSetAutostart,
              onSkip: _finishGuide,
              onFinish: _finishGuide,
              lang: widget.recorder.config.lang,
              onLangChanged: (value) {
                widget.recorder.setLang(value);
                _tipCandidateKey = null;
                setState(() {});
              },
              skin: widget.recorder.config.skin,
              onSkinChanged: widget.recorder.setSkin,
              layout: widget.recorder.config.layout,
              onLayoutChanged: widget.recorder.setLayout,
            ),
        ],
      ),
    );
  }

}

/// 今日概览下方固定卡片：同一时间只渲染一条贴士，文本哈希变则淡入淡出。
class _UsageTipsCard extends StatelessWidget {
  const _UsageTipsCard({required this.tip, required this.onShowAll});

  final String tip;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    return Container(
      height: 96,
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.line),
      ),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                s.usageTipsTitle,
                style: TextStyle(fontSize: 12, color: p.muted),
              ),
              const Spacer(),
              TextButton(
                onPressed: onShowAll,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(s.usageTipsAll, style: TextStyle(fontSize: 12, color: p.accent)),
              ),
            ],
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: RichText(
                key: ValueKey<String>(tip),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  children: _tipSpans(
                    tip.isEmpty ? s.tipsPlaceholder : tip,
                    p,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 托盘左键速览横幅：200ms 从顶部滑入；可见性与 3 秒计时由 HomePage 持有。
class _SummaryBanner extends StatefulWidget {
  const _SummaryBanner({
    super.key,
    required this.lines,
    required this.onDismiss,
  });

  final List<String> lines;
  final VoidCallback onDismiss;

  @override
  State<_SummaryBanner> createState() => _SummaryBannerState();
}

class _SummaryBannerState extends State<_SummaryBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ClipRect(
      child: SlideTransition(
        position: _controller.drive(
          Tween<Offset>(
            begin: const Offset(0, -1),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOut)),
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onDismiss,
          child: Container(
            height: 56,
            width: double.infinity,
            padding: const EdgeInsets.only(left: 16),
            decoration: BoxDecoration(
              color: p.surface,
              border: Border(
                bottom: BorderSide(color: p.line, width: 1),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final line in widget.lines)
                  Text(
                    line,
                    style: TextStyle(
                      fontSize: 14,
                      color: p.ink,
                      height: 1.1,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 首次启动五页引导，与设置区「查看使用指引」共用同一个组件。
/// 引导第六页：四项功能各占一行，右侧用示意色块代替截图。
class _GuideFeatureList extends StatelessWidget {
  const _GuideFeatureList({required this.s, required this.p});

  final Strings s;
  final AppPalette p;

  @override
  Widget build(BuildContext context) {
    final items = <(String title, String desc)>[
      (s.featExportTitle, s.featExportDesc),
      (s.featRestTitle, s.featRestDesc),
      (s.featHeatmapTitle, s.featHeatmapDesc),
      (s.featHotkeyTitle, s.featHotkeyDesc),
    ];
    final shades = <Color>[
      p.accent.withValues(alpha: 0.3),
      p.accent.withValues(alpha: 0.5),
      p.accent.withValues(alpha: 0.7),
      p.accent,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          s.guideBody6,
          style: TextStyle(fontSize: 13, height: 1.6, color: p.ink),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        items[i].$1,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: p.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        items[i].$2,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.4,
                          color: p.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  children: <Widget>[
                    for (var j = 0; j <= i; j++)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(left: 2),
                        decoration: BoxDecoration(
                          color: shades[j],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _GuidePage extends StatefulWidget {
  const _GuidePage({
    required this.portable,
    required this.autostartEnabled,
    required this.onAutostart,
    required this.onSkip,
    required this.onFinish,
    required this.lang,
    required this.onLangChanged,
    required this.skin,
    required this.onSkinChanged,
    required this.layout,
    required this.onLayoutChanged,
  });

  final bool portable;
  final bool autostartEnabled;
  final ValueChanged<bool> onAutostart;
  final VoidCallback onSkip;
  final VoidCallback onFinish;
  final String lang;
  final ValueChanged<String> onLangChanged;
  final AppSkin skin;
  final ValueChanged<AppSkin> onSkinChanged;
  final AppLayout layout;
  final ValueChanged<AppLayout> onLayoutChanged;

  @override
  State<_GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<_GuidePage> {
  int _page = 0;
  Offset _offset = Offset.zero;

  void _next() {
    if (_page < 7) {
      setState(() => _page++);
    } else {
      widget.onFinish();
    }
  }

  void _previous() {
    if (_page > 0) setState(() => _page--);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    return Positioned.fill(
      child: Container(
        color: const Color(0x99000000),
        child: Center(
          child: Transform.translate(
            offset: _offset,
            child: GestureDetector(
              onPanUpdate: (details) {
                setState(() => _offset += details.delta);
              },
              child: Material(
                color: p.surface,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: 420,
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height - 80,
                  ),
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // 引导打开时，第一页顶部常驻显示语言选择。
                      if (_page == 0) ...<Widget>[
                        Wrap(
                          spacing: 6,
                          children: <Widget>[
                            for (final option in _languageChoices)
                              ChoiceChip(
                                label: Text(option.$2),
                                selected: widget.lang == option.$1.id,
                                onSelected: (_) =>
                                    widget.onLangChanged(option.$1.id),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${s.guideTitle(_page)} · ${s.pageCounter(_page)}',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: p.ink,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: widget.onSkip,
                            child: Text(s.guideSkip),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Flexible(
                        child: SingleChildScrollView(
                          child: _page == 5
                              ? _GuideFeatureList(s: s, p: p)
                              : _page == 7
                                  ? _GuideAppearance(
                                      s: s,
                                      skin: widget.skin,
                                      onSkinChanged: widget.onSkinChanged,
                                      layout: widget.layout,
                                      onLayoutChanged: widget.onLayoutChanged,
                                    )
                                  : Text(
                                      s.guideBody(_page),
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.6,
                                        color: p.ink,
                                      ),
                                    ),
                        ),
                      ),
                      if (_page == 4) ...<Widget>[
                        const SizedBox(height: 10),
                        SwitchListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(s.settingAutostart, style: const TextStyle(fontSize: 13)),
                          subtitle: widget.portable
                              ? Text(s.portableAutostartHint,
                                  style: const TextStyle(fontSize: 10.5))
                              : null,
                          value: widget.portable ? false : widget.autostartEnabled,
                          onChanged: widget.portable ? null : widget.onAutostart,
                        ),
                        Text(
                          s.guideDeveloperNote,
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.6,
                            color: p.muted,
                          ),
                        ),
                        Text(
                          s.guidePrivacyNote,
                          style: TextStyle(fontSize: 11, height: 1.4, color: p.muted),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: <Widget>[
                          if (_page > 0)
                            TextButton(
                              onPressed: _previous,
                              child: Text(s.guidePrevious),
                            )
                          else
                            const SizedBox(width: 60),
                          const Spacer(),
                          FilledButton(
                            onPressed: _next,
                            child: Text(_page == 7 ? s.guideStart : s.guideNext),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 引导第 8 页：让用户先看预览再选主题与布局，选择即时生效。
class _GuideAppearance extends StatelessWidget {
  const _GuideAppearance({
    required this.s,
    required this.skin,
    required this.onSkinChanged,
    required this.layout,
    required this.onLayoutChanged,
  });

  final Strings s;
  final AppSkin skin;
  final ValueChanged<AppSkin> onSkinChanged;
  final AppLayout layout;
  final ValueChanged<AppLayout> onLayoutChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          s.guideBody(7),
          style: TextStyle(fontSize: 13, height: 1.6, color: p.ink),
        ),
        const SizedBox(height: 14),
        Text(
          s.settingSkinSection,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: p.ink,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final item in AppSkin.values)
              SkinChoiceCard(
                skin: item,
                label: s.skinLabel(item.id),
                selected: item == skin,
                onTap: () => onSkinChanged(item),
                compact: true,
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          s.settingLayoutSection,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: p.ink,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final item in AppLayout.values)
              LayoutChoiceChip(
                layout: item,
                label: s.layoutLabel(item.id),
                selected: item == layout,
                onTap: () => onLayoutChanged(item),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          s.guideAppearanceHint,
          style: TextStyle(fontSize: 11, height: 1.4, color: p.muted),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.isPaused,
    required this.onTogglePause,
    required this.onExportCsv,
    required this.onTitleTap,
  });

  final bool isPaused;
  final VoidCallback onTogglePause;
  final VoidCallback onExportCsv;
  final VoidCallback onTitleTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[p.accent, const Color(0xFF8B5CF6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.auto_awesome, color: Colors.white, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _EggTapDetector(
                  requiredTaps: 5,
                  onTrigger: onTitleTap,
                  child: Text(
                    s.windowTitle,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                      height: 1.2,
                    ),
                  ),
                ),
                // 暂停状态在主窗口顶部单独显示一处。
                if (isPaused)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      s.statusPaused,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: p.accent,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Tooltip(
            message: s.csvTooltip,
            child: IconButton(
              onPressed: onExportCsv,
              icon: const Icon(Icons.file_download_outlined, size: 18),
              color: p.muted,
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(
                backgroundColor: p.track,
                minimumSize: Size.zero,
                padding: const EdgeInsets.all(7),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Tooltip(
            message: isPaused ? s.resumeTooltip : s.pauseTooltip,
            child: TextButton.icon(
              onPressed: onTogglePause,
              icon: Icon(
                isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                size: 17,
              ),
              label: Text(isPaused ? s.resumeButton : s.pauseButton),
              style: TextButton.styleFrom(
                foregroundColor: isPaused ? const Color(0xFF0E9F6E) : p.muted,
                backgroundColor: isPaused
                    ? const Color(0xFF0E9F6E).withValues(alpha: 0.12)
                    : p.track,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 上部形象区：240px，按状态淡入切换；一张图都没有时整块不渲染。
class _AvatarStage extends StatelessWidget {
  const _AvatarStage({
    required this.status,
    required this.selfForeground,
    required this.recorder,
  });

  final TrackingStatus status;
  final bool selfForeground;
  final Recorder recorder;

  String get _key {
    if (status == TrackingStatus.paused) return 'paused';
    if (status == TrackingStatus.away) return 'away';
    if (status == TrackingStatus.typing) return 'typing';
    if (status == TrackingStatus.waiting) return 'waiting';
    return 'idle';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    final key = _key;
    final path = recorder.avatarPathFor(key);
    return Container(
      height: 240,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: path == null
            ? Center(
                key: ValueKey<String>('empty-$key'),
                child: Text(
                  status == TrackingStatus.outOfScope && selfForeground
                      ? s.selfViewLabel
                      : s.statusLabel(status.name),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: p.muted,
                  ),
                ),
              )
            : Image.file(
                File(path),
                key: ValueKey<String>('img-$key'),
                fit: BoxFit.contain,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
              ),
      ),
    );
  }
}

class _RangeSwitcher extends StatelessWidget {
  const _RangeSwitcher({
    required this.value,
    required this.loading,
    required this.onChanged,
  });

  final StatsRange value;
  final bool loading;
  final ValueChanged<StatsRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    return Row(
      children: <Widget>[
        for (final range in StatsRange.values)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => onChanged(range),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: range == value ? p.accent : p.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: range == value ? p.accent : p.line,
                  ),
                ),
                child: Text(
                  s.rangeLabel(range.name),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    // accent 在纯黑皮肤下是纯白，前景必须走语义色，
                    // 否则选中态变成「白底白字」看不见（v2.4.2 同类问题）。
                    color: range == value ? p.onAccent : p.muted,
                  ),
                ),
              ),
            ),
          ),
        if (loading)
          SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(strokeWidth: 1.6, color: p.muted),
          ),
      ],
    );
  }
}

/// 年度热力图：7 行（星期几）× N 列（周），**宽短**排布。
///
/// 旧版是 53 行 × 7 列的细长竖条；现在横过来，列数随布局变化：
/// 横版 53 列（每周一格，更宽），竖版 27 列（两周一格，稍窄但仍宽短）。
/// 列宽由 LayoutBuilder 按卡片实际可用宽度算，两种布局都不会再细长。
class _HeatmapCard extends StatelessWidget {
  const _HeatmapCard({
    required this.inputByDate,
    required this.goalMinutes,
    required this.layout,
  });

  final Map<String, int> inputByDate;
  final int goalMinutes;
  final AppLayout layout;

  static const int _totalWeeks = 53;
  static const int _daysPerWeek = 7;

  Color _shade(int millis, AppPalette p) {
    if (millis <= 0) return Colors.transparent;
    final hours = millis / 3600000;
    if (hours < 1) return p.accent.withValues(alpha: 0.22);
    if (hours < 2) return p.accent.withValues(alpha: 0.45);
    if (hours < 4) return p.accent.withValues(alpha: 0.7);
    return p.accent.withValues(alpha: 0.95);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    final now = DateTime.now();
    final start = DateTime(now.year, 1, 1);
    final offset = (start.weekday - 1) % 7;
    final isLandscape = layout.isLandscape;

    // 横版尽量铺满一年 53 周；竖版窗口窄，把相邻两周并成一格，
    // 格子更大、整体短一些，但宽高比仍然远大于 1。
    final columns = isLandscape ? _totalWeeks : 27;
    final weeksPerColumn = (_totalWeeks / columns).ceil();
    final double gap = isLandscape ? 1.0 : 2.0;

    // grid[day][col] -> (悬停文案, 该格代表时长)。
    // 合并周时取这两周里同一星期几的峰值，颜色档位仍是「单日时长」。
    final grid = List<List<(String, int)>>.generate(_daysPerWeek, (day) {
      return List<(String, int)>.generate(columns, (col) {
        var millis = 0;
        String? first;
        String? last;
        for (var k = 0; k < weeksPerColumn; k++) {
          final week = col * weeksPerColumn + k;
          if (week >= _totalWeeks) break;
          final date = start.add(Duration(days: week * 7 + day - offset));
          if (date.year != now.year || date.isAfter(now)) continue;
          final key = formatDateKey(date);
          final value = inputByDate[key] ?? 0;
          if (value > millis) millis = value;
          first ??= key;
          last = key;
        }
        if (first == null) return ('', 0);
        final label = last == first ? first : '$first ~ $last';
        return (label, millis);
      });
    });

    return _SectionCard(
      title: s.heatmapTitle,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 一列占「格宽 + 间距」，正好铺满可用宽度，不留横向滚动。
          final double cell =
              (constraints.maxWidth / columns - gap).clamp(
                4.0,
                isLandscape ? 12.0 : 18.0,
              );
          final rows = <Widget>[];
          for (var day = 0; day < _daysPerWeek; day++) {
            final cells = <Widget>[];
            for (var col = 0; col < columns; col++) {
              final (label, millis) = grid[day][col];
              final empty = label.isEmpty;
              final hitGoal = millis >= goalMinutes * 60000;
              final box = Container(
                width: cell,
                height: cell,
                margin: EdgeInsets.all(gap / 2),
                decoration: BoxDecoration(
                  color: _shade(millis, p),
                  border: millis == 0 ? Border.all(color: p.line) : null,
                  borderRadius: BorderRadius.circular(cell / 5),
                ),
                child: hitGoal
                    ? Align(
                        alignment: Alignment.topRight,
                        child: Container(
                          width: cell / 3,
                          height: cell / 3,
                          decoration: const BoxDecoration(
                            color: Color(0xFF7A8499),
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : null,
              );
              cells.add(
                empty
                    ? box
                    : Tooltip(
                        message: '$label · ${formatMinuteSecond(millis)}',
                        child: box,
                      ),
              );
            }
            rows.add(Row(mainAxisSize: MainAxisSize.min, children: cells));
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: rows,
          );
        },
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.child,
    this.trailing,
    this.onLongPress,
  });

  final String title;
  final Widget child;
  final Widget? trailing;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: GestureDetector(
                  onLongPress: onLongPress,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}class _OverviewCard extends StatelessWidget {
  const _OverviewCard({
    required this.range,
    required this.record,
    this.onLongPress,
  });

  final StatsRange range;
  final DailyRecord record;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    final total = record.inputMillis + record.waitMillis;
    final inputRatio = total == 0 ? 0.0 : record.inputMillis / total;
    final waitRatio = total == 0 ? 0.0 : record.waitMillis / total;

    return _SectionCard(
      title: s.overviewTitle(range.name),
      onLongPress: onLongPress,
      trailing: Text(
        _formatRecordDate(record.date, s),
        style: TextStyle(fontSize: 11, color: p.muted),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: _MetricTile(
              label: s.inputDuration,
              icon: Icons.keyboard_alt_outlined,
              color: p.input,
              millis: record.inputMillis,
              ratio: inputRatio,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _MetricTile(
              label: s.waitDuration,
              icon: Icons.hourglass_bottom,
              color: p.wait,
              millis: record.waitMillis,
              ratio: waitRatio,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.millis,
    required this.ratio,
  });

  final String label;
  final IconData icon;
  final Color color;
  final int millis;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: p.muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              Strings.of(context).duration(millis),
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: color,
                height: 1.1,
                fontFeatures: const <FontFeature>[
                  FontFeature.tabularFigures(),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${Strings.of(context).shareOfTotal}${formatPercent(ratio)}',
            style: TextStyle(fontSize: 11, color: p.muted),
          ),
          const SizedBox(height: 6),
          _ShareBar(value: ratio, color: color),
        ],
      ),
    );
  }
}

class _ShareBar extends StatelessWidget {
  const _ShareBar({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final double safe = value.isFinite ? value.clamp(0.0, 1.0) : 0.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 6,
        color: p.track,
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: safe,
          child: DecoratedBox(
            decoration: BoxDecoration(color: color),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _DistributionCard extends StatelessWidget {
  const _DistributionCard({required this.range, required this.days});

  final StatsRange range;
  final List<DailyRecord> days;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    final inputs = <int>[];
    final waits = <int>[];
    final labels = <String>[];

    if (range == StatsRange.today) {
      final day = days.isEmpty ? DailyRecord.empty() : days.first;
      for (var hour = 0; hour < 24; hour++) {
        inputs.add(day.hourlyInput[hour]);
        waits.add(day.hourlyWait[hour]);
        labels.add(hour % 6 == 0 ? '$hour' : '');
      }
    } else {
      final step = days.length <= 14 ? 1 : 5;
      for (var i = 0; i < days.length; i++) {
        inputs.add(days[i].inputMillis);
        waits.add(days[i].waitMillis);
        final parsed = DateTime.tryParse(days[i].date);
        labels.add(
          parsed != null && i % step == 0 ? '${parsed.month}/${parsed.day}' : '',
        );
      }
    }

    var maxTotal = 1;
    for (var i = 0; i < inputs.length; i++) {
      final sum = inputs[i] + waits[i];
      if (sum > maxTotal) maxTotal = sum;
    }

    return _SectionCard(
      title: s.distributionTitle,
      trailing: Text(
        range == StatsRange.today ? s.distributionHourly : s.distributionDaily,
        style: TextStyle(fontSize: 11, color: p.muted),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 104,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                for (var i = 0; i < inputs.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 0.8),
                      child: _StackBar(
                        input: inputs[i],
                        wait: waits[i],
                        maxTotal: maxTotal,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: TextStyle(fontSize: 8, color: p.muted),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            children: <Widget>[
              _LegendDot(color: p.input, label: s.legendInput),
              _LegendDot(color: p.wait, label: s.legendWait),
            ],
          ),
        ],
      ),
    );
  }
}

class _StackBar extends StatelessWidget {
  const _StackBar({
    required this.input,
    required this.wait,
    required this.maxTotal,
  });

  final int input;
  final int wait;
  final int maxTotal;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const double available = 100;
    final total = input + wait;
    if (total == 0) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: Container(height: 2, color: p.track),
      );
    }
    final height = math.max(2.0, total / maxTotal * available);
    final inputHeight = height * input / total;
    final waitHeight = height - inputHeight;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        if (waitHeight > 0) Container(height: waitHeight, color: p.wait),
        if (inputHeight > 0) Container(height: inputHeight, color: p.input),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 11, color: p.muted)),
      ],
    );
  }
}class _AppUsageCard extends StatelessWidget {
  const _AppUsageCard({
    required this.record,
    required this.lang,
    required this.aliases,
  });

  final DailyRecord record;
  final String lang;
  final Map<String, String> aliases;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    final sorted = record.sortedApps;
    final total = sorted.fold<int>(0, (sum, app) => sum + app.totalMillis);

    return _SectionCard(
      title: s.appListTitle,
      trailing: Text(
        s.appCount(sorted.length),
        style: TextStyle(fontSize: 11, color: p.muted),
      ),
      child: sorted.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: Text(
                  s.appListEmpty,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: p.muted, height: 1.4),
                ),
              ),
            )
          : Column(
              children: <Widget>[
                for (var index = 0; index < sorted.length; index++) ...<Widget>[
                  if (index > 0)
                    Divider(height: 16, thickness: 1, color: p.line),
                  _AppUsageRow(
                    usage: sorted[index],
                    overallTotalMillis: total,
                    colorIndex: index,
                    lang: lang,
                    aliases: aliases,
                  ),
                ],
              ],
            ),
    );
  }
}

class _AppUsageRow extends StatelessWidget {
  const _AppUsageRow({
    required this.usage,
    required this.overallTotalMillis,
    required this.colorIndex,
    required this.lang,
    required this.aliases,
  });

  final AppUsage usage;
  final int overallTotalMillis;
  final int colorIndex;
  final String lang;
  final Map<String, String> aliases;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    final displayName = _displayAppName(
      usage.appKey,
      usage.displayName,
      lang,
      aliases,
    );
    final share = overallTotalMillis == 0
        ? 0.0
        : usage.totalMillis / overallTotalMillis;
    final color = _paletteColor(colorIndex, p);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            _AppAvatar(name: displayName, colorIndex: colorIndex),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    s.appUsageLine(
                      s.duration(usage.inputMillis),
                      s.duration(usage.waitMillis),
                    ),
                    style: TextStyle(fontSize: 11, color: p.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  s.duration(usage.totalMillis),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  formatPercent(share),
                  style: TextStyle(fontSize: 10, color: p.muted),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        _ShareBar(value: share, color: color),
      ],
    );
  }
}

/// 统计展示名：用户别名 > 内置应用按界面语言译名 > 记录里保存的名称。
String _displayAppName(
  String appKey,
  String storedName,
  String lang,
  Map<String, String> aliases,
) {
  final alias = aliases[appKey]?.trim();
  if (alias != null && alias.isNotEmpty) return alias;
  return localizedDisplayName(appKey, storedName, lang);
}

Color _paletteColor(int index, AppPalette p) {
  const colors = <Color>[
    Color(0xFF4F6BFF),
    Color(0xFF0E9F6E),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
  ];
  return colors[index % colors.length];
}

class _AppAvatar extends StatelessWidget {
  const _AppAvatar({required this.name, required this.colorIndex});

  final String name;
  final int colorIndex;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = _paletteColor(colorIndex, p);
    final letter = name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _CurrentStatus extends StatelessWidget {
  const _CurrentStatus({
    required this.status,
    required this.currentAppName,
    required this.selfForeground,
    required this.note,
  });

  final TrackingStatus status;
  final String? currentAppName;
  final bool selfForeground;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    final style = _statusStyle(status, p, s);
    final showSelf =
        selfForeground &&
        status != TrackingStatus.away &&
        status != TrackingStatus.paused;
    final showApp =
        status == TrackingStatus.typing || status == TrackingStatus.waiting;
    final label = showSelf ? s.selfViewLabel : style.label;
    final labelColor = showSelf ? p.muted : style.color;
    final appName = currentAppName;

    final String detail;
    if (showSelf) {
      detail = s.selfForegroundDetail;
    } else if (!showApp) {
      detail = '';
    } else if (appName == null || appName.isEmpty) {
      detail = s.noAiDetected;
    } else {
      detail = '${s.currentAppPrefix}$appName';
    }

    final hint = showSelf ? s.selfForegroundHint : style.hint;
    final noteText = note;

    return _SectionCard(
      title: s.currentStatusTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: labelColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: labelColor,
                  height: 1.1,
                ),
              ),
              if (detail.isNotEmpty) ...<Widget>[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 11, color: p.muted),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            hint,
            style: TextStyle(fontSize: 12, color: p.muted, height: 1.4),
          ),
          if (noteText != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              noteText,
              style: TextStyle(fontSize: 11, color: p.danger),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusStyle {
  const _StatusStyle({
    required this.label,
    required this.hint,
    required this.color,
  });

  final String label;
  final String hint;
  final Color color;
}

_StatusStyle _statusStyle(TrackingStatus status, AppPalette p, Strings s) {
  final color = switch (status) {
    TrackingStatus.typing => const Color(0xFF0E9F6E),
    TrackingStatus.waiting => p.accent,
    TrackingStatus.away => p.muted,
    TrackingStatus.paused => const Color(0xFFD97706),
    TrackingStatus.outOfScope => p.muted,
  };
  return _StatusStyle(
    label: s.statusLabel(status.name),
    hint: s.statusHint(status.name),
    color: color,
  );
}class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.target,
    required this.trayAvailable,
    required this.skin,
    required this.onSkinChanged,
    required this.layout,
    required this.onLayoutChanged,
    required this.typingMs,
    required this.awaySeconds,
    required this.onTypingChanged,
    required this.onTypingEnd,
    required this.onAwayChanged,
    required this.onAwayEnd,
    required this.onAllow,
    required this.onExclude,
    required this.onUnexclude,
    required this.windowBindings,
    required this.onAddBinding,
    required this.onRemoveBinding,
    required this.portable,
    required this.autostartEnabled,
    required this.onAutostart,
    required this.silentStart,
    required this.onSilentStart,
    required this.hideTrayIcon,
    required this.onHideTrayIcon,
    required this.tipRotationSec,
    required this.onTipRotationChanged,
    required this.onTipRotationEnd,
    required this.lang,
    required this.onLangChanged,
    required this.onShowGuide,
    required this.onExitApp,
    required this.onUninstall,
    required this.uninstallerAvailable,
    required this.onAuthorNote,
    required this.onDataSovereignty,
    required this.onTimeline,
    required this.onEggPanel,
    required this.nightOwlSeen,
    required this.onExport,
    required this.onBackup,
    required this.onRestore,
    required this.onAliases,
    required this.onAnnualReport,
    required this.restRemindEnabled,
    required this.restRemindMinutes,
    required this.pomodoroEnabled,
    required this.pomodoroMinutes,
    required this.onRestToggle,
    required this.onRestChanged,
    required this.onRestMinutes,
    required this.onPomodoroToggle,
    required this.onPomodoroChanged,
    required this.onPomodoroMinutes,
    required this.dailyGoalMinutes,
    required this.onGoalChanged,
    required this.onGoalMinutes,
    required this.webAiDetectionEnabled,
    required this.onWebAiDetectionToggle,
    required this.companionEnabled,
    required this.onCompanionToggle,
    required this.companionArtStyle,
    required this.onCompanionStyleChanged,
    required this.petTrialEnabled,
    required this.onPetTrialToggle,
    required this.onOpenPet,
    required this.petMotionId,
    required this.onPetMotionChanged,
  });

  final OperationTarget? target;
  final bool trayAvailable;
  final AppSkin skin;
  final ValueChanged<AppSkin> onSkinChanged;
  final AppLayout layout;
  final ValueChanged<AppLayout> onLayoutChanged;
  final double typingMs;
  final double awaySeconds;
  final ValueChanged<double> onTypingChanged;
  final ValueChanged<double> onTypingEnd;
  final ValueChanged<double> onAwayChanged;
  final ValueChanged<double> onAwayEnd;
  final AppKeyAction onAllow;
  final AppKeyAction onExclude;
  final AppKeyAction onUnexclude;
  final List<WindowBinding> windowBindings;
  final ValueChanged<WindowBinding> onAddBinding;
  final ValueChanged<int> onRemoveBinding;
  final bool portable;
  final bool autostartEnabled;
  final ValueChanged<bool> onAutostart;
  final bool silentStart;
  final ValueChanged<bool> onSilentStart;
  final bool hideTrayIcon;
  final ValueChanged<bool> onHideTrayIcon;
  final int tipRotationSec;
  final ValueChanged<double> onTipRotationChanged;
  final VoidCallback onTipRotationEnd;
  final String lang;
  final ValueChanged<String> onLangChanged;
  final VoidCallback onShowGuide;
  final VoidCallback onExitApp;
  final VoidCallback onUninstall;
  final bool uninstallerAvailable;
  final VoidCallback onAuthorNote;
  final VoidCallback onDataSovereignty;
  final VoidCallback onTimeline;
  final VoidCallback onEggPanel;
  final bool nightOwlSeen;
  final VoidCallback onExport;
  final VoidCallback onBackup;
  final VoidCallback onRestore;
  final VoidCallback onAliases;
  final VoidCallback onAnnualReport;
  final bool restRemindEnabled;
  final int restRemindMinutes;
  final bool pomodoroEnabled;
  final int pomodoroMinutes;
  final ValueChanged<bool> onRestToggle;
  final ValueChanged<double> onRestChanged;
  final ValueChanged<int> onRestMinutes;
  final ValueChanged<bool> onPomodoroToggle;
  final ValueChanged<double> onPomodoroChanged;
  final ValueChanged<int> onPomodoroMinutes;
  final int dailyGoalMinutes;
  final ValueChanged<double> onGoalChanged;
  final ValueChanged<int> onGoalMinutes;
  final bool webAiDetectionEnabled;
  final ValueChanged<bool> onWebAiDetectionToggle;
  final bool companionEnabled;
  final ValueChanged<bool> onCompanionToggle;
  final CompanionArtStyle companionArtStyle;
  final ValueChanged<CompanionArtStyle> onCompanionStyleChanged;
  final bool petTrialEnabled;
  final ValueChanged<bool> onPetTrialToggle;
  final VoidCallback onOpenPet;
  final String petMotionId;
  final ValueChanged<String> onPetMotionChanged;

  /// 列出可见顶层窗口，选中后填好表单，确认即写入一条绑定。
  Future<void> _openBindingDialog(BuildContext context) async {
    final s = Strings.of(context);
    final windows = Win32Ffi.listVisibleWindows(excludePid: pid);
    VisibleWindow? selected;
    var type = WindowBindingType.exe;
    final pattern = TextEditingController();
    final appKey = TextEditingController();
    final name = TextEditingController();
    try {
      final binding = await showDialog<WindowBinding>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: Text(s.bindingDialogTitle(windows.length)),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (windows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(s.bindingNoWindows),
                      )
                    else
                      for (final window in windows)
                        ListTile(
                          dense: true,
                          selected: identical(selected, window),
                          title: Text(
                            window.exeBase.isEmpty
                                ? s.bindingUnknownProcess
                                : window.exeBase,
                            style: const TextStyle(fontSize: 12),
                          ),
                          subtitle: Text(
                            '${_clipTitle(window.title)} · PID ${window.pid}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () {
                            final base = window.exeBase;
                            setState(() {
                              selected = window;
                              type = WindowBindingType.exe;
                              pattern.text = base;
                              appKey.text = base;
                              name.text = base;
                            });
                          },
                        ),
                    const Divider(height: 12),
                    Text(s.bindingMatchMode, style: TextStyle(fontSize: 12, color: context.palette.muted)),
                    RadioGroup<WindowBindingType>(
                      groupValue: type,
                      onChanged: (value) {
                        if (value == null || selected == null) return;
                        setState(() {
                          type = value;
                          pattern.text = value == WindowBindingType.exe
                              ? selected!.exeBase
                              : _clipTitle(selected!.title);
                        });
                      },
                      child: Column(
                        children: <Widget>[
                          for (final option in WindowBindingType.values)
                            Row(
                              children: <Widget>[
                                Radio<WindowBindingType>(value: option),
                                Text(
                                  s.bindingTypeLabel(option.id),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    TextField(
                      controller: pattern,
                      decoration: InputDecoration(
                        labelText: s.bindingPatternLabel,
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: appKey,
                      decoration: InputDecoration(
                        labelText: s.bindingAppKeyLabel,
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: name,
                      decoration: InputDecoration(
                        labelText: s.bindingNameLabel,
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(s.bindingCancel),
              ),
              TextButton(
                onPressed: () {
                  if (selected == null ||
                      pattern.text.trim().isEmpty ||
                      appKey.text.trim().isEmpty) {
                    return;
                  }
                  Navigator.of(context).pop(
                    WindowBinding(
                      type: type,
                      pattern: pattern.text.trim(),
                      appKey: appKey.text.trim(),
                      name: name.text.trim().isEmpty
                          ? appKey.text.trim()
                          : name.text.trim(),
                    ),
                  );
                },
                child: Text(s.bindingConfirm),
              ),
            ],
          ),
        ),
      );
      if (binding != null && context.mounted) onAddBinding(binding);
    } finally {
      pattern.dispose();
      appKey.dispose();
      name.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    final current = target;
    final String targetText;
    final targetPrefix = s.targetPrefix;
    if (current == null) {
      targetText = '$targetPrefix${s.targetNoneHint}';
    } else if (current.windowTitle == null) {
      targetText = '$targetPrefix${current.processName} · PID ${current.pid}';
    } else {
      targetText = s.lang == AppLang.en
          ? '$targetPrefix${current.windowTitle} (${current.processName})'
          : '$targetPrefix${current.windowTitle}（${current.processName}）';
    }

    return _SectionCard(
      title: s.settingPrivacySection,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _InfoLine(icon: Icons.desktop_windows_outlined, text: targetText),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _ActionButton(
                label: s.exportData,
                icon: Icons.file_download_outlined,
                onPressed: onExport,
              ),
              _ActionButton(
                label: s.backupData,
                icon: Icons.backup_outlined,
                onPressed: onBackup,
              ),
              _ActionButton(
                label: s.restoreData,
                icon: Icons.restore_outlined,
                onPressed: onRestore,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _ActionButton(
                label: s.settingAddToAllow,
                icon: Icons.playlist_add,
                onPressed: current == null
                    ? null
                    : () {
                        onAllow(current.appKey);
                        _showSnack(
                          context,
                          '${s.allowedSnack}${current.processName}${s.allowedTipDetail}',
                        );
                      },
              ),
              _ActionButton(
                label: s.settingExclude,
                icon: Icons.block,
                onPressed: current == null
                    ? null
                    : () {
                        onExclude(current.appKey);
                        _showSnack(context, '${s.excludedSnack}${current.processName}');
                      },
              ),
              _ActionButton(
                label: s.settingUnexclude,
                icon: Icons.undo,
                onPressed: current == null
                    ? null
                    : () {
                        onUnexclude(current.appKey);
                        _showSnack(context, '${s.unexcludedSnack}${current.processName}');
                      },
              ),
            ],
          ),
          const SizedBox(height: 8),
          _ActionButton(
            label: s.aliasEntry,
            icon: Icons.label_outline,
            onPressed: onAliases,
          ),
          _ActionButton(
            label: s.annualReportEntry,
            icon: Icons.bar_chart_outlined,
            onPressed: onAnnualReport,
          ),
          Divider(height: 22, thickness: 1, color: p.line),
          Text(
            s.settingWindowBinding,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _ActionButton(
                label: s.settingBindWindow,
                icon: Icons.link,
                onPressed: () => _openBindingDialog(context),
              ),
              _ActionButton(
                label: s.settingViewGuide,
                icon: Icons.help_outline,
                onPressed: onShowGuide,
              ),
            ],
          ),
          if (windowBindings.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            for (var i = 0; i < windowBindings.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${s.bindingTypeLabel(windowBindings[i].type.id)} · ${windowBindings[i].pattern} → ${windowBindings[i].name}',
                        style: TextStyle(fontSize: 11, color: p.muted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      onPressed: () => onRemoveBinding(i),
                      icon: const Icon(Icons.close, size: 15),
                      color: p.danger,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      tooltip: s.settingRemoveBinding,
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 7),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(s.settingWebAiDetection,
                style: const TextStyle(fontSize: 12)),
            subtitle: Text(s.hintWebAiDetection,
                style: const TextStyle(fontSize: 10.5)),
            value: webAiDetectionEnabled,
            onChanged: (value) => onWebAiDetectionToggle(value),
          ),
          _InfoLine(
            icon: Icons.privacy_tip_outlined,
            text: s.privacyBindingTitle,
          ),
          Divider(height: 22, thickness: 1, color: p.line),
          Text(
            s.settingStartupSection,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 6),
          _InfoLine(icon: Icons.keyboard_outlined, text: s.hotkeyHint),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(s.settingAutostart, style: const TextStyle(fontSize: 12)),
            subtitle: Text(
              portable ? s.portableAutostartHint : s.settingAutostartHint,
              style: const TextStyle(fontSize: 10.5),
            ),
            value: portable ? false : autostartEnabled,
            onChanged: portable ? null : (value) => onAutostart(value),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(s.settingSilentStart, style: const TextStyle(fontSize: 12)),
            value: silentStart,
            onChanged: autostartEnabled ? (value) => onSilentStart(value) : null,
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(s.settingHideTrayIcon, style: const TextStyle(fontSize: 12)),
            value: hideTrayIcon,
            onChanged: silentStart ? (value) => onHideTrayIcon(value) : null,
          ),
          _InfoLine(
            icon: Icons.info_outline,
            text: s.hideTrayHint,
          ),
          _InfoLine(
            icon: Icons.info_outline,
            text: s.silentAutostartHint,
          ),
          const SizedBox(height: 7),
          _InfoLine(
            icon: Icons.info_outline,
            text: s.hideTrayReopenHint,
          ),
          Divider(height: 22, thickness: 1, color: p.line),
          Text(
            s.settingAppearanceSection,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            s.settingSkinSection,
            style: TextStyle(fontSize: 11, color: p.muted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final item in AppSkin.values)
                SkinChoiceCard(
                  skin: item,
                  label: s.skinLabel(item.id),
                  selected: item == skin,
                  onTap: () => onSkinChanged(item),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            s.settingLayoutSection,
            style: TextStyle(fontSize: 11, color: p.muted),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final item in AppLayout.values)
                LayoutChoiceChip(
                  layout: item,
                  label: s.layoutLabel(item.id),
                  selected: item == layout,
                  onTap: () => onLayoutChanged(item),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(s.companionEnabled,
                style: const TextStyle(fontSize: 12)),
            value: companionEnabled,
            onChanged: onCompanionToggle,
          ),
          Text(
            s.companionStyleSection,
            style: TextStyle(fontSize: 11, color: p.muted),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final item in CompanionArtStyle.values)
                ChoiceChip(
                  label: Text(s.companionStyleLabel(item.id)),
                  selected: item == companionArtStyle,
                  onSelected: (_) => onCompanionStyleChanged(item),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            s.companionOriginalNotice,
            style: TextStyle(fontSize: 10, color: p.muted, height: 1.4),
          ),
          const SizedBox(height: 12),
          // ---- 桌宠（试行）：默认关闭 ----
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(s.petTrialEnabled,
                style: const TextStyle(fontSize: 12)),
            subtitle: Text(
              s.petTrialEnabledHint,
              style: TextStyle(fontSize: 10, color: p.muted, height: 1.35),
            ),
            value: petTrialEnabled,
            onChanged: onPetTrialToggle,
          ),
          if (petTrialEnabled) ...<Widget>[
            const SizedBox(height: 2),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: onOpenPet,
                icon: const Icon(Icons.pets, size: 14),
                label: Text(s.petOpenButton,
                    style: const TextStyle(fontSize: 11)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              s.petTrialSection,
              style: TextStyle(fontSize: 11, color: p.muted),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                ChoiceChip(
                  label: Text(s.petMotionAuto),
                  selected: petMotionId == kPetMotionAuto,
                  onSelected: (_) => onPetMotionChanged(kPetMotionAuto),
                ),
                for (final t in kPetMotionTemplates.where((e) => e.available))
                  ChoiceChip(
                    label: Text(s.petMotionName(t.nameKey)),
                    selected: petMotionId == t.id,
                    onSelected: (_) => onPetMotionChanged(t.id),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              s.petMotionNotice,
              style: TextStyle(fontSize: 10, color: p.muted, height: 1.4),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            s.settingLanguageSection,
            style: TextStyle(fontSize: 12, color: p.muted),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: <Widget>[
              for (final option in _languageChoices)
                ChoiceChip(
                  label: Text(option.$2),
                  selected: lang == option.$1.id,
                  onSelected: (_) => onLangChanged(option.$1.id),
                ),
            ],
          ),
          Divider(height: 22, thickness: 1, color: p.line),
          _SliderRow(
            label: s.settingTypingThreshold,
            valueText: s.millisecondsValue(typingMs.round()),
            hint: s.hintTypingThreshold,
            value: typingMs,
            min: kTypingMinMs.toDouble(),
            max: kTypingMaxMs.toDouble(),
            divisions: (kTypingMaxMs - kTypingMinMs) ~/ 100,
            onChanged: onTypingChanged,
            onChangeEnd: onTypingEnd,
          ),
          const SizedBox(height: 8),
          _SliderRow(
            label: s.settingAwayThreshold,
            valueText: s.secondsValue(awaySeconds.round()),
            hint: s.hintAwayThreshold,
            value: awaySeconds,
            min: 30,
            max: 600,
            divisions: 57,
            onChanged: onAwayChanged,
            onChangeEnd: onAwayEnd,
          ),
          Divider(height: 22, thickness: 1, color: p.line),
          Text(
            s.usageTipsTitle,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 8),
          _SliderRow(
            label: s.settingTipRotation,
            valueText: s.secondsValue(tipRotationSec),
            hint: s.hintTipRotation,
            value: tipRotationSec.toDouble(),
            min: kTipRotationMinSec.toDouble(),
            max: kTipRotationMaxSec.toDouble(),
            divisions: kTipRotationMaxSec - kTipRotationMinSec,
            onChanged: onTipRotationChanged,
            onChangeEnd: (double _) => onTipRotationEnd(),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(s.restRemindEnabled, style: const TextStyle(fontSize: 12)),
            value: restRemindEnabled,
            onChanged: onRestToggle,
          ),
          _SliderRow(
            label: s.restRemindMinutes,
            valueText: s.minutesValue(restRemindMinutes),
            hint: '',
            value: restRemindMinutes.toDouble(),
            min: 20,
            max: 120,
            divisions: 100,
            onChanged: onRestChanged,
            onChangeEnd: (value) => onRestMinutes(value.round()),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(s.pomodoroEnabled, style: const TextStyle(fontSize: 12)),
            value: pomodoroEnabled,
            onChanged: onPomodoroToggle,
          ),
          _SliderRow(
            label: s.pomodoroMinutes,
            valueText: s.minutesValue(pomodoroMinutes),
            hint: '',
            value: pomodoroMinutes.toDouble(),
            min: 10,
            max: 60,
            divisions: 50,
            onChanged: onPomodoroChanged,
            onChangeEnd: (value) => onPomodoroMinutes(value.round()),
          ),
          _SliderRow(
            label: s.dailyGoal,
            valueText: s.minutesValue(dailyGoalMinutes),
            hint: '',
            value: dailyGoalMinutes.toDouble(),
            min: 30,
            max: 600,
            divisions: 114,
            onChanged: onGoalChanged,
            onChangeEnd: (value) => onGoalMinutes(value.round()),
          ),
          Divider(height: 22, thickness: 1, color: p.line),
          _EggTapDetector(
            requiredTaps: 7,
            onTrigger: onDataSovereignty,
            child: _InfoLine(
              icon: Icons.shield_outlined,
              text: s.privacyOnlyAppName,
            ),
          ),
          const SizedBox(height: 7),
          _InfoLine(
            icon: Icons.apps,
            text: s.builtInAppsLine(
              kBuiltInAiApps.length,
              builtInAppNamesFor(s.lang.id),
            ),
          ),
          const SizedBox(height: 7),
          _InfoLine(
            icon: Icons.image_outlined,
            text: s.privacyAvatarHint,
          ),
          const SizedBox(height: 7),
          _InfoLine(
            icon: Icons.info_outline,
            text: s.trayCloseHint,
          ),
          if (!trayAvailable) ...<Widget>[
            const SizedBox(height: 10),
            const _TrayErrorBanner(),
          ],
          const SizedBox(height: 18),
          _ActionButton(
            label: s.settingExit,
            icon: Icons.logout,
            onPressed: onExitApp,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: uninstallerAvailable ? onUninstall : null,
            icon: const Icon(Icons.delete_forever_outlined, size: 15),
            label: Text(s.settingUninstall),
            style: OutlinedButton.styleFrom(
              foregroundColor: p.danger,
              backgroundColor: Colors.transparent,
              side: BorderSide(color: p.danger),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          if (!uninstallerAvailable) ...<Widget>[
            const SizedBox(height: 6),
            _InfoLine(
              icon: Icons.info_outline,
              text: s.uninstallerMissing,
            ),
          ],
          _ActionButton(
            label: s.selfCheck,
            icon: Icons.fact_check_outlined,
            onPressed: () =>
                unawaited(CrashReporter.instance.showSelfCheckDialog(context)),
          ),
          const SizedBox(height: 8),
          _ActionButton(
            label: s.eggPanelTitle,
            icon: Icons.egg_outlined,
            onPressed: onEggPanel,
          ),
          const SizedBox(height: 8),
          Divider(height: 22, thickness: 1, color: p.line),
          Text(
            s.settingAbout,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 8),
          _VersionTapDetector(
            onFiveTaps: () {
              unawaited(
                CrashReporter.instance.handle(
                  StateError(s.crashSimulatedError),
                  StackTrace.current,
                ),
              );
            },
            child: Text(
              s.versionLabel(kAppVersion),
              style: TextStyle(fontSize: 11.5, color: p.muted),
            ),
          ),
          _AuthorNoteTapDetector(
            onFiveTaps: onAuthorNote,
            child: Text(
              s.authorLabel(kAppAuthor),
              style: TextStyle(fontSize: 11.5, color: p.muted),
            ),
          ),
          _EggTapDetector(
            requiredTaps: 7,
            onTrigger: onTimeline,
            child: Text(
              s.aboutLicense,
              style: TextStyle(fontSize: 11.5, color: p.muted),
            ),
          ),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: onAuthorNote,
            child: Text(
              s.eggAuthorNoteLink,
              style: TextStyle(fontSize: 11, color: p.accent),
            ),
          ),
          () {
            if (!(nightOwlSeen &&
                (DateTime.now().hour >= 23 || DateTime.now().hour <= 4))) {
              return const SizedBox.shrink();
            }
            final now = DateTime.now();
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                s.eggLateNight(now.hour, now.minute),
                style: TextStyle(fontSize: 11, color: p.muted),
              ),
            );
          }(),
          const SizedBox(height: 10),
          _ActionButton(
            label: s.crashClearSuppression,
            icon: Icons.cleaning_services_outlined,
            onPressed: () async {
              await CrashReporter.instance.clearSuppressed();
              if (context.mounted) {
                _showSnack(context, s.crashSuppressionCleared);
              }
            },
          ),
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueText,
    required this.hint,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final String label;
  final String valueText;
  final String hint;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
            const Spacer(),
            Text(
              valueText,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.accent,
                fontFeatures: const <FontFeature>[
                  FontFeature.tabularFigures(),
                ],
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(
            value: value.isFinite ? value.clamp(min, max) : min,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ),
        if (hint.isNotEmpty)
          Text(
            hint,
            style: TextStyle(fontSize: 10.5, color: p.muted, height: 1.3),
          ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 15),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: BorderSide(color: p.line),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
        ),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        disabledForegroundColor: p.muted.withValues(alpha: 0.5),
      ),
    );
  }
}

class _TrayErrorBanner extends StatelessWidget {
  const _TrayErrorBanner();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = Strings.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: p.track,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline, size: 16, color: p.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              s.trayUnavailableHint,
              style: TextStyle(fontSize: 11, height: 1.4, color: p.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 14, color: p.muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 11.5, color: p.muted, height: 1.45),
          ),
        ),
      ],
    );
  }
}

void _showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
}

/// 窗口标题截断到 40 字，只在绑定对话框里展示。
String _clipTitle(String title) =>
    title.length <= 40 ? title : '${title.substring(0, 40)}…';

/// 0~1 的比例转成整数百分比。
String formatPercent(double ratio) {
  final safe = ratio.isFinite ? ratio.clamp(0.0, 1.0) : 0.0;
  return '${(safe * 100).round()}%';
}

String _formatDateLabel(DateTime date, Strings s) => s.formatDate(date);

String _formatRecordDate(String date, Strings s) {
  final parsed = DateTime.tryParse(date);
  return parsed == null ? date : _formatDateLabel(parsed, s);
}

/// 从安装日算起的天数，安装当天算第 1 天。
int _daysSince(String dateKey) {
  final parsed = DateTime.tryParse(dateKey);
  if (parsed == null) return 1;
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day)
      .difference(DateTime(parsed.year, parsed.month, parsed.day))
      .inDays + 1;
}

/// 把 "[标签] 正文" 拆成两段：标签小一号灰字，正文常规样式。
List<InlineSpan> _tipSpans(
  String text,
  AppPalette p, {
  double fontSize = 13,
}) {
  final bodyStyle = TextStyle(fontSize: fontSize, color: p.ink, height: 1.4);
  if (text.startsWith('[')) {
    final end = text.indexOf(']');
    if (end > 1 && end + 1 < text.length && text[end + 1] == ' ') {
      return <InlineSpan>[
        TextSpan(
          text: text.substring(0, end + 1),
          style: TextStyle(
            fontSize: fontSize - 1,
            color: p.muted,
            height: 1.4,
          ),
        ),
        TextSpan(text: text.substring(end + 2), style: bodyStyle),
      ];
    }
  }
  return <InlineSpan>[TextSpan(text: text, style: bodyStyle)];
}

/// 版本号连点五次触发一次模拟错误，用于手动验证报告 UI。
class _VersionTapDetector extends StatefulWidget {
  const _VersionTapDetector({required this.child, required this.onFiveTaps});

  final Widget child;
  final VoidCallback onFiveTaps;

  @override
  State<_VersionTapDetector> createState() => _VersionTapDetectorState();
}

class _VersionTapDetectorState extends State<_VersionTapDetector> {
  int _taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () {
          _taps++;
          if (_taps >= 5) {
            _taps = 0;
            widget.onFiveTaps();
          }
        },
        child: widget.child,
      );
}

/// 作者名五连点，间隔超过 800ms 重新计数。
class _AuthorNoteTapDetector extends StatefulWidget {
  const _AuthorNoteTapDetector({required this.child, required this.onFiveTaps});

  final Widget child;
  final VoidCallback onFiveTaps;

  @override
  State<_AuthorNoteTapDetector> createState() => _AuthorNoteTapDetectorState();
}

class _AuthorNoteTapDetectorState extends State<_AuthorNoteTapDetector> {
  int _taps = 0;
  DateTime? _lastTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () {
          final now = DateTime.now();
          final last = _lastTap;
          if (last == null || now.difference(last).inMilliseconds > 800) {
            _taps = 0;
          }
          _lastTap = now;
          _taps++;
          if (_taps >= 5) {
            _taps = 0;
            _lastTap = null;
            widget.onFiveTaps();
          }
        },
        child: widget.child,
      );
}

/// 通用彩蛋连点检测：间隔超过 800ms 重新计数。
class _EggTapDetector extends StatefulWidget {
  const _EggTapDetector({
    required this.child,
    required this.requiredTaps,
    required this.onTrigger,
  });

  final Widget child;
  final int requiredTaps;
  final VoidCallback onTrigger;

  @override
  State<_EggTapDetector> createState() => _EggTapDetectorState();
}

class _EggTapDetectorState extends State<_EggTapDetector> {
  int _taps = 0;
  DateTime? _lastTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () {
          final now = DateTime.now();
          final last = _lastTap;
          if (last == null || now.difference(last).inMilliseconds > 800) {
            _taps = 0;
          }
          _lastTap = now;
          _taps++;
          if (_taps >= widget.requiredTaps) {
            _taps = 0;
            _lastTap = null;
            widget.onTrigger();
          }
        },
        child: widget.child,
      );
}

/// 年度报告卡片：数字摘要 + 常用应用排行 + 时段柱状图 + 连续打卡。
///
/// 放在 RepaintBoundary 里供「保存分享图」导出；只用语义色，浅深主题都可读。
class _AnnualReportCard extends StatelessWidget {
  const _AnnualReportCard({
    required this.report,
    required this.insight,
    required this.strings,
  });

  final AnnualReport report;
  final EfficiencyInsight insight;
  final Strings strings;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final maxHour = insight.hours.fold<int>(
      0,
      (m, h) => h.inputMillis > m ? h.inputMillis : m,
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '${report.year}',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              color: p.accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.annualReportTitle,
            style: TextStyle(fontSize: 14, color: p.muted),
          ),
          const SizedBox(height: 16),
          // 数字摘要：两列。
          _statRow(p, <(String, String)>[
            (strings.annualTotalInput, strings.duration(report.totalInputMillis)),
            (strings.annualTotalWait, strings.duration(report.totalWaitMillis)),
            (strings.annualActiveDays, '${report.activeDays}'),
            (strings.annualAvgPerDay, strings.duration(report.dailyAverageMillis)),
            (strings.annualBestDay, report.bestDay.isEmpty
                ? '-'
                : '${report.bestDay} · ${strings.duration(report.bestDayMillis)}'),
            (strings.annualInputRatio, formatPercent(report.inputRatio)),
          ]),
          const SizedBox(height: 16),
          // 连续打卡。
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: p.accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.local_fire_department_outlined,
                    size: 18, color: p.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${strings.annualCurrentStreak} ${report.currentStreak}'
                    '${strings.annualStreakUnit} · '
                    '${strings.annualLongestStreak} ${report.longestStreak}'
                    '${strings.annualStreakUnit}',
                    style: TextStyle(fontSize: 12, color: p.ink),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // 常用应用排行。
          Text(
            strings.annualTopApps,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 8),
          for (final item in report.topApps)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      item.name,
                      style: TextStyle(fontSize: 12, color: p.ink),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    strings.duration(item.millis),
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          // 黄金时段。
          Text(
            strings.annualBestHour,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${strings.annualBestHour}: ${_hourLabel(insight.bestHour)} · '
            '${strings.annualBestWeekday}: ${strings.weekdayName(insight.bestWeekday)}',
            style: TextStyle(fontSize: 12, color: p.muted),
          ),
          const SizedBox(height: 10),
          Text(
            strings.annualHourChart,
            style: TextStyle(fontSize: 11, color: p.muted),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 72,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                for (final h in insight.hours)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: Container(
                        height: maxHour == 0
                            ? 2
                            : 4 + 60 * (h.inputMillis / maxHour),
                        decoration: BoxDecoration(
                          color: h.hour == insight.bestHour
                              ? p.accent
                              : p.accent.withValues(alpha: 0.35),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _hourLabel(int hour) =>
      '${hour.toString().padLeft(2, '0')}:00';

  Widget _statRow(AppPalette p, List<(String, String)> items) {
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      final left = items[i];
      final right = i + 1 < items.length ? items[i + 1] : null;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: <Widget>[
              Expanded(child: _stat(p, left.$1, left.$2)),
              const SizedBox(width: 12),
              Expanded(
                child: right == null
                    ? const SizedBox.shrink()
                    : _stat(p, right.$1, right.$2),
              ),
            ],
          ),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  Widget _stat(AppPalette p, String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: TextStyle(fontSize: 10.5, color: p.muted)),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      );
}
