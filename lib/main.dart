import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show ValueNotifier, kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'services/record_store.dart';
import 'services/recorder.dart';
import 'services/single_instance.dart';
import 'services/tray_service.dart';
import 'services/window_service.dart';
import 'services/win32_ffi.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  void logInit(int step, String text) =>
      Logger.info('init', 'step $step $text');

  logInit(1, 'WidgetsFlutterBinding.ensureInitialized');
  WidgetsFlutterBinding.ensureInitialized();

  // 先拿到支持目录并初始化日志，后面的单实例判定才会写进日志文件。
  logInit(2, 'getApplicationSupportDirectory');
  final supportDir = await getApplicationSupportDirectory();
  final store = RecordStore(supportDir);
  // 首启目录还不存在：先统一建好，再做任何文件打开或读取。
  logInit(3, 'ensureDirectoriesSync root/records/logs/avatars');
  store.ensureDirectoriesSync();
  logInit(4, 'Logger.init');
  Logger.init(root: supportDir, verbose: kDebugMode);
  Logger.info('main', '启动 supportPath=${supportDir.path}');

  // 启动早期读一次配置：第二实例据此决定是否静默唤醒，主实例据此决定是否静默启动。
  logInit(5, 'loadConfig early');
  final earlyConfig = await store.loadConfig();
  // 静默依赖自启、隐藏托盘依赖静默；脏配置在这里夹回合法组合。
  final silentAtStart = earlyConfig.silentStart && earlyConfig.autostartEnabled;
  final hideTrayAtStart = earlyConfig.hideTrayIcon && silentAtStart;

  // The lock must be taken before any window or tray is created so a second
  // launch exits quietly instead of flashing a window.
  logInit(6, 'SingleInstance.acquire');
  final acquiredLock = await SingleInstance.acquire();
  logInit(7, 'acquire done held=${acquiredLock != null}');
  if (acquiredLock == null) {
    Logger.warn('main', '已有实例在运行，退出本次启动');
    // 隐藏托盘时再次运行 exe：用命名事件唤醒常驻实例显示窗口并恢复托盘。
    final event = Win32Ffi.openShowEvent(kShowWindowEventName);
    final signaled = Win32Ffi.setShowEvent(event);
    Win32Ffi.closeEvent(event);
    if (!hideTrayAtStart || !signaled) {
      Win32Ffi.showInfoMessage(
        '$kAppName 已在运行。请通过系统托盘图标打开主窗口。',
      );
    }
    exit(0);
  }
  final singleInstance = acquiredLock;

  // 旧版自启值名先迁到新值名，再做失效清理；迁不动只记 WARN，不挡住启动。
  Autostart.migrateLegacy();
  // 自启项指向的 exe 已经不在了就清掉，避免每次开机弹错误框。
  Autostart.clearStale();
  final recorder = Recorder(store: store);
  debugPrint('[MAIN] Recorder 已构造');
  final windowService = WindowService();
  final trayService = TrayService();
  // 纯内存触发信号：托盘左键 -> HomePage 横幅，不写 config、不落盘。
  final bannerTrigger = ValueNotifier<int>(0);
  var exiting = false;
  Timer? wakeTimer;

  // 常驻实例poll命名事件；收到信号就显示主窗口并恢复托盘。
  final showEvent = Win32Ffi.createShowEvent(kShowWindowEventName);
  void startWakeWatcher() {
    wakeTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!Win32Ffi.isShowEventSignaled(showEvent)) return;
      Win32Ffi.resetShowEvent(showEvent);
      Logger.info('main', '收到唤醒事件，显示主窗口并恢复托盘');
      unawaited(windowService.show());
      trayService.setVisible(true);
      recorder.setHideTrayIcon(false);
      trayService.setSilent(recorder.config.silentStart);
    });
  }

  Future<void> exitApp() async {
    if (exiting) return;
    exiting = true;
    wakeTimer?.cancel();
    Win32Ffi.closeEvent(showEvent);
    // 先停采样，再拆托盘和窗口：退出过程中不再读原生状态。
    await recorder.close();
    // 先摘掉关闭拦截并解除 preventClose，再销毁窗口，避免关闭请求被
    // onWindowClose 又拦一次。
    await windowService.prepareExit();
    await trayService.dispose();
    await singleInstance.release();
    try {
      await windowService.destroy();
    } catch (_) {
      // Fall through to the hard exit below.
    }
    exit(0);
  }

  Future<void> togglePause() async {
    final next = !recorder.isPaused;
    recorder.setPaused(next);
    trayService.setPaused(next);
  }

  /// 设置区与托盘菜单共用的自启切换入口，注册表与配置一起改。
  Future<void> setAutostart(bool enabled) async {
    recorder.setAutostart(enabled);
    if (enabled) {
      Autostart.enable();
    } else {
      Autostart.disable();
    }
    trayService.refreshAutostart();
    trayService.setSilent(recorder.config.silentStart);
    trayService.setVisible(!recorder.config.hideTrayIcon);
  }

  Future<void> toggleAutostart() =>
      setAutostart(!recorder.config.autostartEnabled);

  Future<void> setSilentStart(bool enabled) async {
    recorder.setSilentStart(enabled);
    trayService.setSilent(recorder.config.silentStart);
  }

  Future<void> setHideTrayIcon(bool hidden) async {
    recorder.setHideTrayIcon(hidden);
    trayService.setVisible(!recorder.config.hideTrayIcon);
  }

  Future<void> openDataDir() async {
    final dir = Directory(
      '${supportDir.path}${Platform.pathSeparator}$kRecordsDirName',
    );
    if (!await dir.exists()) await dir.create(recursive: true);
    await Process.run('explorer.exe', <String>[dir.path]);
  }

  Future<void> showTodaySummary() async {
    if (!await windowService.isVisible()) {
      await windowService.show();
    }
    // 只递增序号；横幅数据由 HomePage 从 recorder 实时读取。
    bannerTrigger.value++;
  }

  logInit(8, 'TrayService.initialize');
  final trayReady = await trayService.initialize(
    onShowWindow: windowService.show,
    onTogglePause: togglePause,
    onToggleAutostart: toggleAutostart,
    onOpenDataDir: openDataDir,
    onLeftClick: showTodaySummary,
    onExit: exitApp,
    autostartEnabled: () => recorder.config.autostartEnabled,
    silent: silentAtStart,
    visible: !hideTrayAtStart,
  );

  logInit(9, 'trayReady=$trayReady');
  // Close-to-tray is only safe when there is a tray icon to restore the
  // window from. Otherwise closing the window exits the app normally.
  logInit(10, 'WindowService.initialize');
  await windowService.initialize(
    preventClose: trayReady,
    onExitRequested: () => unawaited(exitApp()),
    showOnStart: !silentAtStart,
  );

  logInit(11, 'Recorder.initialize');
  await recorder.initialize();
  logInit(12, 'Recorder.initialize done');
  // 配置说开自启、注册表却没有时补写一次；默认配置下不会写注册表。
  if (recorder.config.autostartEnabled && !Autostart.isEnabled()) {
    Autostart.enable();
  }
  startWakeWatcher();
  recorder.start();

  logInit(13, 'runApp');
  runApp(
    AiTimekeeperApp(
      recorder: recorder,
      trayAvailable: trayReady,
      bannerTrigger: bannerTrigger,
      onTogglePause: togglePause,
      onAllowTarget: recorder.allowApp,
      onExcludeTarget: recorder.excludeApp,
      onUnexcludeTarget: recorder.unexcludeApp,
      onExportCsv: recorder.exportCsv,
      onAddWindowBinding: recorder.addWindowBinding,
      onRemoveWindowBinding: recorder.removeWindowBindingAt,
      onSetAutostart: setAutostart,
      onSetSilentStart: setSilentStart,
      onSetHideTrayIcon: setHideTrayIcon,
      onExitApp: exitApp,
    ),
  );
}

