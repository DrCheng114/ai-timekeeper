// 新 FFI 与配置样例的无人值守冒烟检查。
// 运行：D:/flutter/flutter/bin/cache/dart-sdk/bin/dart.exe run tools/smoke_check.dart
import 'dart:convert';
import 'dart:io';

import 'package:ai_timekeeper/models.dart';
import 'package:ai_timekeeper/services/win32_ffi.dart';

void main() {
  final sample = AppConfig(
    allowlist: const <String>{'myapp'},
    excludelist: const <String>{'kimi'},
    typingThresholdMs: 2000,
    awayThresholdMs: 120000,
    themeMode: AppThemeMode.system,
    windowBindings: const <WindowBinding>[
      WindowBinding(
        type: WindowBindingType.exe,
        pattern: 'myapp',
        appKey: 'myapp',
        name: '自定义应用',
      ),
    ],
    autostartEnabled: true,
    hasCompletedOnboarding: true,
    silentStart: false,
    hideTrayIcon: false,
  );
  stdout.writeln('CONFIG_SAMPLE=${jsonEncode(sample.toJson())}');

  stdout.writeln('UNINSTALL_LOCATION=${Win32Ffi.uninstallLocation(kUninstallAppId)}');

  final windows = Win32Ffi.listVisibleWindows(excludePid: pid);
  stdout.writeln('VISIBLE_WINDOWS=${windows.length}');
  for (final w in windows.take(3)) {
    stdout.writeln(
      '  exe=${w.exeBase} pid=${w.pid} title=${maskWindowTitle(w.title)}',
    );
  }

  final event = Win32Ffi.createShowEvent(kShowWindowEventName);
  final opened = Win32Ffi.openShowEvent(kShowWindowEventName);
  stdout.writeln('EVENT created=${event != 0} opened=${opened != 0}');
  stdout.writeln('EVENT set=${Win32Ffi.setShowEvent(event)}');
  stdout.writeln('EVENT signaled=${Win32Ffi.isShowEventSignaled(event)}');
  stdout.writeln('EVENT reset=${Win32Ffi.resetShowEvent(event)}');
  stdout.writeln('EVENT signaledAfterReset=${Win32Ffi.isShowEventSignaled(event)}');
  Win32Ffi.closeEvent(opened);
  Win32Ffi.closeEvent(event);
  exit(0);
}
