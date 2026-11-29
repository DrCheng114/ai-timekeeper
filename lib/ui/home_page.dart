import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../usage_tips.dart';
import '../services/record_store.dart';
import '../services/recorder.dart';
import '../services/win32_ffi.dart';

/// 全应用调色板：浅色/深色各一套，界面只读这里的语义色。
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.line,
    required this.input,
    required this.wait,
    required this.danger,
    required this.track,
    required this.accent,
    required this.inverseSurface,
    required this.inverseInk,
  });

  final Color background;
  final Color surface;
  final Color ink;
  final Color muted;
  final Color line;
  final Color input;
  final Color wait;
  final Color danger;
  final Color track;
  final Color accent;
  final Color inverseSurface;
  final Color inverseInk;

  static const AppPalette light = AppPalette(
    background: Color(0xFFF4F6FB),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF1F2430),
    muted: Color(0xFF7A8499),
    line: Color(0xFFE8EAF2),
    input: Color(0xFF3B82F6),
    wait: Color(0xFFF59E0B),
    danger: Color(0xFFB42318),
    track: Color(0xFFEEF0F6),
    accent: Color(0xFF4F6BFF),
    inverseSurface: Color(0xFF1F2430),
    inverseInk: Color(0xFFFFFFFF),
  );

  static const AppPalette dark = AppPalette(
    background: Color(0xFF15171C),
    surface: Color(0xFF1E212A),
    ink: Color(0xFFE8EAF2),
    muted: Color(0xFF9AA3B5),
    line: Color(0xFF2C303B),
    input: Color(0xFF60A5FA),
    wait: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    track: Color(0xFF2A2E39),
    accent: Color(0xFF6D82FF),
    inverseSurface: Color(0xFFE8EAF2),
    inverseInk: Color(0xFF15171C),
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? ink,
    Color? muted,
    Color? line,
    Color? input,
    Color? wait,
    Color? danger,
    Color? track,
    Color? accent,
    Color? inverseSurface,
    Color? inverseInk,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      line: line ?? this.line,
      input: input ?? this.input,
      wait: wait ?? this.wait,
      danger: danger ?? this.danger,
      track: track ?? this.track,
      accent: accent ?? this.accent,
      inverseSurface: inverseSurface ?? this.inverseSurface,
      inverseInk: inverseInk ?? this.inverseInk,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return AppPalette(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      ink: mix(ink, other.ink),
      muted: mix(muted, other.muted),
      line: mix(line, other.line),
      input: mix(input, other.input),
      wait: mix(wait, other.wait),
      danger: mix(danger, other.danger),
      track: mix(track, other.track),
      accent: mix(accent, other.accent),
      inverseSurface: mix(inverseSurface, other.inverseSurface),
      inverseInk: mix(inverseInk, other.inverseInk),
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

/// 前台是本程序自己时的状态文字。
const String _selfViewLabel = '查看统计';

typedef AppKeyAction = void Function(String appKey);
typedef CsvExporter = Future<String?> Function();

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.recorder,
    required this.trayAvailable,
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
    required this.onExitApp,
  });

  final Recorder recorder;
  final bool trayAvailable;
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
  late bool _guideOpen;
  late String _uninstallerPath;
  late bool _uninstallerAvailable;

  // 横幅只活在页面状态里：可见性、序号和收起计时都不进 config。
  bool _bannerVisible = false;
  int _bannerEpoch = 0;
  Timer? _bannerTimer;

  // 小贴士轮播：单条随机，候选池随今日数据变化，计时器按配置重建。
  Timer? _tipsTimer;
  int _tipRotationSec = kTipRotationDefaultSec;
  List<String> _tipCandidates = const <String>[];
  String _currentTip = '';

  @override
  void initState() {
    super.initState();
    _guideOpen = !widget.recorder.config.hasCompletedOnboarding;
    _uninstallerPath = _resolveUninstallerPath();
    _uninstallerAvailable = File(_uninstallerPath).existsSync();
    widget.bannerTrigger.addListener(_onBannerTriggered);
    widget.recorder.addListener(_onRecorderChanged);
    _tipRotationSec = widget.recorder.config.tipRotationSec;
    _resetTipsTimer();
    _reload();
  }

  @override
  void dispose() {
    widget.bannerTrigger.removeListener(_onBannerTriggered);
    widget.recorder.removeListener(_onRecorderChanged);
    _bannerTimer?.cancel();
    _tipsTimer?.cancel();
    super.dispose();
  }

  /// 配置变更时先取消旧计时器再按当前间隔重建，避免叠加。
  void _onRecorderChanged() {
    final seconds = widget.recorder.config.tipRotationSec;
    if (seconds == _tipRotationSec) return;
    _tipRotationSec = seconds;
    _resetTipsTimer();
  }

  void _resetTipsTimer() {
    _tipsTimer?.cancel();
    _tipsTimer = Timer.periodic(
      Duration(seconds: widget.recorder.config.tipRotationSec),
      (_) {
        if (!mounted) return;
        setState(() => _currentTip = _pickTip());
      },
    );
  }

  /// 从候选池随机取一条，排除当前正在显示的；池里只有一条时允许重复。
  String _pickTip() {
    final pool = _tipCandidates;
    if (pool.isEmpty) return '';
    if (pool.length == 1) return pool.first;
    final others = pool.where((text) => text != _currentTip).toList();
    final source = others.isEmpty ? pool : others;
    return source[math.Random().nextInt(source.length)];
  }

  /// 候选池：今日 ≥10 分钟应用的全部贴士 + 通用补足 + 数据派生贴士。
  List<String> _buildTipCandidates(DailyRecord today) {
    final pool = <String>[];
    for (final app in today.apps.values) {
      if (app.totalMillis < 10 * 60 * 1000) continue;
      final tips = kAllSoftTips[app.appKey];
      if (tips == null) continue;
      for (final tip in tips) {
        pool.add(tip.text);
      }
    }
    if (pool.length < 3) {
      final random = math.Random();
      while (pool.length < 3) {
        pool.add(kGenericTips[random.nextInt(kGenericTips.length)]);
      }
    }
    if (today.inputMillis > 0 &&
        today.waitMillis / today.inputMillis > 1.5) {
      pool.add('等待时长明显多于输入时长，说明多轮追问偏多，建议一次性把需求写清');
    }
    for (final app in today.apps.values) {
      if (app.totalMillis > 60 * 60 * 1000) {
        pool.add(
          '已连续使用 ${(app.totalMillis / 60000).round()} 分钟，建议起身活动',
        );
        break;
      }
    }
    return pool;
  }

  /// 「全部」面板：列出今日有使用记录的全部应用及其贴士。
  void _showAllTips(BuildContext context, DailyRecord today) {
    final p = context.palette;
    final apps = today.apps.values.toList()
      ..sort((a, b) => b.totalMillis.compareTo(a.totalMillis));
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
                '全部使用小贴士',
                style: TextStyle(fontSize: 15, color: p.ink),
              ),
              const SizedBox(height: 8),
              for (final app in apps) ...<Widget>[
                Text(
                  app.displayName,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 8),
                for (final tip in kAllSoftTips[app.appKey] ?? const <UsageTip>[])
                  Padding(
                    padding: const EdgeInsets.only(left: 8, bottom: 8),
                    child: Text(
                      '· ${tip.text}',
                      style: TextStyle(fontSize: 12, color: p.muted, height: 1.4),
                    ),
                  ),
                Divider(color: p.line, height: 1),
                const SizedBox(height: 8),
              ],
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('卸载问记'),
        content: const Text(
          '确认后先保存当前数据，再启动卸载程序。卸载由安装程序完成，本程序不会自行删除任何文件。',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确认卸载'),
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
      Win32Ffi.shellExecuteOpen(cmd.path);
    } catch (error, stackTrace) {
      Logger.error('uninstall', '启动卸载脚本失败', error, stackTrace);
      if (!mounted) return;
      _showSnack(context, '无法启动卸载程序，请手动运行 $base 下的卸载器。');
      return;
    }
    Win32Ffi.exitNow();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    final data = await widget.recorder.loadRange(_range);
    if (!mounted) return;
    setState(() {
      _rangeData = data;
      _loading = false;
    });
  }

  void _selectRange(StatsRange range) {
    if (range == _range) return;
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
            path == null ? '导出失败：没有可用的数据目录' : '已导出：$path',
          ),
          duration: const Duration(seconds: 4),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      children: <Widget>[
        Scaffold(
      backgroundColor: p.background,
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

          // 贴士候选池与今日数据同步；卡片不随 range 切换而变化。
          _tipCandidates = _buildTipCandidates(snapshot.today);
          if (_currentTip.isEmpty || !_tipCandidates.contains(_currentTip)) {
            _currentTip = _pickTip();
          }

          return Column(
            children: <Widget>[
              if (_bannerVisible)
                _SummaryBanner(
                  key: ValueKey<int>(_bannerEpoch),
                  lines: <String>[
                    '今日输入  ${formatMinuteSecond(snapshot.today.inputMillis)}',
                    '今日等待  ${formatMinuteSecond(snapshot.today.waitMillis)}',
                    '今日合计  ${formatMinuteSecond(snapshot.today.totalMillis)}',
                  ],
                  onDismiss: _dismissBanner,
                ),
              _Header(
                isPaused: isPaused,
                onTogglePause: widget.onTogglePause,
                onExportCsv: _exportCsv,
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
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (widget.recorder.avatarKeys.isNotEmpty) ...<Widget>[
                        _AvatarStage(
                          status: status,
                          selfForeground: snapshot.selfForeground,
                          recorder: widget.recorder,
                        ),
                        const SizedBox(height: 12),
                      ],
                      _OverviewCard(range: _range, record: total),
                      const SizedBox(height: 12),
                      _UsageTipsCard(
                        tip: _currentTip,
                        onShowAll: () => _showAllTips(context, snapshot.today),
                      ),
                      const SizedBox(height: 12),
                      _CurrentStatus(
                        status: status,
                        currentAppName: snapshot.currentAppName,
                        selfForeground: snapshot.selfForeground,
                        note: snapshot.note,
                      ),
                      const SizedBox(height: 12),
                      _DistributionCard(range: _range, days: days),
                      const SizedBox(height: 12),
                      _AppUsageCard(record: total),
                      const SizedBox(height: 12),
                      _SettingsCard(
                        target: snapshot.target,
                        trayAvailable: widget.trayAvailable,
                        themeMode: config.themeMode,
                        onThemeMode: (mode) =>
                            widget.recorder.setThemeMode(mode),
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
                        autostartEnabled: config.autostartEnabled,
                        onAutostart: widget.onSetAutostart,
                        silentStart: config.silentStart,
                        onSilentStart: widget.onSetSilentStart,
                        hideTrayIcon: config.hideTrayIcon,
                        onHideTrayIcon: widget.onSetHideTrayIcon,
                        tipRotationSec: config.tipRotationSec,
                        onTipRotationChanged: (value) =>
                            widget.recorder.setTipRotationSec(value.round()),
                        onShowGuide: _openGuide,
                        onUninstall: _requestUninstall,
                        uninstallerAvailable: _uninstallerAvailable,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
      ),
        if (_guideOpen)
          _GuidePage(
            autostartEnabled: widget.recorder.config.autostartEnabled,
            onAutostart: widget.onSetAutostart,
            onSkip: _finishGuide,
            onFinish: _finishGuide,
          ),
      ],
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
                '使用小贴士',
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
                child: Text('全部', style: TextStyle(fontSize: 12, color: p.accent)),
              ),
            ],
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                tip,
                key: ValueKey<int>(tip.hashCode),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: p.ink, height: 1.4),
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
class _GuidePage extends StatefulWidget {
  const _GuidePage({
    required this.autostartEnabled,
    required this.onAutostart,
    required this.onSkip,
    required this.onFinish,
  });

  final bool autostartEnabled;
  final ValueChanged<bool> onAutostart;
  final VoidCallback onSkip;
  final VoidCallback onFinish;

  @override
  State<_GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<_GuidePage> {
  int _page = 0;
  Offset _offset = Offset.zero;

  static const List<String> _titles = <String>[
    '欢迎使用问记',
    '时长怎么算',
    '五种状态',
    '你能用到什么',
    '准备开始',
  ];

  static const List<String> _bodies = <String>[
    '问记只统计你在 AI 应用中的输入与等待时长。它不读取、不保存你输入的任何内容，所有记录都留在你的电脑上。',
    '键盘按下后 2 秒内算「输入中」；超过 2 分钟没有任何按键算「已离开」，计时自动暂停。两个判定阈值都可以在设置里调整。',
    '输入中：正在 AI 应用中打字。\n等待中：已输入，正在等 AI 回复。\n已离开：太久没有按键。\n已暂停：你手动暂停了记录。\n不计时：当前窗口不在统计范围。',
    '托盘左键看今日速览；导出最近 90 天的 CSV；查看时段分布图；切换今日、本周、本月；把任意窗口绑定到统计；按需开启开机自启。',
    '默认不开启开机自启。你可以随时在设置里改。你的输入内容永远不会被记录或上传。',
  ];

  void _next() {
    if (_page < 4) {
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
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${_titles[_page]} · ${_page + 1}/5',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: p.ink,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: widget.onSkip,
                            child: const Text('跳过'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Flexible(
                        child: SingleChildScrollView(
                          child: Text(
                            _bodies[_page],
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
                          title: const Text('开机自启', style: TextStyle(fontSize: 13)),
                          value: widget.autostartEnabled,
                          onChanged: widget.onAutostart,
                        ),
                        Text(
                          '本软件由 DrCheng114 独立开发，作者为在读本科生，非计算机专业，全部代码借助 AI 辅助完成。\n'
                          '项目完全开源，采用 MIT 许可证。你可以自由修改源码，并以自己的名义发布自制版本，无需征得作者同意。',
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.6,
                            color: p.muted,
                          ),
                        ),
                        Text(
                          '隐私说明：只按软件名识别窗口，不读取输入内容；标题仅在主动绑定时读取，且不会写入日志或记录文件。',
                          style: TextStyle(fontSize: 11, height: 1.4, color: p.muted),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: <Widget>[
                          if (_page > 0)
                            TextButton(
                              onPressed: _previous,
                              child: const Text('上一步'),
                            )
                          else
                            const SizedBox(width: 60),
                          const Spacer(),
                          FilledButton(
                            onPressed: _next,
                            child: Text(_page == 4 ? '开始使用' : '下一步'),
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

class _Header extends StatelessWidget {
  const _Header({
    required this.isPaused,
    required this.onTogglePause,
    required this.onExportCsv,
  });

  final bool isPaused;
  final VoidCallback onTogglePause;
  final VoidCallback onExportCsv;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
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
            child: Text(
              kAppName,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: p.ink,
                height: 1.2,
              ),
            ),
          ),
          Tooltip(
            message: '导出 CSV（最近 90 天）',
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
            message: isPaused ? '继续记录' : '暂停记录',
            child: TextButton.icon(
              onPressed: onTogglePause,
              icon: Icon(
                isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                size: 17,
              ),
              label: Text(isPaused ? '继续' : '暂停'),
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
                      ? _selfViewLabel
                      : status.label,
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
                  range.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: range == value ? Colors.white : p.muted,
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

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
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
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
  const _OverviewCard({required this.range, required this.record});

  final StatsRange range;
  final DailyRecord record;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final total = record.inputMillis + record.waitMillis;
    final inputRatio = total == 0 ? 0.0 : record.inputMillis / total;
    final waitRatio = total == 0 ? 0.0 : record.waitMillis / total;

    return _SectionCard(
      title: '${range.label}概览',
      trailing: Text(
        _formatRecordDate(record.date),
        style: TextStyle(fontSize: 11, color: p.muted),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: _MetricTile(
              label: '输入时长',
              icon: Icons.keyboard_alt_outlined,
              color: p.input,
              millis: record.inputMillis,
              ratio: inputRatio,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _MetricTile(
              label: '等待时长',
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
              formatDuration(millis),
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
            '占比 ${formatPercent(ratio)}',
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
      title: '时段分布',
      trailing: Text(
        range == StatsRange.today ? '按小时 · 分钟' : '按天 · 分钟',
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
              _LegendDot(color: p.input, label: '输入'),
              _LegendDot(color: p.wait, label: '等待'),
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
  const _AppUsageCard({required this.record});

  final DailyRecord record;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final sorted = record.sortedApps;
    final total = sorted.fold<int>(0, (sum, app) => sum + app.totalMillis);

    return _SectionCard(
      title: '分项列表',
      trailing: Text(
        '${sorted.length} 个',
        style: TextStyle(fontSize: 11, color: p.muted),
      ),
      child: sorted.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: Text(
                  '还没有累加任何时长，切到 AI 应用并开始输入即可。',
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
  });

  final AppUsage usage;
  final int overallTotalMillis;
  final int colorIndex;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final share = overallTotalMillis == 0
        ? 0.0
        : usage.totalMillis / overallTotalMillis;
    final color = _paletteColor(colorIndex, p);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            _AppAvatar(name: usage.displayName, colorIndex: colorIndex),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    usage.displayName,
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
                    '输入 ${formatDuration(usage.inputMillis)} · 等待 ${formatDuration(usage.waitMillis)}',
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
                  formatDuration(usage.totalMillis),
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
    final style = _statusStyle(status, p);
    final showSelf =
        selfForeground &&
        status != TrackingStatus.away &&
        status != TrackingStatus.paused;
    final showApp =
        status == TrackingStatus.typing || status == TrackingStatus.waiting;
    final label = showSelf ? _selfViewLabel : style.label;
    final labelColor = showSelf ? p.muted : style.color;
    final appName = currentAppName;

    final String detail;
    if (showSelf) {
      detail = '本程序在前台';
    } else if (!showApp) {
      detail = '';
    } else if (appName == null || appName.isEmpty) {
      detail = '未检测到 AI 应用';
    } else {
      detail = '当前：$appName';
    }

    final hint = showSelf ? '本程序在前台，不会计入统计。' : style.hint;
    final noteText = note;

    return _SectionCard(
      title: '当前状态',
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

_StatusStyle _statusStyle(TrackingStatus status, AppPalette p) {
  final color = switch (status) {
    TrackingStatus.typing => const Color(0xFF0E9F6E),
    TrackingStatus.waiting => p.accent,
    TrackingStatus.away => p.muted,
    TrackingStatus.paused => const Color(0xFFD97706),
    TrackingStatus.outOfScope => p.muted,
  };
  final hint = switch (status) {
    TrackingStatus.typing => '正在 AI 应用中输入，自动记录输入时长。',
    TrackingStatus.waiting => '等待 AI 回复，或切换到 AI 应用开始输入。',
    TrackingStatus.away => '超过离开阈值没有按键，暂时停止计时。',
    TrackingStatus.paused => '记录已暂停，点击右上角“继续”恢复计时。',
    TrackingStatus.outOfScope => '当前窗口不在统计范围，切到 AI 应用才会开始计时。',
  };
  return _StatusStyle(label: status.label, hint: hint, color: color);
}class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.target,
    required this.trayAvailable,
    required this.themeMode,
    required this.onThemeMode,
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
    required this.autostartEnabled,
    required this.onAutostart,
    required this.silentStart,
    required this.onSilentStart,
    required this.hideTrayIcon,
    required this.onHideTrayIcon,
    required this.tipRotationSec,
    required this.onTipRotationChanged,
    required this.onShowGuide,
    required this.onUninstall,
    required this.uninstallerAvailable,
  });

  final OperationTarget? target;
  final bool trayAvailable;
  final AppThemeMode themeMode;
  final ValueChanged<AppThemeMode> onThemeMode;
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
  final bool autostartEnabled;
  final ValueChanged<bool> onAutostart;
  final bool silentStart;
  final ValueChanged<bool> onSilentStart;
  final bool hideTrayIcon;
  final ValueChanged<bool> onHideTrayIcon;
  final int tipRotationSec;
  final ValueChanged<double> onTipRotationChanged;
  final VoidCallback onShowGuide;
  final VoidCallback onUninstall;
  final bool uninstallerAvailable;

  /// 列出可见顶层窗口，选中后填好表单，确认即写入一条绑定。
  Future<void> _openBindingDialog(BuildContext context) async {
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
            title: Text('绑定窗口 · 共 ${windows.length} 个'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (windows.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text('没有可绑定的可见窗口。'),
                      )
                    else
                      for (final window in windows)
                        ListTile(
                          dense: true,
                          selected: identical(selected, window),
                          title: Text(
                            window.exeBase.isEmpty ? '未知进程' : window.exeBase,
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
                    Text('匹配方式', style: TextStyle(fontSize: 12, color: context.palette.muted)),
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
                                  option.label,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    TextField(
                      controller: pattern,
                      decoration: const InputDecoration(
                        labelText: '匹配串（进程基名或标题关键字）',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: appKey,
                      decoration: const InputDecoration(
                        labelText: '应用标识 appKey',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: '显示名称',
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
                child: const Text('取消'),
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
                child: const Text('确认'),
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
    final current = target;
    final String targetText;
    if (current == null) {
      targetText = '操作对象：暂无（先把窗口切到别的程序再切回来）';
    } else if (current.windowTitle == null) {
      targetText = '操作对象：${current.processName} · PID ${current.pid}';
    } else {
      targetText = '操作对象：${current.windowTitle}（${current.processName}）';
    }

    return _SectionCard(
      title: '隐私与设置',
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
                label: '加入名单',
                icon: Icons.playlist_add,
                onPressed: current == null
                    ? null
                    : () {
                        onAllow(current.appKey);
                        _showSnack(
                          context,
                          '已加入 ${current.processName}（该软件下次启动时生效）',
                        );
                      },
              ),
              _ActionButton(
                label: '排除窗口',
                icon: Icons.block,
                onPressed: current == null
                    ? null
                    : () {
                        onExclude(current.appKey);
                        _showSnack(context, '已排除 ${current.processName}');
                      },
              ),
              _ActionButton(
                label: '取消排除',
                icon: Icons.undo,
                onPressed: current == null
                    ? null
                    : () {
                        onUnexclude(current.appKey);
                        _showSnack(context, '已取消排除 ${current.processName}');
                      },
              ),
            ],
          ),
          Divider(height: 22, thickness: 1, color: p.line),
          Text(
            '窗口绑定',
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
                label: '绑定窗口',
                icon: Icons.link,
                onPressed: () => _openBindingDialog(context),
              ),
              _ActionButton(
                label: '查看使用指引',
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
                        '${windowBindings[i].type.label} · ${windowBindings[i].pattern} → ${windowBindings[i].name}',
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
                      tooltip: '删除绑定',
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 7),
          _InfoLine(
            icon: Icons.privacy_tip_outlined,
            text: '仅在你主动绑定窗口时读取标题，标题不会写入日志或记录文件。',
          ),
          Divider(height: 22, thickness: 1, color: p.line),
          Text(
            '启动',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('开机自启', style: TextStyle(fontSize: 12)),
            subtitle: const Text('关闭时同时删除新旧两个自启值', style: TextStyle(fontSize: 10.5)),
            value: autostartEnabled,
            onChanged: (value) => onAutostart(value),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('静默启动', style: TextStyle(fontSize: 12)),
            value: silentStart,
            onChanged: autostartEnabled ? (value) => onSilentStart(value) : null,
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('隐藏托盘图标', style: TextStyle(fontSize: 12)),
            value: hideTrayIcon,
            onChanged: silentStart ? (value) => onHideTrayIcon(value) : null,
          ),
          _InfoLine(
            icon: Icons.info_outline,
            text: '静默启动需先开启开机自启；关闭自启会自动关闭静默与隐藏托盘。',
          ),
          const SizedBox(height: 7),
          _InfoLine(
            icon: Icons.info_outline,
            text: '隐藏托盘后再次运行程序，即可显示主窗口并恢复托盘图标。',
          ),
          Divider(height: 22, thickness: 1, color: p.line),
          Text(
            '外观',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (final mode in AppThemeMode.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => onThemeMode(mode),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: mode == themeMode ? p.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: mode == themeMode ? p.accent : p.line,
                        ),
                      ),
                      child: Text(
                        mode.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: mode == themeMode ? Colors.white : p.muted,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Divider(height: 22, thickness: 1, color: p.line),
          _SliderRow(
            label: '打字判定',
            valueText: '${typingMs.round()} 毫秒',
            hint: '键盘停止多久后不再算“输入”，500~5000ms',
            value: typingMs,
            min: kTypingMinMs.toDouble(),
            max: kTypingMaxMs.toDouble(),
            divisions: (kTypingMaxMs - kTypingMinMs) ~/ 100,
            onChanged: onTypingChanged,
            onChangeEnd: onTypingEnd,
          ),
          const SizedBox(height: 8),
          _SliderRow(
            label: '离开判定',
            valueText: '${awaySeconds.round()} 秒',
            hint: '超过多久没按键判为“已离开”，30~600 秒',
            value: awaySeconds,
            min: 30,
            max: 600,
            divisions: 57,
            onChanged: onAwayChanged,
            onChangeEnd: onAwayEnd,
          ),
          Divider(height: 22, thickness: 1, color: p.line),
          Text(
            '使用小贴士',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 8),
          _SliderRow(
            label: '轮播间隔',
            valueText: '$tipRotationSec 秒',
            hint: '贴士卡片每隔多久换一条，3~60 秒',
            value: tipRotationSec.toDouble(),
            min: kTipRotationMinSec.toDouble(),
            max: kTipRotationMaxSec.toDouble(),
            divisions: kTipRotationMaxSec - kTipRotationMinSec,
            onChanged: onTipRotationChanged,
            onChangeEnd: onTipRotationChanged,
          ),
          Divider(height: 22, thickness: 1, color: p.line),
          _InfoLine(
            icon: Icons.shield_outlined,
            text: '只按软件名识别，不读取聊天内容，全部数据存在本机。',
          ),
          const SizedBox(height: 7),
          _InfoLine(
            icon: Icons.apps,
            text: '内置识别 ${kBuiltInAiApps.length} 项：$kBuiltInAppNames。',
          ),
          const SizedBox(height: 7),
          _InfoLine(
            icon: Icons.image_outlined,
            text: '形象图可选：把 typing/waiting/away/paused/idle.png 放进数据目录的 avatars 文件夹即可。',
          ),
          const SizedBox(height: 7),
          _InfoLine(
            icon: Icons.info_outline,
            text: '关闭窗口后仍在托盘运行；左键点击托盘看今日速览。',
          ),
          if (!trayAvailable) ...<Widget>[
            const SizedBox(height: 10),
            const _TrayErrorBanner(),
          ],
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: uninstallerAvailable ? onUninstall : null,
            icon: const Icon(Icons.delete_forever_outlined, size: 15),
            label: const Text('卸载问记'),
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
              text: '未找到卸载程序，按钮不可用。',
            ),
          ],
          Divider(height: 22, thickness: 1, color: p.line),
          Text(
            '关于',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '问记 v$kAppVersion',
            style: TextStyle(fontSize: 11.5, color: p.muted),
          ),
          Text(
            '作者 $kAppAuthor',
            style: TextStyle(fontSize: 11.5, color: p.muted),
          ),
          Text(
            'MIT License · 开源可修改',
            style: TextStyle(fontSize: 11.5, color: p.muted),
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
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: p.danger.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.danger.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.error_outline, size: 16, color: p.danger),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '托盘初始化失败：关闭窗口将直接退出程序。',
              style: TextStyle(fontSize: 11, height: 1.4, color: p.danger),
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

/// 毫秒转成人读的时长。
String formatDuration(int millis) {
  final safe = millis < 0 ? 0 : millis;
  final seconds = (safe + 500) ~/ 1000;
  if (seconds < 60) return '$seconds 秒';
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  if (hours > 0) return '$hours 小时 $minutes 分';
  return '$minutes 分 ${seconds % 60} 秒';
}

/// 0~1 的比例转成整数百分比。
String formatPercent(double ratio) {
  final safe = ratio.isFinite ? ratio.clamp(0.0, 1.0) : 0.0;
  return '${(safe * 100).round()}%';
}

String _formatDateLabel(DateTime date) {
  const weekdays = <String>['一', '二', '三', '四', '五', '六', '日'];
  return '${date.month}月${date.day}日 · 周${weekdays[date.weekday - 1]}';
}

String _formatRecordDate(String date) {
  final parsed = DateTime.tryParse(date);
  return parsed == null ? date : _formatDateLabel(parsed);
}
