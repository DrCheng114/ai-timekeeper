import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:tray_manager/tray_manager.dart';

import '../i18n.dart';
import '../models.dart';

typedef TrayCallback = Future<void> Function();

/// Creates and owns the notification-area icon.
///
/// The [TrayIcon] is kept in a long-lived field: letting it be garbage
/// collected would release its native handle and make the icon disappear.
class TrayService {
  TrayIcon? _trayIcon;
  bool _ready = false;

  // 菜单回调留作字段，切换语言时要用新文案重建右键菜单。
  // 左键单击/双击的回调只在 initialize 注册一次，不随菜单重建，无需存字段。
  TrayCallback? _onTodaySummary;
  TrayCallback? _onPause;
  TrayCallback? _onResume;
  TrayCallback? _onOpenDataDir;
  TrayCallback? _onExit;
  TrayCallback? _onTogglePet;

  /// 最终加载成功的资源名与磁盘路径，供自测报告读取。
  String _loadedAsset = '';
  String _loadedPath = '';
  int _loadedBytes = 0;
  bool _silent = false;
  bool _visible = true;
  bool _paused = false;
  // 桌宠（试行）默认关闭：托盘菜单里也不出现「切换桌宠」，避免误触。
  bool _petTrialEnabled = false;
  Strings _strings = Strings.fromId('zhCN');

  bool get isReady => _ready;
  String get loadedAsset => _loadedAsset;
  String get loadedPath => _loadedPath;
  int get loadedBytes => _loadedBytes;

  /// Returns false instead of throwing when the tray cannot be created. The
  /// caller then leaves close-to-tray disabled and shows the failure in the
  /// status area.
  Future<bool> initialize({
    required TrayCallback onShowWindow,
    required TrayCallback onTodaySummary,
    required TrayCallback onPause,
    required TrayCallback onResume,
    required TrayCallback onOpenDataDir,
    required TrayCallback onExit,
    required TrayCallback onTogglePet,
    required bool Function() isPaused,
    Strings? strings,
    bool silent = false,
    bool visible = true,
    bool petTrialEnabled = false,
  }) async {
    if (_ready) return true;
    if (strings != null) _strings = strings;
    _petTrialEnabled = petTrialEnabled;

    try {
      final trayIcon = TrayIcon.create();
      if (trayIcon == null) {
        throw StateError('无法创建托盘图标');
      }
      _trayIcon = trayIcon;
      _onTodaySummary = onTodaySummary;
      _onPause = onPause;
      _onResume = onResume;
      _onOpenDataDir = onOpenDataDir;
      _onTogglePet = onTogglePet;
      _onExit = onExit;
      _paused = isPaused();
      _silent = silent;
      _visible = visible;

      // 按系统缩放挑一张：150% 以上用 32，以下用 16；两张都落到临时目录。
      final views = PlatformDispatcher.instance.views;
      final scale = views.isEmpty ? 1.0 : views.first.devicePixelRatio;
      if (!await _setIcon(trayIcon, scale)) {
        throw StateError('托盘图标三级全部失败，降级为无托盘运行');
      }
      trayIcon.setTooltip(_tooltip);
      Logger.info(
        'tray',
        '托盘图标加载 scale=$scale asset=$_loadedAsset path=$_loadedPath bytes=$_loadedBytes',
      );
      debugPrint(
        '[TRAY] scale=$scale icon asset=$_loadedAsset path=$_loadedPath bytes=$_loadedBytes',
      );

      _buildMenu();
      trayIcon.setContextMenuTrigger(ContextMenuTrigger.rightClicked);

      // 左键仍走今日速览，双击直接显示主窗口。先注册再判可见性，
      // 这样后台重试成功时回调也已经就位。
      trayIcon.addListener((event) {
        if (event is TrayIconClickedEvent) {
          unawaited(onTodaySummary());
        }
        if (event is TrayIconDoubleClickedEvent) {
          unawaited(onShowWindow());
        }
      });

      // Explorer 在开机/刚登录时可能还没建好通知区域，NIM_ADD 会短暂失败。
      // 多试几次并重新设图标强制原生层重走 Register()，而不是一次失败就放弃。
      if (_visible) {
        final shown = await _ensureVisible(trayIcon);
        if (!shown) {
          Logger.warn(
            'tray',
            '托盘图标首次未显示，保留句柄由后台重试（不弹框、不退出）',
          );
          // 关键：这里不能置 _ready，否则关窗会隐藏到「没有图标」的托盘。
          return false;
        }
      }

      _ready = true;
      return true;
    } catch (error, stackTrace) {
      // 托盘失败不致命：关窗即退出，界面顶部会给出提示。
      debugPrint('托盘初始化失败: $error\n$stackTrace');
      // 原始异常落盘，便于首启定位；降级为无托盘，不弹框、不退出。
      Logger.error('tray', '托盘初始化失败（原始异常）', error, stackTrace);
      Logger.warn('tray', '托盘初始化失败，降级为无托盘运行');
      // 保留 TrayIcon 对象：稍后由 [retryVisibility] 重试，dispose 过早会让
      // 原生句柄失效，之后就再也注册不上了。
      return false;
    }
  }

