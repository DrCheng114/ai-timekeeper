/// AI 应用识别：桌面端看进程名，网页端在浏览器窗口里按标题匹配。
///
/// 名单只有一份，放在 models.dart 的 [kBuiltInAiApps]；这里只做匹配。
/// 判定顺序：排除列表 -> 用户窗口绑定 -> 网页标题规则 -> 内置/自定义名单。
/// 网页识别只对浏览器窗口生效（进程名或窗口类名判定），且可用
/// [AppConfig.webAiDetectionEnabled] 关闭。标题只用于内存匹配，绝不落盘或进日志。
library;

import '../models.dart';

/// 一次命中的结果：稳定的 appKey 和展示用名称。
class DetectedApp {
  const DetectedApp({required this.appKey, required this.displayName});

  /// 小写 exe 基名去掉 .exe，也是统计里的行标识。
  final String appKey;

  final String displayName;
}

/// 把进程名判定成 AI 应用，并带上 AppConfig 的自定义名单。
///
/// 配置由外部提供，换配置时整份替换，保持本类无状态、可在任意 tick 调用。
class AiDetector {
  /// 不传就按“没有自定义名单”处理。
  AiDetector({AppConfig? config}) : _config = config ?? const AppConfig();

  AppConfig _config;

  AppConfig get config => _config;

  void updateConfig(AppConfig config) {
    _config = config;
  }

  /// 当前窗口能不能按网页标题识别：开关打开，且进程名或窗口类名像浏览器。
  bool _isBrowserWindow(String appKey, String? windowClass) =>
      _config.webAiDetectionEnabled &&
      (isWebBrowser(appKey) || isBrowserWindowClass(windowClass));

  /// 判定 [processName]；不是白名单内的 AI 应用、也没命中网页规则时返回 null。
  ///
  /// [windowClass] 只是窗口类型标识（如 Chrome_WidgetWin_1），用来覆盖没有
  /// 列进名单的浏览器；[windowTitle] 由调用方在确认是浏览器/有绑定后才读。
  /// 函数本身不读原生、不写日志。
  DetectedApp? detect(
    String? processName, {
    String? windowTitle,
    String? windowClass,
  }) {
    if (processName == null || processName.isEmpty) return null;

    final appKey = appKeyForProcess(processName);
    if (appKey == null) return null;

    final binding = matchWindowBinding(
      _config.windowBindings,
      processKey: appKey,
      windowTitle: windowTitle,
    );
    if (binding != null) {
      // 排除优先级最高：绑定的 appKey 被排除也一律不计时。
      if (_config.isExcluded(binding.appKey)) return null;
      return DetectedApp(appKey: binding.appKey, displayName: binding.name);
    }

    // 网页端 AI 优先于进程名单：即使有人把浏览器 exe 手动加进了允许名单，
    // 只要标题命中规则，也应该归一到具体的 AI 产品而不是记成「浏览器」。
    // 判定用「进程名或窗口类名」，任何 Chromium/Gecko 分支都能覆盖。
    if (_isBrowserWindow(appKey, windowClass)) {
      final webKey = webAiKeyFromTitle(windowTitle);
      if (webKey != null && !_config.isExcluded(webKey)) {
        return DetectedApp(
          appKey: webKey,
          displayName: displayNameFor(webKey, windowTitle: windowTitle),
        );
      }
    }

    if (_config.isTracked(appKey)) {
      return DetectedApp(appKey: appKey, displayName: displayNameFor(appKey));
    }

    return null;
  }

  /// 采样时是否需要读窗口标题：有标题类绑定，或开启了网页识别且当前是浏览器。
  ///
  /// 用于把标题读取范围压到最小——非浏览器、无标题绑定时一次都不读。
  /// v2.4 起浏览器判定同时看窗口类名，不再依赖进程名白名单。
  bool needsWindowTitle(String? processName, {String? windowClass}) {
    if (processName == null || processName.isEmpty) return false;
    if (_config.windowBindings.any(
      (b) => b.isValid && b.type == WindowBindingType.title,
    )) {
      return true;
    }
    if (!_config.webAiDetectionEnabled) return false;
    final appKey = appKeyForProcess(processName);
    if (appKey == null) return false;
    return isWebBrowser(appKey) || isBrowserWindowClass(windowClass);
  }
}
