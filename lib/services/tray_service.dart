import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:tray_manager/tray_manager.dart';

import '../models.dart';

typedef TrayCallback = Future<void> Function();

/// Creates and owns the notification-area icon.
///
/// The [TrayIcon] is kept in a long-lived field: letting it be garbage
/// collected would release its native handle and make the icon disappear.
class TrayService {
  TrayIcon? _trayIcon;
  MenuItem? _pauseItem;
  MenuItem? _autostartItem;
  bool _ready = false;

  /// 最终加载成功的资源名与磁盘路径，供自测报告读取。
  String _loadedAsset = '';
  String _loadedPath = '';
  int _loadedBytes = 0;
  bool Function()? _autostartEnabled;
  bool _silent = false;
  bool _visible = true;

  bool get isReady => _ready;
  String get loadedAsset => _loadedAsset;
  String get loadedPath => _loadedPath;
  int get loadedBytes => _loadedBytes;

  /// Returns false instead of throwing when the tray cannot be created. The
  /// caller then leaves close-to-tray disabled and shows the failure in the
  /// status area.
  Future<bool> initialize({
    required TrayCallback onShowWindow,
    required TrayCallback onTogglePause,
    required TrayCallback onToggleAutostart,
    required TrayCallback onOpenDataDir,
    required TrayCallback onLeftClick,
    required TrayCallback onExit,
    required bool Function() autostartEnabled,
    bool silent = false,
    bool visible = true,
  }) async {
    if (_ready) return true;

    try {
      final trayIcon = TrayIcon.create();
      if (trayIcon == null) {
        throw StateError('无法创建托盘图标');
      }
      _trayIcon = trayIcon;
      _autostartEnabled = autostartEnabled;
      _silent = silent;
      _visible = visible;

      // Flutter 图片解码不支持 ICO，只加载 PNG；按系统缩放挑一张。
      final views = PlatformDispatcher.instance.views;
      final scale = views.isEmpty ? 1.0 : views.first.devicePixelRatio;
      final asset = scale >= 1.5 ? kTrayIconAsset32 : kTrayIconAsset16;
      final icon = ImageAsset.fromAsset(asset);
      if (icon == null) {
        throw StateError('无法加载托盘图标资源 $asset');
      }
      _loadedAsset = asset;
      _loadedPath = _assetPath(_loadedAsset);
      try {
        _loadedBytes = _loadedPath.isEmpty
            ? 0
            : File(_loadedPath).lengthSync();
      } catch (_) {
        _loadedBytes = 0;
      }
      trayIcon.icon = icon;
      trayIcon.setTooltip(_tooltip);
      Logger.info(
        'tray',
        '托盘图标加载 scale=$scale asset=$_loadedAsset path=$_loadedPath bytes=$_loadedBytes',
      );
      debugPrint(
        '[TRAY] scale=$scale icon asset=$_loadedAsset path=$_loadedPath bytes=$_loadedBytes',
      );

      final menu = Menu.create();
      if (menu == null) {
        throw StateError('无法创建托盘菜单');
      }

      final showItem = MenuItem.createWithLabelAndType(
        '显示主窗口',
        MenuItemType.normal,
      );
      final pauseItem = MenuItem.createWithLabelAndType(
        '暂停记录',
        MenuItemType.normal,
      );
      final exitItem = MenuItem.createWithLabelAndType(
        '退出',
        MenuItemType.normal,
      );
      if (showItem == null || pauseItem == null || exitItem == null) {
        throw StateError('无法创建托盘菜单项');
      }

      // 勾选态每次打开菜单时实读注册表，不缓存。
      final autostartItem = MenuItem.createWithLabelAndType(
        '开机自启',
        MenuItemType.checkbox,
      );
      final dataItem = MenuItem.createWithLabelAndType(
        '打开数据目录',
        MenuItemType.normal,
      );
      if (autostartItem == null || dataItem == null) {
        throw StateError('无法创建托盘菜单项');
      }
      autostartItem.state = _autostartChecked()
          ? MenuItemState.checked
          : MenuItemState.unchecked;

      showItem.addListener((event) {
        if (event is MenuItemClickedEvent) {
          unawaited(onShowWindow());
        }
      });
      pauseItem.addListener((event) {
        if (event is MenuItemClickedEvent) {
          unawaited(onTogglePause());
        }
      });
      exitItem.addListener((event) {
        if (event is MenuItemClickedEvent) {
          unawaited(onExit());
        }
      });
      autostartItem.addListener((event) {
        if (event is MenuItemClickedEvent) {
          unawaited(onToggleAutostart());
        }
      });
      dataItem.addListener((event) {
        if (event is MenuItemClickedEvent) {
          unawaited(onOpenDataDir());
        }
      });

      menu.addItem(showItem);
      menu.addItem(pauseItem);
      menu.addItem(autostartItem);
      menu.addItem(dataItem);
      menu.addSeparator();
      menu.addItem(exitItem);

      trayIcon.setContextMenu(menu);
      trayIcon.setContextMenuTrigger(ContextMenuTrigger.rightClicked);
      if (_visible && !trayIcon.setVisible(true)) {
        throw StateError('托盘图标无法显示');
      }

      // Double-clicking the icon is a convenient second way back to the
      // window; the explicit menu item remains the primary path.
      trayIcon.addListener((event) {
        if (event is TrayIconClickedEvent) {
          unawaited(onLeftClick());
        }
        if (event is TrayIconDoubleClickedEvent) {
          unawaited(onShowWindow());
        }
        // 每次菜单弹出前按配置实读一次勾选态，和设置区开关同一来源。
        if (event is MenuOpenedEvent) {
          autostartItem.state = _autostartChecked()
              ? MenuItemState.checked
              : MenuItemState.unchecked;
        }
      });

      _pauseItem = pauseItem;
      _autostartItem = autostartItem;
      _ready = true;
      return true;
    } catch (error, stackTrace) {
      // 托盘失败不致命：关窗即退出，界面顶部会给出提示。
      debugPrint('托盘初始化失败: $error\n$stackTrace');
      // 原始异常落盘，便于首启定位；降级为无托盘，不弹框、不退出。
      Logger.error('tray', '托盘初始化失败（原始异常）', error, stackTrace);
      Logger.warn('tray', '托盘初始化失败，降级为无托盘运行');
      _cleanup();
      return false;
    }
  }

  /// Updates the menu label to match the in-memory pause state.
  void setPaused(bool paused) {
    _pauseItem?.label = paused ? '继续记录' : '暂停记录';
  }


  /// 改完自启状态后立刻同步勾选态（菜单打开时还会再实读一次）。
  void refreshAutostart() {
    _autostartItem?.state = _autostartChecked()
        ? MenuItemState.checked
        : MenuItemState.unchecked;
  }

  bool _autostartChecked() => _autostartEnabled?.call() ?? false;

  String get _tooltip => _silent ? '$kAppName（静默运行中）' : kAppName;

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

  /// 资源在磁盘上的真实路径；取不到返回空串。
  static String _assetPath(String asset) {
    if (asset.isEmpty) return '';
    final exe = Platform.resolvedExecutable;
    final separator = Platform.pathSeparator;
    final dir = exe.substring(0, exe.lastIndexOf(separator));
    return '$dir${separator}data${separator}flutter_assets'
        '$separator${asset.replaceAll('/', separator)}';
  }

  Future<void> dispose() async {
    _cleanup();
  }

  void _cleanup() {
    _ready = false;
    _pauseItem = null;
    _autostartItem = null;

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