  /// 带退避地显示托盘图标。每次失败后重新设一次图标，逼原生层重新
  /// `Register()`（NIM_ADD），覆盖「Explorer 尚未就绪」这类启动竞态。
  Future<bool> _ensureVisible(TrayIcon trayIcon) async {
    const delays = <Duration>[
      Duration.zero,
      Duration(milliseconds: 300),
      Duration(milliseconds: 900),
    ];
    for (final delay in delays) {
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      if (trayIcon.setVisible(true)) return true;
      await _reapplyIcon(trayIcon);
    }
    return false;
  }

  Future<void> _reapplyIcon(TrayIcon trayIcon) async {
    final path = _loadedPath;
    if (path.isEmpty) return;
    try {
      final image = Image.fromFile(path);
      if (image != null) trayIcon.icon = image;
    } catch (_) {
      // 重试阶段不抛异常，交给下一轮退避。
    }
  }

  /// 启动后由 main 定时调用：若托盘首启没注册成功，再试几次把它补上。
  /// 成功返回 true，调用方需要同步打开「关窗到托盘」。
  Future<bool> retryVisibility() async {
    if (_ready) return true;
    if (!_visible) return false;
    final trayIcon = _trayIcon;
    if (trayIcon == null) return false;
    final ok = await _ensureVisible(trayIcon);
    if (!ok) return false;
    _visible = true;
    _ready = true;
    _buildMenu();
    trayIcon.setContextMenuTrigger(ContextMenuTrigger.rightClicked);
    Logger.info('tray', '托盘后台重试成功，已恢复显示');
    return true;
  }

  /// 按当前 [_strings] 重建右键菜单。初始化与语言切换都走这里。
  void _buildMenu() {
    final trayIcon = _trayIcon;
    if (trayIcon == null) return;
    final menu = Menu.create();
    if (menu == null) {
      Logger.warn('tray', '重建菜单失败：Menu.create 返回 null');
      return;
    }

    MenuItem? item(String label, TrayCallback? callback) {
      final created = MenuItem.createWithLabelAndType(label, MenuItemType.normal);
      if (created == null || callback == null) return null;
      created.addListener((event) {
        if (event is MenuItemClickedEvent) unawaited(callback());
      });
      return created;
    }

    final summaryItem = item(_strings.trayShowSummary, _onTodaySummary);
    final pauseItem = item(_strings.trayPause, _onPause);
    final resumeItem = item(_strings.trayResume, _onResume);
    final dataItem = item(_strings.trayOpenData, _onOpenDataDir);
    // 试行开关关闭时不创建桌宠项；开启后才有入口。
    final petItem = _petTrialEnabled
        ? item(_strings.trayPetMode, _onTogglePet)
        : null;
    final exitItem = item(_strings.trayExit, _onExit);
    if (summaryItem == null ||
        pauseItem == null ||
        resumeItem == null ||
        dataItem == null ||
        exitItem == null ||
        (_petTrialEnabled && petItem == null)) {
      Logger.warn('tray', '重建菜单失败：菜单项创建不全');
      return;
    }

    menu.addItem(summaryItem);
    menu.addItem(pauseItem);
    menu.addItem(resumeItem);
    menu.addItem(dataItem);
    if (petItem != null) menu.addItem(petItem);
    menu.addSeparator();
    menu.addItem(exitItem);
    trayIcon.setContextMenu(menu);
    // 菜单文案变了，tooltip 里的暂停/静默词也要一起更新。
    trayIcon.setTooltip(_tooltip);
  }

  /// 界面语言切换后调用：用新文案重建菜单与提示，托盘无需重启。
  void updateStrings(Strings strings) {
    _strings = strings;
    if (!_ready) return;
    _buildMenu();
  }

