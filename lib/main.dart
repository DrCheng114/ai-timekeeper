import 'dart:async';
import 'dart:ffi' as ffi;
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart'
    show FlutterError, PlatformDispatcher, ValueNotifier, kDebugMode;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:material_ui/material_ui.dart';

import 'crash_reporter.dart';
import 'i18n.dart';
import 'models.dart';
import 'services/notification_service.dart';
import 'services/record_store.dart';
import 'services/recorder.dart';
import 'services/single_instance.dart';
import 'services/tray_service.dart';
import 'services/window_service.dart';
import 'services/win32_ffi.dart';
import 'ui/app_theme.dart';
import 'ui/companion_pet.dart';
import 'ui/home_page.dart';

/// 固定 AppUserModelID，须与 setup.iss 的 [Icons] 段一致。
const String _kAppUserModelId = '{C1F3A2E7-5B6D-4A8F-9E21-7D4C0B9A6F13}';

void _setAppUserModelId() {
  if (!Platform.isWindows) return;
  try {
    final shell32 = ffi.DynamicLibrary.open('shell32.dll');
    final setId = shell32.lookupFunction<
        ffi.Int32 Function(ffi.Pointer<ffi.Uint16>),
        int Function(ffi.Pointer<ffi.Uint16>)>(
      'SetCurrentProcessExplicitAppUserModelID',
    );
    final ptr = _kAppUserModelId.toNativeUtf16().cast<ffi.Uint16>();
    final hr = setId(ptr);
    calloc.free(ptr);
    if (hr < 0) Logger.warn('aumid', '设置 AppUserModelID 失败 hr=$hr');
  } catch (error) {
    Logger.warn('aumid', '设置 AppUserModelID 失败 $error');
  }
}

