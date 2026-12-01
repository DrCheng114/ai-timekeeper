// 0.7.1 的 window_manager 把原生接口迁到了 nativeapi，
// 老写法仍可通过 legacy.dart 使用，但被标记为 deprecated。
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:ui' show Color, Size;

import 'package:flutter/painting.dart' show Alignment;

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
    AppLayout layout = AppLayout.landscape,
    Color backgroundColor = const Color(0xFFF4F0FF),
  }) async {
    _onExitRequested = onExitRequested;
    _onCloseToTray = onCloseToTray;
    if (_initialized) return;
    await windowManager.ensureInitialized();

    final (width, height) = layout.size;
    final (minWidth, minHeight) = layout.minSize;
    final options = WindowOptions(
      size: Size(width, height),
      minimumSize: Size(minWidth, minHeight),
      center: true,
      title: title,
      // 原生窗口底色：避免深色皮肤在 Flutter 首帧之前闪一下白屏。
      backgroundColor: backgroundColor,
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

  /// 托盘后台重试成功后补开「关窗到托盘」；首启托盘未就绪时不能提前开。
  Future<void> enableCloseToTray() async {
    if (_preventClose || !_initialized) return;
    _preventClose = true;
    windowManager.addListener(this);
    await windowManager.setPreventClose(true);
  }

  /// 桌宠模式：单个透明置顶窗，里面同时放若干只可独立拖动的桌宠。
  /// v2.8 起放宽尺寸以容纳多只（最多 [kPetMaxCount] 只，单只约 150 宽）。
  /// 保留原生标题栏的可逆性由 setTitleBarStyle(TitleBarStyle.normal) 负责。
  static const Size _petSize = Size(680, 420);
  static const Size _petMinSize = Size(420, 320);

  /// 进入桌宠：小窗 + 置顶 + 透明底 + 右下角。
  /// 全过程 try/catch，任何一步失败都留在主界面，不影响计时。
  Future<void> enterPetMode({required String title}) async {
    try {
      await windowManager.setMinimumSize(_petMinSize);
      await windowManager.setSize(_petSize);
      await windowManager.setAsFrameless();
      await windowManager.setBackgroundColor(const Color(0x00000000));
      await windowManager.setAlwaysOnTop(true);
      await windowManager.setAlignment(Alignment.bottomRight);
      await windowManager.setTitle(title);
    } catch (error) {
      Logger.warn('pet', '进入桌宠模式失败 $error');
    }
  }

  /// 退出桌宠：恢复边框、底色、尺寸并居中。
  Future<void> exitPetMode({
    required AppLayout layout,
    required Color backgroundColor,
    required String title,
  }) async {
    try {
      await windowManager.setTitleBarStyle(TitleBarStyle.normal);
      await windowManager.setAlwaysOnTop(false);
      await windowManager.setBackgroundColor(backgroundColor);
      final (minWidth, minHeight) = layout.minSize;
      final (width, height) = layout.size;
      await windowManager.setMinimumSize(Size(minWidth, minHeight));
      await windowManager.setSize(Size(width, height));
      await windowManager.setTitle(title);
      await windowManager.center();
    } catch (error) {
      Logger.warn('pet', '退出桌宠模式失败 $error');
    }
  }

  /// 切换横/竖版时同步窗口尺寸与最小尺寸，并重新居中。
  /// 用户手动拉过的窗口会回到该布局的默认尺寸，这是预期行为。
  Future<void> applyLayout(AppLayout layout) async {
    try {
      final (minWidth, minHeight) = layout.minSize;
      final (width, height) = layout.size;
      await windowManager.setMinimumSize(Size(minWidth, minHeight));
      await windowManager.setSize(Size(width, height));
      await windowManager.center();
    } catch (_) {
      // 窗口正在关闭或尚未就绪时忽略，配置本身已经生效。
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
