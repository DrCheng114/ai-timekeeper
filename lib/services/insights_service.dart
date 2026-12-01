/// 数据分析服务：年度报告、效率洞察、连续打卡三套指标的统一计算入口。
///
/// 纯计算：只吃 [DailyRecord] 列表，不碰原生、不读配置、不联网。
/// 输入时长与等待时长分开统计，所有派生数字都从同一批记录聚合，保证三套
/// 功能看到的是同一份真相。
library;

import '../models.dart';

/// 单项排行：appKey + 展示名 + 毫秒。
class RankItem {
  const RankItem({required this.appKey, required this.name, required this.millis});

  final String appKey;
  final String name;
  final int millis;
}

/// 星期几的聚合（1=周一，7=周日）。
class WeekdayInsight {
  const WeekdayInsight({
    required this.weekday,
    required this.inputMillis,
    required this.waitMillis,
  });

  final int weekday;
  final int inputMillis;
  final int waitMillis;

  int get totalMillis => inputMillis + waitMillis;

  /// 输入占比 0~1；等待多说明 AI 在跑或人在发呆。
  double get inputRatio =>
      totalMillis == 0 ? 0 : inputMillis / totalMillis;
}

/// 小时的聚合（0~23）。
class HourInsight {
  const HourInsight({
    required this.hour,
    required this.inputMillis,
    required this.waitMillis,
  });

  final int hour;
  final int inputMillis;
  final int waitMillis;

  int get totalMillis => inputMillis + waitMillis;

  double get inputRatio =>
      totalMillis == 0 ? 0 : inputMillis / totalMillis;
}

/// 年度报告的全部数字。
class AnnualReport {
  const AnnualReport({
    required this.year,
    required this.totalInputMillis,
    required this.totalWaitMillis,
    required this.activeDays,
    required this.topApps,
    required this.bestDay,
    required this.bestDayMillis,
    required this.currentStreak,
    required this.longestStreak,
    required this.inputRatio,
    required this.dailyAverageMillis,
  });

  final int year;
  final int totalInputMillis;
  final int totalWaitMillis;
  final int activeDays;

  /// 按输入时长排序的前若干应用。
  final List<RankItem> topApps;

  /// 输入时长最高的一天（yyyy-MM-dd），无数据时为空串。
  final String bestDay;
  final int bestDayMillis;

  /// 截至报告日的连续天数、以及历史最长连续天数。
  final int currentStreak;
  final int longestStreak;

  /// 输入占总时长的比例 0~1。
  final double inputRatio;

  /// 有记录日的日均输入毫秒。
  final int dailyAverageMillis;

  int get totalMillis => totalInputMillis + totalWaitMillis;
}

/// 效率洞察：黄金时段与高效星期几。
class EfficiencyInsight {
  const EfficiencyInsight({
    required this.bestHour,
    required this.bestWeekday,
    required this.hours,
    required this.weekdays,
  });

  /// 输入时长最高的小时（0~23）。
  final int bestHour;

  /// 输入时长最高的星期几（1~7）。
  final int bestWeekday;

  /// 各小时明细，始终 24 项。
  final List<HourInsight> hours;

  /// 各星期明细，始终 7 项。
  final List<WeekdayInsight> weekdays;

  bool get hasData => hours.any((h) => h.totalMillis > 0);
}

class InsightsService {
  const InsightsService._();

  /// 从一批日记录算年度报告。records 通常传当年（或全量）记录。
  static AnnualReport annual(
    List<DailyRecord> records, {
    required int year,
    required String lang,
    int topAppCount = 5,
  }) {
    var input = 0;
    var wait = 0;
    var activeDays = 0;
    var bestDay = '';
    var bestDayMillis = 0;
    final appTotals = <String, int>{};
    final appNames = <String, String>{};

    for (final day in records) {
      final dayInput = day.inputMillis;
      final dayWait = day.waitMillis;
      input += dayInput;
      wait += dayWait;
      if (dayInput > 0) activeDays++;
      if (dayInput > bestDayMillis) {
        bestDayMillis = dayInput;
        bestDay = day.date;
      }
      for (final entry in day.apps.entries) {
        appTotals[entry.key] =
            (appTotals[entry.key] ?? 0) + entry.value.inputMillis;
        appNames[entry.key] = entry.value.displayName;
      }
    }

    final topApps = appTotals.entries
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final ranked = <RankItem>[
      for (final entry in topApps.take(topAppCount))
        RankItem(
          appKey: entry.key,
          name: localizedDisplayName(
            entry.key,
            appNames[entry.key] ?? entry.key,
            lang,
          ),
          millis: entry.value,
        ),
    ];

    final streak = _streaks(records);
    final total = input + wait;

    return AnnualReport(
      year: year,
      totalInputMillis: input,
      totalWaitMillis: wait,
      activeDays: activeDays,
      topApps: ranked,
      bestDay: bestDay,
      bestDayMillis: bestDayMillis,
      currentStreak: streak.$1,
      longestStreak: streak.$2,
      inputRatio: total == 0 ? 0 : input / total,
      dailyAverageMillis: activeDays == 0 ? 0 : input ~/ activeDays,
    );
  }