  /// 桌宠（试行）开关变化：重建右键菜单，决定是否显示「切换桌宠」。
  void setPetTrialEnabled(bool enabled) {
    if (_petTrialEnabled == enabled) return;
    _petTrialEnabled = enabled;
    if (!_ready) return;
    _buildMenu();
  }

  /// 暂停状态同步到托盘提示文字，主窗口顶部另有独立显示。
  void setPaused(bool paused) {
    if (_paused == paused) return;
    _paused = paused;
    _trayIcon?.setTooltip(_tooltip);
  }

  String get _tooltip {
    final parts = <String>[
      if (_paused) _strings.statusPaused,
      if (_silent) _strings.traySilent,
    ];
    return parts.isEmpty
        ? _strings.windowTitle
        : '${_strings.windowTitle}（${parts.join('，')}）';
  }

  /// 静默态切换时同步托盘提示。
  void setSilent(bool silent) {
    if (_silent == silent) return;
    _silent = silent;
    _trayIcon?.setTooltip(_tooltip);
  }

  /// 隐藏托盘后由命名事件唤醒时恢复显示。
  void setVisible(bool visible) {
    if (!_ready || _visible == visible) return;
    _visible = visible;
    _trayIcon?.setVisible(visible);
  }

  /// 首选：rootBundle 取字节写到系统临时目录，把绝对路径交给图标加载；
  /// 次选：exe 自身绝对路径；两级都失败返回 false，由调用方记 ERROR 并降级。
  Future<bool> _setIcon(TrayIcon trayIcon, double scale) async {
    final chosen = scale >= 1.5 ? 'tray_wenji_32.png' : 'tray_wenji_16.png';
    const pairs = <(String asset, String name)>[
      (kTrayIconAsset32, 'tray_wenji_32.png'),
      (kTrayIconAsset16, 'tray_wenji_16.png'),
    ];
    for (final pair in pairs) {
      try {
        final data = await rootBundle.load(pair.$1);
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        final file = File(
          '${Directory.systemTemp.path}${Platform.pathSeparator}${pair.$2}',
        );
        await file.writeAsBytes(bytes, flush: true);
        _logIcon('rootBundle ${pair.$1} 落盘', file.path, bytes.length, 'ok');
      } catch (error, stackTrace) {
        _logIconError('rootBundle ${pair.$1}', error, stackTrace);
      }
    }

    final tempFile = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}$chosen',
    );
    if (await _tryLoadIcon(trayIcon, tempFile.path)) return true;
    if (await _tryLoadIcon(trayIcon, Platform.resolvedExecutable)) return true;
    Logger.error('tray', '托盘图标三级全部失败，降级为无托盘运行');
    return false;
  }

  /// 把绝对路径交给原生图标加载（tray_manager setIcon 的同一条底层路径）。
  Future<bool> _tryLoadIcon(TrayIcon trayIcon, String path) async {
    final exists = File(path).existsSync();
    var bytes = -1;
    if (exists) {
      try {
        bytes = File(path).lengthSync();
      } catch (_) {
        bytes = -1;
      }
    }
    _logIcon('setIcon 前', path, bytes, 'exists=$exists');
    try {
      final image = Image.fromFile(path);
      _logIcon('setIcon 后', path, bytes, '返回值=${image != null}');
      if (image == null) {
        Logger.warn('tray', 'setIcon 返回空图像 path=$path');
        return false;
      }
      trayIcon.icon = image;
      _loadedAsset = path.endsWith('.png') ? path : 'exe';
      _loadedPath = path;
      _loadedBytes = bytes;
      return true;
    } catch (error, stackTrace) {
      _logIconError('setIcon path=$path', error, stackTrace);
      return false;
    }
  }

  void _logIcon(String stage, String path, int bytes, String result) {
    final line =
        '托盘图标 $stage path=$path exists=${File(path).existsSync()} '
        'bytes=$bytes $result';
    Logger.info('tray', line);
    debugPrint('[TRAY] $line');
  }

  void _logIconError(String stage, Object error, StackTrace stackTrace) {
    Logger.error('tray', '$stage 异常原文: $error', error, stackTrace);
    debugPrint('[TRAY] $stage 异常原文: $error\n$stackTrace');
  }

  Future<void> dispose() async {
    _cleanup();
  }

  void _cleanup() {
    _ready = false;

    final trayIcon = _trayIcon;
    _trayIcon = null;
    if (trayIcon == null) return;

    try {
      trayIcon.setVisible(false);
    } catch (_) {
      // Ignore.
    }
    try {
      trayIcon.dispose();
    } catch (_) {
      // Ignore.
    }
  }
}
