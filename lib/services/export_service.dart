import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../i18n.dart';
import '../models.dart';
import 'record_store.dart';

/// 数据导出：CSV 文件与周报 Markdown。
class ExportService {
  static Directory exportDir(Directory root) {
    final dir = Directory(
      '${root.path}${Platform.pathSeparator}exports',
    );
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  static String _stamp(DateTime at) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${at.year}${two(at.month)}${two(at.day)}-'
        '${two(at.hour)}${two(at.minute)}${two(at.second)}';
  }

  static String _csv(String value) => value.contains(',') || value.contains('"')
      ? '"${value.replaceAll('"', '""')}"'
      : value;

  static String _duration(int millis) {
    final minutes = millis ~/ 60000;
    final hours = minutes ~/ 60;
    if (hours > 0) return '$hours h ${minutes % 60} min';
    return '$minutes min';
  }

  /// 按日应用明细写 CSV，UTF-8 带 BOM。
  static Future<String> exportCsv(Directory root, List<DailyRecord> days) async {
    final file = File(
      '${exportDir(root).path}${Platform.pathSeparator}'
      'stats-${_stamp(DateTime.now())}.csv',
    );
    final buffer = StringBuffer('date,appKey,displayName,millis\n');
    for (final day in days) {
      for (final app in day.apps.values) {
        buffer.writeln(
          '${day.date},${_csv(app.appKey)},${_csv(app.displayName)},'
          '${app.totalMillis}',
        );
      }
    }
    final body = utf8.encode(buffer.toString());
    await file.writeAsBytes(<int>[0xEF, 0xBB, 0xBF, ...body], flush: true);
    return file.path;
  }

  /// 本周周报 Markdown，含总量、Top 5 与上周对比。
  static String weeklyReport(
    Strings s,
    RecordRange current,
    RecordRange previous,
  ) {
    final buffer = StringBuffer()
      ..writeln('# ${s.weeklyTitle}')
      ..writeln()
      ..writeln('- ${s.weeklyInput}: ${_duration(current.total.inputMillis)}')
      ..writeln('- ${s.weeklyWait}: ${_duration(current.total.waitMillis)}')
      ..writeln()
      ..writeln('## ${s.weeklyTop}');
    final apps = current.total.apps.values.toList()
      ..sort((a, b) => b.totalMillis.compareTo(a.totalMillis));
    if (apps.isEmpty) {
      buffer.writeln(s.weeklyEmpty);
    } else {
      for (final app in apps.take(5)) {
        final share = current.total.totalMillis == 0
            ? 0
            : (app.totalMillis * 100 / current.total.totalMillis).round();
        final name = localizedDisplayName(
          app.appKey,
          app.displayName,
          s.lang.id,
        );
        buffer.writeln('- $name: ${_duration(app.totalMillis)} ($share%)');
      }
    }
    int delta(int now, int before) =>
        before == 0 ? 0 : ((now - before) * 100 / before).round();
    buffer.writeln();
    buffer.writeln(
      s.weeklyCompare(
        delta(current.total.inputMillis, previous.total.inputMillis),
        delta(current.total.waitMillis, previous.total.waitMillis),
      ),
    );
    return buffer.toString();
  }

  static Future<void> copyToClipboard(String text) =>
      Clipboard.setData(ClipboardData(text: text));
}
