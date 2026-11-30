import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';

import '../models.dart';
import 'export_service.dart';

/// 数据备份与恢复；crash_reports 与 exports 不参与恢复。
class BackupService {
  static String _stamp(DateTime at) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${at.year}${two(at.month)}${two(at.day)}-'
        '${two(at.hour)}${two(at.minute)}${two(at.second)}';
  }

  static Future<String> backup(Directory root) async {
    final path = '${ExportService.exportDir(root).path}${Platform.pathSeparator}'
        'backup-${_stamp(DateTime.now())}.zip';
    final encoder = ZipFileEncoder();
    encoder.create(path);
    final metaFile = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'wenji-meta-${_stamp(DateTime.now())}.json',
    );
    await metaFile.writeAsString(
      jsonEncode(<String, dynamic>{
        'appVersion': kAppVersion,
        'exportedAt': DateTime.now().toIso8601String(),
      }),
      flush: true,
    );
    encoder.addFileSync(metaFile, 'meta.json');
    metaFile.deleteSync();
    final config = File('${root.path}${Platform.pathSeparator}$kConfigFileName');
    if (config.existsSync()) encoder.addFileSync(config, kConfigFileName);
    for (final name in <String>[kRecordsDirName, 'avatars']) {
      final dir = Directory('${root.path}${Platform.pathSeparator}$name');
      if (dir.existsSync()) {
        encoder.addDirectorySync(dir);
      }
    }
    encoder.close();
    return path;
  }

  /// 返回 zip 根目录 meta.json 的 appVersion；缺失视为旧备份。
  static String? readBackupVersion(String zipPath) {
    try {
      final archive = ZipDecoder().decodeBytes(File(zipPath).readAsBytesSync());
      for (final entry in archive.files) {
        if (entry.name != 'meta.json') continue;
        final decoded = jsonDecode(utf8.decode(entry.content as List<int>));
        return decoded is Map ? decoded['appVersion']?.toString() : null;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  /// 只比较主、次版本号，修订号不参与判定。
  static int compareMajorMinor(String a, String b) {
    int parse(String v) {
      final parts = v.split('.');
      return (int.tryParse(parts.first) ?? 0) * 100 +
          (parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0);
    }
    return parse(a).compareTo(parse(b));
  }

  /// 解压覆盖；返回是否成功。
  static Future<bool> restore(Directory root, String zipPath) async {
    try {
      final archive = ZipDecoder().decodeBytes(File(zipPath).readAsBytesSync());
      for (final entry in archive.files) {
        final name = entry.name;
        if (entry.isFile && name.isNotEmpty) {
          if (name.startsWith('crash_reports') || name.startsWith('exports')) {
            continue;
          }
          final target = File(
            '${root.path}${Platform.pathSeparator}'
            '${name.replaceAll('/', Platform.pathSeparator)}',
          );
          if (!target.parent.existsSync()) {
            target.parent.createSync(recursive: true);
          }
          await target.writeAsBytes(entry.content as List<int>, flush: true);
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static int compareVersion(String a, String b) {
    int parse(String v) {
      final parts = v.split('.');
      return parts.fold<int>(
        0,
        (sum, part) => sum * 100 + (int.tryParse(part) ?? 0),
      );
    }
    return parse(a).compareTo(parse(b));
  }
}