  /// 从一批日记录算效率洞察，按 hourlyInput/hourlyWait 聚合。
  static EfficiencyInsight efficiency(List<DailyRecord> records) {
    final hourInput = List<int>.filled(24, 0);
    final hourWait = List<int>.filled(24, 0);
    // 索引 0 = 周一，6 = 周日。
    final weekInput = List<int>.filled(7, 0);
    final weekWait = List<int>.filled(7, 0);

    for (final day in records) {
      for (var h = 0; h < 24; h++) {
        if (h < day.hourlyInput.length) hourInput[h] += day.hourlyInput[h];
        if (h < day.hourlyWait.length) hourWait[h] += day.hourlyWait[h];
      }
      final parsed = DateTime.tryParse(day.date);
      if (parsed != null) {
        final idx = parsed.weekday - 1;
        weekInput[idx] += day.inputMillis;
        weekWait[idx] += day.waitMillis;
      }
    }

    final hours = <HourInsight>[
      for (var h = 0; h < 24; h++)
        HourInsight(hour: h, inputMillis: hourInput[h], waitMillis: hourWait[h]),
    ];
    final weekdays = <WeekdayInsight>[
      for (var i = 0; i < 7; i++)
        WeekdayInsight(
          weekday: i + 1,
          inputMillis: weekInput[i],
          waitMillis: weekWait[i],
        ),
    ];

    var bestHour = 0;
    for (var h = 1; h < 24; h++) {
      if (hourInput[h] > hourInput[bestHour]) bestHour = h;
    }
    var bestWeekday = 1;
    for (var i = 1; i < 7; i++) {
      if (weekInput[i] > weekInput[bestWeekday - 1]) bestWeekday = i + 1;
    }

    return EfficiencyInsight(
      bestHour: bestHour,
      bestWeekday: bestWeekday,
      hours: hours,
      weekdays: weekdays,
    );
  }

  /// 连续天数：(截至最后一天, 历史最长)。只把输入 > 0 的算作活跃日。
  ///
  /// 传入的 records 需按日期升序；“截至最后一天”以列表里最晚的日期为锚点，
  /// 这样即便今天还没开始计时，也不会把昨天的连续记录误清零。
  static (int, int) _streaks(List<DailyRecord> records) {
    final active = <DateTime>{};
    for (final day in records) {
      if (day.inputMillis <= 0) continue;
      final parsed = DateTime.tryParse(day.date);
      if (parsed != null) {
        active.add(DateTime(parsed.year, parsed.month, parsed.day));
      }
    }
    if (active.isEmpty) return (0, 0);

    final sorted = active.toList()..sort();
    var longest = 1;
    var run = 1;
    for (var i = 1; i < sorted.length; i++) {
      final diff = sorted[i].difference(sorted[i - 1]).inDays;
      if (diff == 1) {
        run++;
      } else {
        if (run > longest) longest = run;
        run = 1;
      }
    }
    if (run > longest) longest = run;

    // 当前连续：从最晚活跃日往前数，容忍今天尚未计时（锚点是最晚活跃日）。
    var current = 1;
    var cursor = sorted.last;
    for (var i = sorted.length - 2; i >= 0; i--) {
      final expected = cursor.subtract(const Duration(days: 1));
      if (sorted[i] == expected) {
        current++;
        cursor = sorted[i];
      } else {
        break;
      }
    }
    return (current, longest);
  }
}