Future<void> main() async {
  void logInit(int step, String text) =>
      Logger.info('init', 'step $step $text');

  logInit(1, 'WidgetsFlutterBinding.ensureInitialized');
  WidgetsFlutterBinding.ensureInitialized();
  // 数据根目录全工程唯一来源：便携标记只在启动最早处判定一次。
  final dataRoot = await AppPaths.initialize();
  final portable = AppPaths.isPortable;

  _setAppUserModelId();
  await NotificationService.setup();

  // 全局快捷键 Ctrl+Alt+W：注册失败只记 WARN，不挡住启动。
  void Function()? hotkeyShow;
  try {
    await HotKeyManager.instance.register(
      HotKey(
        identifier: 'wenji-show-window',
        key: LogicalKeyboardKey.keyW,
        modifiers: <HotKeyModifier>[
          HotKeyModifier.control,
          HotKeyModifier.alt,
        ],
      ),
      keyDownHandler: (_) => hotkeyShow?.call(),
    );
  } catch (error) {
    Logger.warn('hotkey', '注册 Ctrl+Alt+W 失败 $error');
  }

  // 三路未捕获异常共用 CrashReporter：Zone / FlutterError / PlatformDispatcher。
  final navigatorKey = GlobalKey<NavigatorState>();
  CrashReporter.instance.configure(navigatorKey: navigatorKey);
  FlutterError.onError = (details) {
    unawaited(
      CrashReporter.instance.handle(
        details.exception,
        details.stack ?? StackTrace.empty,
      ),
    );
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    unawaited(CrashReporter.instance.handle(error, stack));
    return true;
  };

  // 数据根目录来自全局单例；后面的单实例判定与日志都写进这里。
  logInit(2, 'AppPaths.dataRoot');
  final store = RecordStore(dataRoot);
  // 首启目录还不存在：先统一建好，再做任何文件打开或读取。
  logInit(3, 'ensureDirectoriesSync root/records/logs/avatars');
  store.ensureDirectoriesSync();
  logInit(4, 'Logger.init');
  Logger.init(root: dataRoot, verbose: kDebugMode);
  CrashReporter.instance.configure(
    supportDir: dataRoot,
    navigatorKey: navigatorKey,
  );
  Logger.info(
    'main',
    '启动 dataRoot=${dataRoot.path} portable=$portable',
  );

  // 启动早期读一次配置：第二实例据此决定是否静默唤醒，主实例据此决定是否静默启动。
  logInit(5, 'loadConfig early');
  final earlyConfig = await store.loadConfig();
  CrashReporter.instance.updateLanguage(
    earlyConfig.lang,
    Strings.fromId(earlyConfig.lang),
  );

  // 首次安装：安装器在可写数据目录留下空标记，强制回到引导页。
  // 先查新路径；未命中再查 exe 旁旧路径并尝试迁移，迁移失败只记 WARN。
  final pendingFile = File(
    '${dataRoot.path}${Platform.pathSeparator}onboarding.pending',
  );
  final legacyPending = File(
    '${File(Platform.resolvedExecutable).parent.path}'
    '${Platform.pathSeparator}onboarding.pending',
  );
  if (!await pendingFile.exists() && await legacyPending.exists()) {
    try {
      final content = await legacyPending.readAsString();
      await pendingFile.writeAsString(content, flush: true);
    } catch (error) {
      Logger.warn('main', '引导标记迁移失败 ${legacyPending.path} $error');
    }
    try {
      await legacyPending.delete();
    } catch (error) {
      Logger.warn('main', '删除旧引导标记失败 ${legacyPending.path} $error');
    }
  }
  if (await pendingFile.exists()) {
    // 先删标记，成功才回写配置；删不掉就跳过本次重置，避免反复重置永久重弹。
    var deleted = false;
    try {
      await pendingFile.delete();
      deleted = true;
    } catch (error) {
      Logger.warn('main', '首启引导标记删除失败，跳过本次重置 $error');
    }
    if (deleted) {
      try {
        await store.saveConfig(
          earlyConfig.copyWith(hasCompletedOnboarding: false),
        );
        Logger.info('main', '首启引导标记已消费并删除 ${pendingFile.path}');
      } catch (error, stackTrace) {
        // 标记已经删掉，失败也不恢复；下次启动不会再命中。
        Logger.error(
          'main',
          '首启引导配置回写失败，不恢复标记文件 ${pendingFile.path}',
          error,
          stackTrace,
        );
      }
    }
  }
  // 启动自检：数据目录/子目录、config.json、app.lock；失败走统一报告 UI。
  final healthFailures = CrashReporter.instance.startupHealthCheck(dataRoot);
  if (healthFailures.isNotEmpty) {
    await CrashReporter.instance.handle(
      StateError(healthFailures.join('; ')),
      StackTrace.current,
      titleOverride: CrashReporter.instance.healthTitle,
    );
  }

  // 静默依赖自启、隐藏托盘依赖静默；脏配置在这里夹回合法组合。
  final silentAtStart = earlyConfig.silentStart && earlyConfig.autostartEnabled;
  final hideTrayAtStart = earlyConfig.hideTrayIcon && silentAtStart;

  // The lock must be taken before any window or tray is created so a second
  // launch exits quietly instead of flashing a window.
  // 回调在 window/tray 构造后才赋值：socket 唤醒路径不依赖托盘是否存在。
  void Function()? showFromLauncher;
  logInit(6, 'SingleInstance.acquire');
  final acquiredLock = await SingleInstance.acquire(
    onShow: () => showFromLauncher?.call(),
  );
  logInit(7, 'acquire done held=${acquiredLock != null}');
  if (acquiredLock == null) {
    Logger.info('main', '已有实例在运行，发送 show 后退出');
    final notified = await SingleInstance.notifyFirstInstance(dataRoot);
    if (!notified) {
      Logger.warn('main', '未能通知已有实例显示窗口，仍按单实例规则退出');
    }
    exit(0);
  }
  final singleInstance = acquiredLock;

  // 便携模式不写注册表：迁移与失效清理一并跳过。
  if (!portable) {
    // 旧版自启值名先迁到新值名，再做失效清理；迁不动只记 WARN，不挡住启动。
    Autostart.migrateLegacy();
    // 自启项指向的 exe 已经不在了就清掉，避免每次开机弹错误框。
    Autostart.clearStale();
  } else {
    Logger.info('main', '便携模式：跳过注册表自启读写');
  }
  final recorder = Recorder(store: store);
  debugPrint('[MAIN] Recorder 已构造');
  final windowService = WindowService();
  final trayService = TrayService();
  // 语言切换时让托盘菜单/提示即时换文案，无需重启。
  recorder.onLanguageChanged = (lang) =>
      trayService.updateStrings(Strings.fromId(lang));
  // 横/竖版切换时同步窗口尺寸与最小尺寸。
  recorder.onLayoutChanged = (layout) =>
      unawaited(windowService.applyLayout(layout));
  // 纯内存触发信号：托盘左键 -> HomePage 横幅，不写 config、不落盘。
  final bannerTrigger = ValueNotifier<int>(0);
  // 桌宠模式：主窗口切成小尺寸置顶窗，只显示内置 AI 娘。
  final petMode = ValueNotifier<bool>(false);
  var exiting = false;

  Future<void> togglePet() async {
    // 桌宠（试行）默认关闭；总开关没打开时不切窗口，避免误触把主界面藏掉。
    if (!recorder.config.petTrialEnabled) {
      Logger.info('pet', '桌宠试行未开启，忽略切换请求');
      return;
    }
    final next = !petMode.value;
    final strings = Strings.fromId(recorder.config.lang);
    if (next) {
      await windowService.enterPetMode(title: strings.petTitle);
    } else {
      await windowService.exitPetMode(
        layout: recorder.config.layout,
        backgroundColor:
            AppPalette.forSkin(recorder.config.skin).background,
        title: strings.windowTitle,
      );
    }
    petMode.value = next;
    if (!await windowService.isVisible()) await windowService.show();
    Logger.info('pet', '桌宠模式 ${next ? '开启' : '关闭'}');
  }

  /// 设置页「打开桌宠」按钮：只负责打开，已经是桌宠时不做任何事。
  Future<void> openPet() async {
    if (!recorder.config.petTrialEnabled || petMode.value) return;
    await togglePet();
  }

  /// 设置页的桌宠总开关：关闭时顺手把已切到桌宠的窗口收回主界面。
  /// 直接恢复窗口而不走 [togglePet]，因为那时总开关已经关了会被拦住。
  Future<void> setPetTrialEnabled(bool enabled) async {
    recorder.setPetTrialEnabled(enabled);
    trayService.setPetTrialEnabled(enabled);
    if (enabled || !petMode.value) return;
    final strings = Strings.fromId(recorder.config.lang);
    await windowService.exitPetMode(
      layout: recorder.config.layout,
      backgroundColor: AppPalette.forSkin(recorder.config.skin).background,
      title: strings.windowTitle,
    );
    petMode.value = false;
    if (!await windowService.isVisible()) await windowService.show();
  }

  // 第二实例发来 show：先显示并前置窗口（不依赖托盘），再尽力恢复托盘。
  showFromLauncher = () {
    Logger.info('main', '收到 show 命令，显示主窗口');
    unawaited(windowService.showFromLauncher());
    if (trayService.isReady && recorder.config.hideTrayIcon) {
      recorder.setHideTrayIcon(false);
      trayService.setVisible(true);
      trayService.setSilent(recorder.config.silentStart);
    }
  };
  hotkeyShow = () => showFromLauncher?.call();

  Future<void> exitApp() async {
    if (exiting) return;
    exiting = true;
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

  Future<void> setPaused(bool value) async {
    if (recorder.isPaused == value) return;
    recorder.setPaused(value);
    trayService.setPaused(value);
  }

  Future<void> pauseRecording() => setPaused(true);
  Future<void> resumeRecording() => setPaused(false);
  Future<void> togglePause() => setPaused(!recorder.isPaused);

  /// 设置区与引导页共用的自启切换入口。便携模式只改配置，不碰注册表。
  Future<void> setAutostart(bool enabled) async {
    recorder.setAutostart(enabled);
    if (!portable) {
      if (enabled) {
        Autostart.enable();
      } else {
        Autostart.disable();
      }
    }
    trayService.setSilent(recorder.config.silentStart);
    trayService.setVisible(!recorder.config.hideTrayIcon);
  }

  Future<void> setSilentStart(bool enabled) async {
    recorder.setSilentStart(enabled);
    trayService.setSilent(recorder.config.silentStart);
  }

  Future<void> setHideTrayIcon(bool hidden) async {
    recorder.setHideTrayIcon(hidden);
    trayService.setVisible(!recorder.config.hideTrayIcon);
  }

  Future<void> openDataDir() async {
    if (!await dataRoot.exists()) await dataRoot.create(recursive: true);
    await Process.start('explorer.exe', <String>[dataRoot.path]);
  }

  Future<void> showTodaySummary() async {
    if (!await windowService.isVisible()) {
      await windowService.show();
    }
    // 只递增序号；横幅数据由 HomePage 从 recorder 实时读取。
    bannerTrigger.value++;
  }

  // 先加载配置，托盘菜单与原生窗口标题才能用上用户选择的语言。
  logInit(8, 'Recorder.initialize');
  await recorder.initialize();
  final shellStrings = Strings.fromId(recorder.config.lang);

  logInit(9, 'TrayService.initialize');
  final trayReady = await trayService.initialize(
    onShowWindow: windowService.show,
    onTodaySummary: showTodaySummary,
    onPause: pauseRecording,
    onResume: resumeRecording,
    onOpenDataDir: openDataDir,
    onExit: exitApp,
    onTogglePet: togglePet,
    isPaused: () => recorder.isPaused,
    strings: shellStrings,
    silent: silentAtStart,
    visible: !hideTrayAtStart,
    petTrialEnabled: recorder.config.petTrialEnabled,
  );

  logInit(10, 'trayReady=$trayReady');
  await CrashReporter.instance.recordTrayHealth(trayReady);
  // Close-to-tray is only safe when there is a tray icon to restore the
  // window from. Otherwise closing the window exits the app normally.
  logInit(11, 'WindowService.initialize');
  await windowService.initialize(
    preventClose: trayReady,
    onExitRequested: () => unawaited(exitApp()),
    // 关窗到托盘前先落盘，避免隐藏期间累积的数据只在定时器到点才写。
    onCloseToTray: () => unawaited(recorder.flushNow()),
    // 托盘失败时静默启动也不能把窗口藏起来，否则程序既无托盘也无窗口。
    showOnStart: !silentAtStart || !trayReady,
    title: shellStrings.windowTitle,
    layout: recorder.config.layout,
    backgroundColor: AppPalette.forSkin(recorder.config.skin).background,
  );
  // 窗口已创建：显式给任务栏设大/小图标。首帧之后再补一次，
  // 避免窗口管理器在 runApp 阶段重建/覆盖窗口图标。
  final iconApplied = Win32Ffi.applyWindowIcon();
  Logger.warn('main', '任务栏图标设置 applied=$iconApplied');
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final again = Win32Ffi.applyWindowIcon();
    Logger.warn('main', '任务栏图标首帧复核 applied=$again');
  });

  recorder.incrementLaunchCount();
  recorder.setInstallAt(formatDateKey(DateTime.now()));
  logInit(12, 'Recorder.initialize done');
  // 配置说开自启、注册表却没有时补写一次；便携模式与默认配置都不写注册表。
  if (!portable &&
      recorder.config.autostartEnabled &&
      !Autostart.isEnabled()) {
    Autostart.enable();
  }
  recorder.start();

  logInit(13, 'runApp');
  runZonedGuarded(
    () {
      runApp(
        AiTimekeeperApp(
          recorder: recorder,
          trayAvailable: trayReady,
          portable: portable,
          bannerTrigger: bannerTrigger,
          petMode: petMode,
          onTogglePet: () => unawaited(togglePet()),
          onOpenPet: () => unawaited(openPet()),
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
          onSetPetTrial: (v) => unawaited(setPetTrialEnabled(v)),
          onExitApp: exitApp,
          navigatorKey: navigatorKey,
        ),
      );
    },
    (error, stack) {
      unawaited(CrashReporter.instance.handle(error, stack));
    },
  );

  // 首启托盘可能因 Explorer 尚未就绪而注册失败，启动后延时再补几次。
  // 成功时同步打开「关窗到托盘」，失败也不影响主界面。
  if (!trayReady) {
    unawaited(_retryTrayInBackground(trayService, windowService));
  }
}

