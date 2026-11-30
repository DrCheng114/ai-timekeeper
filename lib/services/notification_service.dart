import 'package:local_notifier/local_notifier.dart';

import '../models.dart';

/// 系统通知：初始化失败或 show 异常时返回 false，由调用方走降级路径。
class NotificationService {
  static bool ready = false;

  static Future<void> setup() async {
    try {
      await localNotifier.setup(appName: kAppName);
      ready = true;
      Logger.info('notify', '系统通知初始化完成');
    } catch (error) {
      ready = false;
      Logger.warn('notify', '系统通知初始化失败 $error');
    }
  }

  static Future<bool> show(String title, String body) async {
    if (!ready) return false;
    try {
      await LocalNotification(title: title, body: body).show();
      return true;
    } catch (error) {
      Logger.warn('notify', '系统通知发送失败 $error');
      return false;
    }
  }
}
