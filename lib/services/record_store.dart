import 'dart:convert';
import 'dart:io';

import '../models.dart';

/// 一段日期区间的聚合结果。
class RecordRange {
  const RecordRange({required this.total, required this.days});

  /// 区间汇总：分项按 appKey 相加，小时桶逐格相加。
  final DailyRecord total;

  /// 每天一条，按日期升序；没有文件的日期补空记录。
  final List<DailyRecord> days;
}

/// 每日记录与配置的读写，全工程只有这里碰文件。
///
/// [root] 是应用支持目录：记录写在 `root/records/YYYY-MM-DD.json`，配置文件写在
/// `root/config.json`——刻意放在 records 之外，不会被 90 天清理误删。
/// 本类不依赖 Flutter，方便在独立进程里跑往返测试。
class RecordStore {
  RecordStore(this.root) {
    stdout.writeln('[STORE] root=${root.path}');
    stdout.writeln('[STORE] rootExists=${root.existsSync()}');
    stdout.writeln('[STORE] recordsDir=${recordsDirectory.path}');
    stdout.writeln('[STORE] recordsExists=${recordsDirectory.existsSync()}');
    stdout.writeln('[STORE] todayFile=${recordFile(formatDateKey(DateTime.now())).path}');
    stdout.writeln('[STORE] configFile=${configFile.path} exists=${configFile.existsSync()}');
  }

  final Directory root;

  Directory get recordsDirectory => Directory(
    '${root.path}${Platform.pathSeparator}$kRecordsDirName',
  );

  /// 某一天的记录文件。
  File recordFile(String dateKey) => File(
    '${recordsDirectory.path}${Platform.pathSeparator}$dateKey.json',
  );

  /// 形象图片目录，与 records 平级。
  Directory get avatarsDirectory => Directory(
    '${root.path}${Platform.pathSeparator}$kAvatarsDirName',
  );

  /// 日志目录，与 records 平级。
  Directory get logsDirectory => Directory(
    '${root.path}${Platform.pathSeparator}$kLogDirName',
  );

  File get configFile =>
      File('${root.path}${Platform.pathSeparator}$kConfigFileName');

  /// 启动最早调用：在任何文件打开或读取之前，把根目录及三个子目录一次建好。
  ///
  /// 全新安装时支持目录还不存在，先建目录再碰文件，避免首启因目录缺失失败。
  void ensureDirectoriesSync() {
    for (final dir in <Directory>[
      root,
      recordsDirectory,
      logsDirectory,
      avatarsDirectory,
    ]) {
      try {
        if (!dir.existsSync()) dir.createSync(recursive: true);
      } catch (error, stackTrace) {
        Logger.error('store', '预建目录失败 ${dir.path}', error, stackTrace);
      }
    }
  }

  /// 打开文件失败时重试一次；两次都失败记 ERROR 并返回 null。
  Future<String?> _readTextWithRetry(File file, String label) async {
    for (var attempt = 1; attempt <= 2; attempt++) {
      try {
        return await file.readAsString();
      } catch (error, stackTrace) {
        Logger.error('store', '$label 第 $attempt 次读取失败 ${file.path}', error, stackTrace);
      }
    }
    return null;
  }

  /// 写当天记录。先写同目录临时文件再改名，避免写一半留下坏 JSON。
  Future<void> save(DailyRecord record) async {
    final directory = recordsDirectory;
    final target = recordFile(record.date);
    stdout.writeln('[SAVE] enter date=${record.date} apps=${record.apps.length} target=${target.path}');
    if (!await directory.exists()) {
      await directory.create(recursive: true);
      stdout.writeln('[SAVE] created records dir');
    }
    final temp = File('${target.path}.tmp');
    try {
      final payload = jsonEncode(record.toJson());
      await temp.writeAsString(payload, flush: true);
      stdout.writeln('[SAVE] temp bytes=${await temp.length()}');
      await temp.rename(target.path);
      final exists = await target.exists();
      final bytes = exists ? await target.length() : -1;
      stdout.writeln('[SAVE] done exists=$exists bytes=$bytes');
    } catch (error, stackTrace) {
      stdout.writeln('[SAVE] FAILED ${error.runtimeType}: $error\n$stackTrace');
      try {
        if (await temp.exists()) await temp.delete();
      } catch (cleanupError, cleanupStack) {
        stdout.writeln('[SAVE] temp cleanup failed: $cleanupError\n$cleanupStack');
      }
      rethrow;
    }
  }

