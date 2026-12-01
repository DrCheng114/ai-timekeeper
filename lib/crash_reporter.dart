import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'i18n.dart';
import 'models.dart';

/// 一次故障的摘要；指纹用于去重与抑制。
class CrashReport {
  const CrashReport({
    required this.fingerprint,
    required this.title,
    required this.detail,
    required this.stack,
    required this.at,
  });

  final String fingerprint;
  final String title;
  final String detail;
  final String stack;
  final DateTime at;

  /// 消息正文；报告 UI 显式取该字段，不再插值整个对象。
  String get message => detail;
}

/// 未捕获异常汇总、报告落盘、抑制记录与报告 UI。
///
/// 三路捕获（Zone / FlutterError / PlatformDispatcher）共用 [handle]，
/// [handle] 内部的 [_dialogShowing] 门闩保证同时只弹一个对话框。
class CrashReporter {
  CrashReporter._();

  static final CrashReporter instance = CrashReporter._();

  Directory? _root;
  GlobalKey<NavigatorState>? _navigatorKey;
  Strings? _strings;
  String? _lang;
  bool _dialogShowing = false;
  bool? _trayReady;

  void configure({
    Directory? supportDir,
    required GlobalKey<NavigatorState> navigatorKey,
    Strings? strings,
    String? lang,
  }) {
    _root = supportDir ?? _root;
    _navigatorKey = navigatorKey;
    _strings = strings ?? _strings;
    _lang = lang;
  }

  void updateLanguage(String lang, Strings strings) {
    _lang = lang;
    _strings = strings;
  }

  // --- 文案：优先 Strings，配置未加载时用内置中英双语静态文案 -------------
  static const Map<String, Map<String, String>> _fallbackText =
      <String, Map<String, String>>{
    'crashTitle': <String, String>{
      'zhCN': '出现问题了', 'zhTW': '發生問題了', 'en': 'Something went wrong',
    },
    'crashExport': <String, String>{
      'zhCN': '导出错误报告', 'zhTW': '匯出錯誤報告', 'en': 'Export report',
    },
    'crashExported': <String, String>{
      'zhCN': '已导出，点击可再次定位',
      'zhTW': '已匯出，點擊可再次定位',
      'en': 'Exported, tap to locate again',
    },
    'crashRestart': <String, String>{
      'zhCN': '重启问记', 'zhTW': '重新啟動問記', 'en': 'Restart wenji',
    },
    'crashLater': <String, String>{
      'zhCN': '下次再说', 'zhTW': '下次再說', 'en': 'Maybe later',
    },
    'crashVersionLabel': <String, String>{
      'zhCN': '版本', 'zhTW': '版本', 'en': 'Version',
    },
    'crashTimeLabel': <String, String>{
      'zhCN': '发生时间', 'zhTW': '發生時間', 'en': 'Time',
    },
    'crashReportPathLabel': <String, String>{
      'zhCN': '报告路径', 'zhTW': '報告路徑', 'en': 'Report path',
    },
    'crashHealthTitle': <String, String>{
      'zhCN': '启动自检未通过',
      'zhTW': '啟動自我檢查未通過',
      'en': 'Startup self-check failed',
    },
    'crashClearSuppression': <String, String>{
      'zhCN': '清除错误抑制记录',
      'zhTW': '清除錯誤抑制記錄',
      'en': 'Clear error suppression',
    },
    'crashSuppressionCleared': <String, String>{
      'zhCN': '已清除', 'zhTW': '已清除', 'en': 'Cleared',
    },
    'crashSimulatedError': <String, String>{
      'zhCN': '模拟错误（手动验证报告界面）',
      'zhTW': '模擬錯誤（手動驗證報告介面）',
      'en': 'Simulated error (manual report UI check)',
    },
    'crashSummaryLabel': <String, String>{
      'zhCN': '摘要', 'zhTW': '摘要', 'en': 'Summary',
    },
    'crashTypeLabel': <String, String>{
      'zhCN': '异常类型', 'zhTW': '異常類型', 'en': 'Exception type',
    },
    'selfCheck': <String, String>{
      'zhCN': '运行自检', 'zhTW': '執行自我檢查', 'en': 'Run self-check',
    },
    'selfCheckResult': <String, String>{
      'zhCN': '自检结果', 'zhTW': '自我檢查結果', 'en': 'Self-check result',
    },
    'exportDiagnostic': <String, String>{
      'zhCN': '导出诊断报告', 'zhTW': '匯出診斷報告', 'en': 'Export diagnostic report',
    },
    'close': <String, String>{
      'zhCN': '关闭', 'zhTW': '關閉', 'en': 'Close',
    },
    'checkDirs': <String, String>{
      'zhCN': '目录可写', 'zhTW': '目錄可寫', 'en': 'Directories writable',
    },
    'checkConfig': <String, String>{
      'zhCN': 'config 可解析', 'zhTW': 'config 可解析', 'en': 'config parseable',
    },
    'checkLock': <String, String>{
      'zhCN': 'app.lock 可写', 'zhTW': 'app.lock 可寫', 'en': 'app.lock writable',
    },
    'checkTray': <String, String>{
      'zhCN': '托盘可用', 'zhTW': '托盤可用', 'en': 'Tray available',
    },
  };