/// 托盘后台补注册：2s / 6s / 12s 三次，成功后打开关窗到托盘。
Future<void> _retryTrayInBackground(
  TrayService tray,
  WindowService windows,
) async {
  try {
    for (final delay in <Duration>[
      const Duration(seconds: 2),
      const Duration(seconds: 6),
      const Duration(seconds: 12),
    ]) {
      await Future<void>.delayed(delay);
      if (tray.isReady) return;
      final ok = await tray.retryVisibility();
      if (ok) {
        await windows.enableCloseToTray();
        Logger.warn('tray', '托盘后台恢复成功，已开启关窗到托盘');
        return;
      }
    }
    Logger.warn('tray', '托盘后台重试三次仍未成功，保持无托盘运行');
  } catch (error, stack) {
    // 这段在 runZonedGuarded 之外运行，异常必须自己兜住，
    // 绝不能让「补托盘」这种非关键任务把主程序带崩。
    Logger.error('tray', '托盘后台重试异常', error, stack);
  }
}

/// 每套皮肤生成一份 ThemeData：亮度、语义色、渐变背景都由皮肤决定。
/// 背景装饰画在 SkinBackdrop 里，Scaffold 本身保持透明。
ThemeData _buildTheme(AppSkin skin) {
  final palette = AppPalette.forSkin(skin);
  final brightness = skin.isDark ? Brightness.dark : Brightness.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: palette.accent,
      brightness: brightness,
    ),
  );
  return base.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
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
    required this.navigatorKey,
    required this.recorder,
    required this.trayAvailable,
    required this.portable,
    required this.bannerTrigger,
    required this.petMode,
    required this.onTogglePet,
    required this.onOpenPet,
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
    required this.onExitApp,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Recorder recorder;
  final bool trayAvailable;
  final bool portable;
  final ValueNotifier<int> bannerTrigger;
  final ValueNotifier<bool> petMode;
  final VoidCallback onTogglePet;
  final VoidCallback onOpenPet;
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
  final VoidCallback onExitApp;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: recorder,
      builder: (context, _) => AppLangScope(
        lang: recorder.config.lang,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          title: Strings.fromId(recorder.config.lang).windowTitle,
          debugShowCheckedModeBanner: false,
          theme: _buildTheme(recorder.config.skin),
          darkTheme: _buildTheme(recorder.config.skin),
          themeMode: recorder.config.skin.isDark
              ? ThemeMode.dark
              : ThemeMode.light,
          home: ValueListenableBuilder<bool>(
            valueListenable: petMode,
            builder: (context, isPet, _) => isPet
                ? CompanionPetPage(
                    recorder: recorder,
                    strings: Strings.fromId(recorder.config.lang),
                    style: recorder.config.companionArtStyle,
                    onExitPet: onTogglePet,
                  )
                : HomePage(
            recorder: recorder,
            trayAvailable: trayAvailable,
            portable: portable,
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
            onSetPetTrial: onSetPetTrial,
            onOpenPet: onOpenPet,
            onExitApp: onExitApp,
          ),
          ),
        ),
      ),
    );
  }
}