  /// 读某一天的记录；文件不存在或内容损坏都返回当天的空记录，不抛异常。
  Future<DailyRecord> load(String dateKey) async {
    final empty = DailyRecord(date: dateKey);
    final file = recordFile(dateKey);
    try {
      if (!await file.exists()) {
        stdout.writeln('[LOAD] missing -> empty (${file.path})');
        return empty;
      }
      final raw = await _readTextWithRetry(file, '记录 $dateKey');
      if (raw == null) {
        stdout.writeln('[LOAD] 两次读取均失败 -> empty (${file.path})');
        return empty;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        stdout.writeln('[LOAD] not a map -> empty, raw=$raw');
        return empty;
      }
      final record = DailyRecord.fromJson(
        decoded.map((key, value) => MapEntry(key.toString(), value)),
      );
      stdout.writeln('[LOAD] ok bytes=${raw.length} apps=${record.apps.length} input=${record.inputMillis} wait=${record.waitMillis}');
      return record;
    } catch (error, stackTrace) {
      stdout.writeln('[LOAD] FAILED ${error.runtimeType}: $error\n$stackTrace -> empty');
      return empty;
    }
  }

  /// 读 [from]~[to]（含首尾，按本地日期）的每日记录并聚合。
  Future<RecordRange> loadRange(DateTime from, DateTime to) async {
    final days = <DailyRecord>[];
    var total = DailyRecord(date: formatDateKey(to));
    var cursor = DateTime(from.year, from.month, from.day);
    final end = DateTime(to.year, to.month, to.day);
    while (!cursor.isAfter(end)) {
      final record = await load(formatDateKey(cursor));
      days.add(record);
      total = total.merge(record);
      cursor = cursor.add(const Duration(days: 1));
    }
    return RecordRange(total: total, days: days);
  }

  /// 只保留最近 [days] 天（含今天），records 与 logs 共用同一窗口。
  ///
  /// 边界那天保留：今天是 D，保留 D-(days-1) 到 D，更早的才删。
  /// 两类文件分别计数返回。
  Future<({int records, int logs})> pruneOlderThan(int days) async {
    if (days <= 0) return (records: 0, logs: 0);
    final records = await _pruneDirectory(recordsDirectory, days, (name) {
      if (!name.endsWith('.json')) return null;
      return name.substring(0, name.length - 5);
    });
    final logs = await _pruneDirectory(logsDirectory, days, (name) {
      if (!name.startsWith(kLogFilePrefix) || !name.endsWith('.log')) {
        return null;
      }
      return name.substring(
        kLogFilePrefix.length,
        name.length - 4,
      );
    });
    return (records: records, logs: logs);
  }

