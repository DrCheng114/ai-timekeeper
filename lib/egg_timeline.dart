/// 开源纪念彩蛋的提交时间线（构建时从 git log 抄录，运行时不调用 git）。
///
/// 每条含版本号、提交日期，以及提交信息的三语文本（zhCN / zhTW / en）。
/// 当前仓库只有以下真实提交（v1.6 / v1.7），没有 1.0~1.5 与 1.8~1.9
/// 的提交记录，因此不补写这些版本，避免编造。
///
/// 提交信息随界面语言显示，[EggTimelineEntry.noteFor] 按 langId 取值，
/// 未知语言回落到简体中文。
class EggTimelineEntry {
  const EggTimelineEntry({
    required this.version,
    required this.date,
    required this.zhCN,
    required this.zhTW,
    required this.en,
  });

  final String version;
  final String date;
  final String zhCN;
  final String zhTW;
  final String en;

  /// 按语言 id 取对应文案；未知语言回落简体。
  String noteFor(String langId) => switch (langId) {
        'en' => en,
        'zhTW' => zhTW,
        _ => zhCN,
      };
}

const List<EggTimelineEntry> kEggTimeline = <EggTimelineEntry>[
  EggTimelineEntry(
    version: '1.6',
    date: '2026-11-29',
    zhCN: '初始提交：问记 v1.6',
    zhTW: '初始提交：問記 v1.6',
    en: 'Initial commit: wenji v1.6',
  ),
  EggTimelineEntry(
    version: '1.6',
    date: '2026-11-29',
    zhCN: '安装包产物名改为 wenji_v1.6_setup',
    zhTW: '安裝包產物名改為 wenji_v1.6_setup',
    en: 'Installer output renamed to wenji_v1.6_setup',
  ),
  EggTimelineEntry(
    version: '1.6',
    date: '2026-11-29',
    zhCN: '重写 README：补充功能说明与许可证',
    zhTW: '重寫 README：補充功能說明與授權',
    en: 'README rewritten: features and license added',
  ),
  EggTimelineEntry(
    version: '1.6',
    date: '2026-11-29',
    zhCN: 'README 移除外链徽章',
    zhTW: 'README 移除外部連結徽章',
    en: 'External badges removed from README',
  ),
  EggTimelineEntry(
    version: '1.7',
    date: '2026-11-29',
    zhCN: 'WIP：v1.6.1 修复 + v1.7 进行中',
    zhTW: 'WIP：v1.6.1 修正 + v1.7 進行中',
    en: 'WIP: v1.6.1 fixes + v1.7 in progress',
  ),
];
