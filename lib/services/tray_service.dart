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

  /// 最终加载成功的资源名与磁盘路径，供自测报告读取。
  String _loadedAsset = '';
  String _loadedPath = '';
  int _loadedBytes = 0;
  bool _silent = false;
  bool _visible = true;
  bool _paused = false;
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
    required bool Function() isPaused,
    Strings? strings,
    bool silent = false,
    bool visible = true,
  }) async {
    if (_ready) return true;
    if (strings != null) _strings = strings;

    try {
      final trayIcon = TrayIcon.create();
      if (trayIcon == null) {
        throw StateError('无法创建托盘图标');
      }
      _trayIcon = trayIcon;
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

      final menu = Menu.create();
      if (menu == null) {
        throw StateError('无法创建托盘菜单');
      }

      final summaryItem = MenuItem.createWithLabelAndType(
        _strings.trayShowSummary,
        MenuItemType.normal,
      );
      final pauseItem = MenuItem.createWithLabelAndType(
        _strings.trayPause,
        MenuItemType.normal,
      );
      final resumeItem = MenuItem.createWithLabelAndType(
        _strings.trayResume,
        MenuItemType.normal,
      );
      final dataItem = MenuItem.createWithLabelAndType(
        _strings.trayOpenData,
        MenuItemType.normal,
      );
      final exitItem = MenuItem.createWithLabelAndType(
        _strings.trayExit,
        MenuItemType.normal,
      );
      if (summaryItem == null ||
          pauseItem == null ||
          resumeItem == null ||
          dataItem == null ||
          exitItem == null) {
        throw StateError('无法创建托盘菜单项');
      }

      summaryItem.addListener((event) {
        if (event is MenuItemClickedEvent) unawaited(onTodaySummary());
      });
      pauseItem.addListener((event) {
        if (event is MenuItemClickedEvent) unawaited(onPause());
      });
      resumeItem.addListener((event) {
        if (event is MenuItemClickedEvent) unawaited(onResume());
      });
      dataItem.addListener((event) {
        if (event is MenuItemClickedEvent) unawaited(onOpenDataDir());
      });
      exitItem.addListener((event) {
        if (event is MenuItemClickedEvent) unawaited(onExit());
      });

      menu.addItem(summaryItem);
      menu.addItem(pauseItem);
      menu.addItem(resumeItem);
      menu.addItem(dataItem);
      menu.addSeparator();
      menu.addItem(exitItem);

      trayIcon.setContextMenu(menu);
      trayIcon.setContextMenuTrigger(ContextMenuTrigger.rightClicked);
      if (_visible && !trayIcon.setVisible(true)) {
        throw StateError('托盘图标无法显示');
      }

      // 左键仍走今日速览，双击直接显示主窗口。
      trayIcon.addListener((event) {
        if (event is TrayIconClickedEvent) {
          unawaited(onTodaySummary());
        }
        if (event is TrayIconDoubleClickedEvent) {
          unawaited(onShowWindow());
        }
      });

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