  String _fallback(String key) {
    final values = _fallbackText[key] ?? const <String, String>{};
    return values[_lang] ?? values['zhCN'] ?? key;
  }

  String get titleText => _strings?.crashTitle ?? _fallback('crashTitle');
  String get exportText => _strings?.crashExport ?? _fallback('crashExport');
  String get exportedText => _strings?.crashExported ?? _fallback('crashExported');
  String get restartText => _strings?.crashRestart ?? _fallback('crashRestart');
  String get laterText => _strings?.crashLater ?? _fallback('crashLater');
  String get versionLabel =>
      _strings?.crashVersionLabel ?? _fallback('crashVersionLabel');
  String get timeLabel => _strings?.crashTimeLabel ?? _fallback('crashTimeLabel');
  String get reportPathLabel =>
      _strings?.crashReportPathLabel ?? _fallback('crashReportPathLabel');
  String get healthTitle =>
      _strings?.crashHealthTitle ?? _fallback('crashHealthTitle');
  String get clearSuppressionText =>
      _strings?.crashClearSuppression ?? _fallback('crashClearSuppression');
  String get suppressionClearedText =>
      _strings?.crashSuppressionCleared ?? _fallback('crashSuppressionCleared');
  String get simulatedErrorText =>
      _strings?.crashSimulatedError ?? _fallback('crashSimulatedError');

  /// 配置未加载时的内置双语文案：中文在前，英文在次行。
  String bilingual(String key) {
    final values = _fallbackText[key] ?? const <String, String>{};
    final zh = values['zhCN'] ?? key;
    final en = values['en'] ?? zh;
    return '$zh\n$en';
  }

  /// 有 lang 时用 Strings，否则退回双语静态文案。
  String localized(String key, {Strings? strings}) {
    final s = strings ?? _strings;
    if (s != null) {
      switch (key) {
        case 'crashTitle':
          return s.crashTitle;
        case 'crashExport':
          return s.crashExport;
        case 'crashExported':
          return s.crashExported;
        case 'crashRestart':
          return s.crashRestart;
        case 'crashLater':
          return s.crashLater;
        case 'crashVersionLabel':
          return s.crashVersionLabel;
        case 'crashTimeLabel':
          return s.crashTimeLabel;
        case 'crashReportPathLabel':
          return s.crashReportPathLabel;
        case 'crashHealthTitle':
          return s.crashHealthTitle;
        case 'crashClearSuppression':
          return s.crashClearSuppression;
        case 'crashSuppressionCleared':
          return s.crashSuppressionCleared;
        case 'crashSimulatedError':
          return s.crashSimulatedError;
        case 'crashSummaryLabel':
          return s.crashSummaryLabel;
        case 'crashTypeLabel':
          return s.crashTypeLabel;
        case 'selfCheck':
          return s.selfCheck;
        case 'selfCheckResult':
          return s.selfCheckResult;
        case 'exportDiagnostic':
          return s.exportDiagnostic;
        case 'close':
          return s.close;
        case 'checkDirs':
          return s.checkDirs;
        case 'checkConfig':
          return s.checkConfig;
        case 'checkLock':
          return s.checkLock;
        case 'checkTray':
          return s.checkTray;
      }
    }
    return bilingual(key);
  }