  /// 按修改时间清理 logs 下早于 [days] 天的 app-*.log，单次最多 [maxFiles] 个。
  /// 单个文件删除失败只记 WARN，不中断整轮清理。
  Future<int> pruneLogsByMtime(int days, int maxFiles) async {
    final dir = logsDirectory;
    if (!await dir.exists()) return 0;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    var removed = 0;
    await for (final entity in dir.list()) {
      if (removed >= maxFiles) break;
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!name.startsWith(kLogFilePrefix) || !name.endsWith('.log')) continue;
      try {
        if (!(await entity.stat()).modified.isBefore(cutoff)) continue;
        await entity.delete();
        removed++;
      } catch (error) {
        Logger.warn('prune', '清理过期日志失败 $name $error');
      }
    }
    return removed;
  }

  Future<int> _pruneDirectory(
    Directory directory,
    int days,
    String? Function(String name) dateKeyOf,
  ) async {
    if (!await directory.exists()) return 0;

    final now = DateTime.now();
    final boundary = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: days - 1));
    final boundaryKey = formatDateKey(boundary);

    var removed = 0;
    await for (final entity in directory.list()) {
      if (entity is! File) continue;
      final key = dateKeyOf(entity.uri.pathSegments.last);
      if (key == null || DateTime.tryParse(key) == null) continue;
      if (key.compareTo(boundaryKey) >= 0) continue;
      try {
        await entity.delete();
        removed++;
      } catch (error, stackTrace) {
        Logger.error(
          'prune',
          '删除失败 ${entity.path}',
          error,
          stackTrace,
        );
      }
    }
    return removed;
  }

  /// 读配置；文件不存在、内容损坏、结构不对，一律回到默认配置。
  Future<AppConfig> loadConfig() async {
    final file = configFile;
    try {
      if (!await file.exists()) {
        stdout.writeln('[CONFIG] missing -> default (${file.path})');
        return const AppConfig();
      }
      final raw = await _readTextWithRetry(file, '配置');
      if (raw == null) {
        stdout.writeln('[CONFIG] 两次读取均失败 -> default (${file.path})');
        return const AppConfig();
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        stdout.writeln('[CONFIG] not a map -> default, raw=$raw');
        return const AppConfig();
      }
      final config = AppConfig.fromJson(
        decoded.map((key, value) => MapEntry(key.toString(), value)),
      );
      stdout.writeln('[CONFIG] loaded bytes=${raw.length} allow=${config.allowlist} exclude=${config.excludelist}');
      // 老配置缺字段时补默认值并回写一次，之后不再重复写。
      const newKeys = <String>[
        'typingThresholdMs',
        'awayThresholdMs',
        'themeMode',
        'windowBindings',
        'autostartEnabled',
        'hasCompletedOnboarding',
        'silentStart',
        'hideTrayIcon',
        'tipRotationSec',
        'lang',
        'eggSelfViewShown',
        'launchCount',
        'settingsOpenCount',
        'tipsShownCount',
        'installAt',
        'eggAuthorNoteShown',
        'milestonesHit',
        'eggFound',
        'eggRevealed',
        'eggNightOwlSeen',
        'restRemindEnabled',
        'restRemindMinutes',
        'pomodoroEnabled',
        'pomodoroMinutes',
        'appAliases',
        'dailyGoalMinutes',
      ];
      // lang 非法时 AppConfig 会回落 zhCN，这里同样回写一次。
      final langNeedsWrite = decoded['lang'] != config.lang;
      if (langNeedsWrite || newKeys.any((key) => !decoded.containsKey(key))) {
        await saveConfig(config);
        stdout.writeln('[CONFIG] 补齐缺失字段并回写');
      }
      return config;
    } catch (error, stackTrace) {
      stdout.writeln('[CONFIG] parse FAILED ${error.runtimeType}: $error\n$stackTrace -> default');
      return const AppConfig();
    }
  }

  /// 写配置，同样走临时文件 + 改名。
  Future<void> saveConfig(AppConfig config) async {
    final target = configFile;
    stdout.writeln('[CFGSAVE] enter target=${target.path} allow=${config.allowlist} exclude=${config.excludelist}');
    if (!await root.exists()) {
      await root.create(recursive: true);
      stdout.writeln('[CFGSAVE] created root');
    }
    final temp = File('${target.path}.tmp');
    try {
      await temp.writeAsString(jsonEncode(config.toJson()), flush: true);
      stdout.writeln('[CFGSAVE] temp bytes=${await temp.length()}');
      await temp.rename(target.path);
      final exists = await target.exists();
      final bytes = exists ? await target.length() : -1;
      stdout.writeln('[CFGSAVE] done exists=$exists bytes=$bytes');
    } catch (error, stackTrace) {
      stdout.writeln('[CFGSAVE] FAILED ${error.runtimeType}: $error\n$stackTrace');
      rethrow;
    }
  }
}