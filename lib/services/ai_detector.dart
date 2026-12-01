/// AI 应用识别：桌面端看进程名，网页端在浏览器进程里按窗口标题匹配。
///
/// 名单只有一份，放在 models.dart 的 [kBuiltInAiApps]；这里只做匹配。
/// 判定顺序：排除列表 -> 用户窗口绑定 -> 内置/自定义进程名单 -> 网页标题规则。
/// 网页识别只对浏览器进程生效，且可用 [AppConfig.webAiDetectionEnabled] 关闭。
/// 标题只用于内存匹配，绝不落盘或进日志。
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
/// 配置由外部提供（批次 2 还不读 config.json），换配置时整份替换，保持
/// 本类无状态、可随时在任意 tick 调用。
class AiDetector {
  /// 不传就按“没有自定义名单”处理。
  AiDetector({AppConfig? config}) : _config = config ?? const AppConfig();

  AppConfig _config;

  AppConfig get config => _config;

  void updateConfig(AppConfig config) {
    _config = config;
  }

  /// 判定 [processName]；不是白名单内的 AI 应用时返回 null。
  ///
  /// 判定顺序：排除列表 -> 用户窗口绑定 -> 内置/自定义允许名单。窗口标题只在
  /// 有标题类绑定时由调用方传入，函数本身不读原生、不写日志。
  DetectedApp? detect(String? processName, {String? windowTitle}) {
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

    if (_config.isTracked(appKey)) {
      return DetectedApp(appKey: appKey, displayName: displayNameFor(appKey));
    }

    // 网页端 AI：只有浏览器进程才允许按标题识别，且受开关控制。
    // 标题由调用方在采样时读入，这里仍是纯函数、不碰原生。
    if (_config.webAiDetectionEnabled && isWebBrowser(appKey)) {
      final webKey = webAiKeyFromTitle(windowTitle);
      if (webKey != null && !_config.isExcluded(webKey)) {
        return DetectedApp(
          appKey: webKey,
          displayName: displayNameFor(webKey, windowTitle: windowTitle),
        );
      }
    }

    return null;
  }

  /// 采样时是否需要读窗口标题：有标题类绑定，或开启了网页识别且当前是浏览器。
  ///
  /// 用于把标题读取范围压到最小——非浏览器、无标题绑定时一次都不读。
  bool needsWindowTitle(String? processName) {
    if (processName == null || processName.isEmpty) return false;
    if (_config.windowBindings.any(
      (b) => b.isValid && b.type == WindowBindingType.title,
    )) {
      return true;
    }
    if (!_config.webAiDetectionEnabled) return false;
    final appKey = appKeyForProcess(processName);
    return appKey != null && isWebBrowser(appKey);
  }
}