  static String formatAt(DateTime at) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${at.year}-${two(at.month)}-${two(at.day)} '
        '${two(at.hour)}:${two(at.minute)}:${two(at.second)}';
  }

  // --- 指纹：FNV-1a 32 位 -------------------------------------------------
  static String fingerprintFor(Object error, StackTrace stack) {
    final message = error.toString();
    final frame = stack.toString().split('\n').firstWhere(
          (line) => line.contains('.dart'),
          orElse: () => '',
        );
    final input = '${error.runtimeType}'
        '|${message.substring(0, math.min(80, message.length))}'
        '|$frame';
    var hash = 0x811c9dc5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  // --- 报告与状态文件 -----------------------------------------------------
  Directory get _reportDir => Directory(
        '${AppPaths.dataRoot.path}${Platform.pathSeparator}crash_reports',
      );

  File get _stateFile =>
      File('${_reportDir.path}${Platform.pathSeparator}crash_state.json');

  String _stamp(DateTime at) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${at.year}${two(at.month)}${two(at.day)}-'
        '${two(at.hour)}${two(at.minute)}${two(at.second)}';
  }

  String _logTail() {
    final path = Logger.logFilePath;
    if (path.isEmpty) return '';
    try {
      final lines = File(path).readAsLinesSync();
      return lines.skip(lines.length > 200 ? lines.length - 200 : 0).join('\n');
    } catch (_) {
      return '';
    }
  }

  String _configText() {
    final root = _root;
    if (root == null) return '(config 未加载)';
    final file = File('${root.path}${Platform.pathSeparator}$kConfigFileName');
    if (!file.existsSync()) return '(config.json 不存在)';
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is Map<String, dynamic>) {
        final bindings = decoded['windowBindings'];
        if (bindings is List) {
          for (final entry in bindings) {
            if (entry is Map) {
              // 标题类绑定的 pattern 是用户输入的标题片段，报告里打码。
              // name 在 fromJson 中可能回退成 pattern，同样要打码，避免泄漏。
              if (entry['type'] == 'title') {
                entry['pattern'] = '***';
                entry['name'] = '***';
              }
              entry.remove('title');
            }
          }
        }
        return const JsonEncoder.withIndent('  ').convert(decoded);
      }
      return file.readAsStringSync();
    } catch (error) {
      return 'config.json 读取失败: $error';
    }
  }

  /// 写报告正文，返回文件路径。
  String writeReport(CrashReport report) {
    final dir = _reportDir;
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final file = File(
      '${dir.path}${Platform.pathSeparator}crash-${_stamp(report.at)}.txt',
    );
    final body = StringBuffer()
      ..writeln('时间: ${report.at.toIso8601String()}')
      ..writeln('版本: $kAppVersion')
      ..writeln('Platform: ${Platform.version}')
      ..writeln('异常类型: ${report.title}')
      ..writeln('消息: ${report.detail}')
      ..writeln('完整堆栈:')
      ..writeln(report.stack)
      ..writeln('日志尾部 200 行:')
      ..writeln(_logTail())
      ..writeln('config.json (windowBindings 标题片段已打码):')
      ..writeln(_configText());
    file.writeAsStringSync(body.toString(), flush: true);
    return file.path;
  }

  Future<bool> isSuppressed(String fingerprint) async {
    try {
      final decoded = jsonDecode(await _stateFile.readAsString());
      final suppressed = decoded is Map ? decoded['suppressed'] : null;
      return suppressed is Map && suppressed.containsKey(fingerprint);
    } catch (_) {
      return false;
    }
  }

  Future<void> suppress(String fingerprint) async {
    final state = <String, dynamic>{'suppressed': <String, dynamic>{}};
    try {
      final decoded = jsonDecode(await _stateFile.readAsString());
      if (decoded is Map && decoded['suppressed'] is Map) {
        state['suppressed'] = decoded['suppressed'];
      }
    } catch (_) {
      // 状态文件损坏时重建。
    }
    final map = state['suppressed'] as Map;
    final previous = map[fingerprint];
    var count = 0;
    if (previous is Map && previous['count'] is int) {
      count = previous['count'] as int;
    }
    map[fingerprint] = <String, dynamic>{
      'count': count + 1,
      'lastAt': DateTime.now().toIso8601String(),
    };
    await _stateFile.parent.create(recursive: true);
    await _stateFile.writeAsString(jsonEncode(state), flush: true);
  }

  Future<void> clearSuppressed() async {
    await _stateFile.parent.create(recursive: true);
    await _stateFile.writeAsString(
      jsonEncode(<String, dynamic>{'suppressed': <String, dynamic>{}}),
      flush: true,
    );
  }

  // --- 启动自检 -----------------------------------------------------------
  /// 检查数据根目录与三个子目录、config.json、app.lock；返回失败项。
  List<String> startupHealthCheck(Directory root) {
    final failures = <String>[];
    for (final name in <String>['', kRecordsDirName, 'logs', 'avatars']) {
      final path = name.isEmpty ? root.path : '${root.path}${Platform.pathSeparator}$name';
      try {
        final dir = Directory(path);
        if (!dir.existsSync()) dir.createSync(recursive: true);
        final probe = File('${dir.path}${Platform.pathSeparator}.write_test');
        probe.writeAsStringSync('ok', flush: true);
        probe.deleteSync();
      } catch (error) {
        failures.add('目录不可写: $path ($error)');
      }
    }
    try {
      final configFile =
          File('${root.path}${Platform.pathSeparator}$kConfigFileName');
      if (!configFile.existsSync()) {
        failures.add('config.json 不存在');
      } else {
        jsonDecode(configFile.readAsStringSync());
      }
    } catch (error) {
      failures.add('config.json 不可解析: $error');
    }
    try {
      final lock = File('${root.path}${Platform.pathSeparator}$kLockFileName');
      lock.writeAsStringSync('', mode: FileMode.append, flush: true);
    } catch (error) {
      failures.add('app.lock 不可写: $error');
    }
    for (final item in failures) {
      Logger.warn('health', item);
    }
    return failures;
  }

  /// 托盘初始化结果作为第四项自检记录。
  ///
  /// 托盘不可用属于**降级**，不是崩溃：只记一条警告，绝不调用 [handle]。
  /// 之前这里会抛 StateError 走崩溃上报，导致每次首启都弹「出现问题了」，
  /// 而托盘服务本身的设计就是「不致命、降级为无托盘、不弹框」。
  Future<void> recordTrayHealth(bool ready) async {
    _trayReady = ready;
    if (ready) return;
    Logger.warn(
      'health',
      '托盘初始化失败，已降级为无托盘运行（非致命，不弹报告）',
    );
  }

  // --- 统一入口 -----------------------------------------------------------
  Future<void> handle(
    Object error,
    StackTrace stack, {
    String? titleOverride,
  }) async {
    final fingerprint = fingerprintFor(error, stack);
    final report = CrashReport(
      fingerprint: fingerprint,
      title: titleOverride ?? error.runtimeType.toString(),
      detail: error.toString(),
      stack: stack.toString(),
      at: DateTime.now(),
    );
    Logger.error(
      'crash',
      '捕获异常 fp=$fingerprint title=${report.title} detail=${report.detail}',
      error,
      stack,
    );
    if (await isSuppressed(fingerprint)) {
      Logger.warn('crash', '抑制重复上报 fp=$fingerprint');
      return;
    }
    final path = writeReport(report);
    final context = _navigatorKey?.currentContext;
    if (context == null || !context.mounted) {
      Logger.warn('crash', 'Navigator 尚未就绪，延迟一帧重试 path=$path');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final retry = _navigatorKey?.currentContext;
        if (retry == null || !retry.mounted) {
          Logger.warn('crash', '下一帧仍无 Navigator，仅落盘报告 path=$path');
          return;
        }
        unawaited(_showReportDialog(retry, report, path));
      });
      return;
    }
    await _showReportDialog(context, report, path);
  }

  Future<void> _showReportDialog(
    BuildContext context,
    CrashReport report,
    String path,
  ) async {
    if (_dialogShowing) {
      Logger.warn('crash', '报告对话框已显示，跳过重复弹窗');
      return;
    }
    _dialogShowing = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _CrashDialog(
          reporter: this,
          report: report,
          path: path,
          lang: _lang,
        ),
      );
    } finally {
      _dialogShowing = false;
    }
  }

  /// 设置区「运行自检」：复用启动健康检查展示四项结果，不写抑制状态。
  Future<void> showSelfCheckDialog(BuildContext context) async {
    final strings = Strings.of(context);
    String t(String key) => localized(key, strings: strings);
    final root = _root;
    final failures = root == null
        ? <String>['支持目录未初始化']
        : startupHealthCheck(root);
    bool has(String prefix) => failures.any((item) => item.startsWith(prefix));
    String reasons(String prefix) =>
        failures.where((item) => item.startsWith(prefix)).join('; ');
    final items = <(String label, bool ok, String reason)>[
      (t('checkDirs'), !has('目录不可写'), reasons('目录不可写')),
      (
        t('checkConfig'),
        !failures.any((item) => item.contains('config.json')),
        reasons('config.json')
      ),
      (t('checkLock'), !has('app.lock'), reasons('app.lock')),
      (
        t('checkTray'),
        _trayReady ?? false,
        _trayReady == true ? '' : '托盘初始化失败'
      ),
    ];
    final report = CrashReport(
      fingerprint: fingerprintFor(StateError('self-check'), StackTrace.empty),
      title: t('selfCheckResult'),
      detail: failures.join('; '),
      stack: '',
      at: DateTime.now(),
    );
    final path = writeReport(report);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SelfCheckDialog(
        reporter: this,
        items: items,
        report: report,
        path: path,
        strings: strings,
      ),
    );
  }
}