ThemeMode _themeModeOf(AppThemeMode mode) => switch (mode) {
  AppThemeMode.system => ThemeMode.system,
  AppThemeMode.light => ThemeMode.light,
  AppThemeMode.dark => ThemeMode.dark,
};

/// light / dark 两套主题共用一套调色板扩展，界面只认 AppPalette。
ThemeData _buildTheme(Brightness brightness) {
  final palette = brightness == Brightness.dark
      ? AppPalette.dark
      : AppPalette.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF4F6BFF),
      brightness: brightness,
    ),
  );
  return base.copyWith(
    scaffoldBackgroundColor: palette.background,
    extensions: <ThemeExtension<dynamic>>[palette],
    snackBarTheme: SnackBarThemeData(
      backgroundColor: palette.inverseSurface,
      contentTextStyle: TextStyle(color: palette.inverseInk, fontSize: 13),
    ),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: palette.accent,
      thumbColor: palette.accent,
      inactiveTrackColor: palette.track,
    ),
  );
}

class AiTimekeeperApp extends StatelessWidget {
  const AiTimekeeperApp({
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
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: recorder,
      builder: (context, _) => MaterialApp(
        title: kAppName,
        debugShowCheckedModeBanner: false,
        theme: _buildTheme(Brightness.light),
        darkTheme: _buildTheme(Brightness.dark),
        themeMode: _themeModeOf(recorder.config.themeMode),
        home: HomePage(
          recorder: recorder,
          trayAvailable: trayAvailable,
          bannerTrigger: bannerTrigger,
          onTogglePause: onTogglePause,
          onAllowTarget: onAllowTarget,
          onExcludeTarget: onExcludeTarget,
          onUnexcludeTarget: onUnexcludeTarget,
          onExportCsv: onExportCsv,
          onAddWindowBinding: onAddWindowBinding,
          onRemoveWindowBinding: onRemoveWindowBinding,
          onSetAutostart: onSetAutostart,
          onSetSilentStart: onSetSilentStart,
          onSetHideTrayIcon: onSetHideTrayIcon,
          onExitApp: onExitApp,
        ),
      ),
    );
  }
}
