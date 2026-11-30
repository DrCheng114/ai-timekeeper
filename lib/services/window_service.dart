// 0.7.1 的 window_manager 把原生接口迁到了 nativeapi，
// 老写法仍可通过 legacy.dart 使用，但被标记为 deprecated。
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:ui' show Color, Size;

import 'package:flutter/foundation.dart' show VoidCallback;

import 'package:window_manager/legacy.dart';

import '../models.dart';
import 'win32_ffi.dart';

/// 主窗口：固定初始尺寸、居中、点关闭时隐藏到托盘。
class WindowService with WindowListener {
  bool _preventClose = false;
  bool _initialized = false;

  /// 托盘不可用时，关窗就等于退出：先让调用方收尾再放手。
  VoidCallback? _onExitRequested;

  /// 关窗隐藏到托盘前先落盘一次。
  VoidCallback? _onCloseToTray;

  bool get isCloseToTrayEnabled => _preventClose;

  /// [preventClose] 只有在托盘创建成功后才为 true。
  ///
  /// 托盘失败时不能拦住关闭，否则窗口一关程序就“失踪”了。
  Future<void> initialize({
    required bool preventClose,
    VoidCallback? onExitRequested,
    VoidCallback? onCloseToTray,
    bool showOnStart = true,
    String title = kAppName,
  }) async {
    _onExitRequested = onExitRequested;
    _onCloseToTray = onCloseToTray;
    if (_initialized) return;
    await windowManager.ensureInitialized();

    final options = WindowOptions(
      size: Size(kWindowWidth, kWindowHeight),
      minimumSize: Size(kWindowMinWidth, kWindowMinHeight),
      center: true,
      title: title,
      backgroundColor: Color(0xFFF4F6FB),
    );

    await windowManager.waitUntilReadyToShow(options, () async {
      if (showOnStart) {
        await windowManager.show();
        await windowManager.focus();
      } else {
        // 静默启动：窗口已创建但不显示，只有托盘可见。
        await windowManager.hide();
      }
    });

    _initialized = true;

    if (preventClose) {
      _preventClose = true;
      windowManager.addListener(this);
      await windowManager.setPreventClose(true);
    }
  }

  @override
  void onWindowClose() {
    if (_preventClose) {
      _onCloseToTray?.call();
      unawaited(hide());
      return;
    }
    _onExitRequested?.call();
  }

  /// 托盘左键用：窗口是否已显示，隐藏时先唤醒再插横幅。
  Future<bool> isVisible() => windowManager.isVisible();

  Future<void> show() async {
    try {
      if (await windowManager.isMinimized()) {
        await windowManager.restore();
      }
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {
      // 窗口可能正在关闭。
    }
  }

  /// 第二实例发来 show 时走这条路径：只认窗口，不读托盘状态。
  ///
  /// 先还原隐藏/最小化，再用 Win32 显示、短暂置顶取消置顶、前置聚焦，
  /// 确保能从其它程序切回来。
  Future<void> showFromLauncher() async {
    try {
      if (await windowManager.isMinimized()) {
        await windowManager.restore();
      }
      await windowManager.show();
    } catch (_) {
      // 窗口可能正在关闭，仍尝试原生唤起。
    }
    Win32Ffi.bringWindowToFront(Win32Ffi.appWindowHandle());
    try {
      await windowManager.focus();
    } catch (_) {
      // 忽略。
    }
  }

  Future<void> hide() async {
    try {
      await windowManager.hide();
    } catch (_) {
      // 忽略。
    }
  }

  /// 退出前先摘掉监听并解除关闭拦截，避免 destroy 又被拦一次。
  Future<void> prepareExit() async {
    if (!_preventClose) return;
    _preventClose = false;
    windowManager.removeListener(this);
    try {
      await windowManager.setPreventClose(false);
    } catch (_) {
      // 忽略。
    }
  }

  Future<void> destroy() async {
    await windowManager.destroy();
  }
}