class _CrashDialog extends StatefulWidget {
  const _CrashDialog({
    required this.reporter,
    required this.report,
    required this.path,
    required this.lang,
  });

  final CrashReporter reporter;
  final CrashReport report;
  final String path;
  final String? lang;

  @override
  State<_CrashDialog> createState() => _CrashDialogState();
}

class _CrashDialogState extends State<_CrashDialog> {
  bool _exported = false;

  @override
  Widget build(BuildContext context) {
    final reporter = widget.reporter;
    final report = widget.report;
    final strings = widget.lang == null ? null : Strings.of(context);
    String t(String key) => reporter.localized(key, strings: strings);
    final summary = '${report.title}: ${report.message}';
    final brief = summary.length > 120 ? summary.substring(0, 120) : summary;
    const gray = TextStyle(fontSize: 11, color: Color(0xFF7A8499));
    return AlertDialog(
      title: Text(t('crashTitle')),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(t('crashSummaryLabel'), style: const TextStyle(fontSize: 11, color: Color(0xFF7A8499))),
            Text(brief, style: const TextStyle(fontSize: 13)),
            Text('${t('crashTypeLabel')}: ${report.title}',
                style: const TextStyle(fontSize: 11)),
            const SizedBox(height: 8),
            Text('${t('crashVersionLabel')} $kAppVersion', style: gray),
            Text('${t('crashTimeLabel')} ${CrashReporter.formatAt(report.at)}', style: gray),
            Text('${t('crashReportPathLabel')} ${widget.path}', style: gray),
          ],
        ),
      ),
      actions: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: TextButton(
                onPressed: () async {
                  final path = reporter.writeReport(report);
                  try {
                    await Process.start(
                      'explorer.exe',
                      <String>['/select,$path'],
                    );
                  } catch (error) {
                    Logger.warn('crash', '定位报告文件失败 $error');
                  }
                  if (mounted) setState(() => _exported = true);
                },
                child: Text(_exported ? t('crashExported') : t('crashExport')),
              ),
            ),
            Expanded(
              child: TextButton(
                onPressed: () {
                  unawaited(
                    Process.start(
                      Platform.resolvedExecutable,
                      <String>[],
                      mode: ProcessStartMode.detached,
                    ),
                  );
                  exit(0);
                },
                child: Text(t('crashRestart')),
              ),
            ),
            Expanded(
              child: TextButton(
                onPressed: () {
                  unawaited(reporter.suppress(report.fingerprint));
                  Navigator.of(context).pop();
                },
                child: Text(t('crashLater')),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 自检结果对话框：逐项 ✓/✗，不写抑制状态、不重启程序。
class _SelfCheckDialog extends StatelessWidget {
  const _SelfCheckDialog({
    required this.reporter,
    required this.items,
    required this.report,
    required this.path,
    required this.strings,
  });

  final CrashReporter reporter;
  final List<(String label, bool ok, String reason)> items;
  final CrashReport report;
  final String path;
  final Strings strings;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(strings.selfCheckResult),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '${item.$2 ? '✓' : '✗'} ${item.$1}'
                  '${item.$3.isEmpty ? '' : ' — ${item.$3}'}',
                  style: TextStyle(
                    fontSize: 12,
                    color: item.$2
                        ? const Color(0xFF7A8499)
                        : const Color(0xFFB42318),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () async {
            final exported = reporter.writeReport(report);
            try {
              await Process.start(
                'explorer.exe',
                <String>['/select,$exported'],
              );
            } catch (error) {
              Logger.warn('crash', '定位诊断报告失败 $error');
            }
          },
          child: Text(strings.exportDiagnostic),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.close),
        ),
      ],
    );
  }
}
