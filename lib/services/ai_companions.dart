/// AI 娘角色系统：原创拟人形象的角色定义、亲密度、排位与台词决策。
///
/// 纯 Dart：只吃 [DailyRecord] 列表，不碰 Flutter / 原生 / 网络 / 文件。
///
/// 版权说明：内置立绘是**本项目自行生成的原创图片**（assets/companions/），
/// 只用配色与抽象几何点缀暗示产品气质，不含任何厂商 Logo、官方角色、同人稿
/// 或第三方美术素材，与各家 AI 产品及其官方形象无关联、非官方、非授权衍生。
/// 用户可在本机 `companions/` 目录放自己的图片覆盖（问记娘除外），那些图片
/// 由用户自行负责权利，项目不内置、不打包、不上传、不分发。
/// [CompanionPainter] 保留为图片资源缺失时的纯代码兜底，不再作为默认形象。
library;

import '../models.dart';

/// 角色心情，决定眉眼嘴与台词前缀；纯展示，不影响任何计时数据。
enum CompanionMood { neutral, happy, proud, jealous, shy, sleepy, worried }

/// 发型：同一套骨架换发型就能区分角色。
enum CompanionHair { straight, twinTails, bob, short, bun, wavy }

/// 角色专属小点缀：取对应软件 / 模型特点的**抽象象征**，不是官方 logo。
/// 例如双子星（Gemini）、鲸鱼浪（DeepSeek）、云纹（通义）、小塔（秘塔）。
enum CompanionMotif {
  star, bubble, book, twinStar, wave, bean, moon, cloud, coin, ink,
  crystal, tower, arrow, shell, cherry, chatBox, chip, llama, leaf, bolt, gear,
}

/// 头饰：基础头饰随亲密度升级（发夹 → 星星 → 小皇冠）。
enum CompanionAccessory {
  none,
  clip,
  bow,
  star,
  crown,
  headphones,
  glasses,
  ahoge,
}

/// 一个角色的全部外观参数。颜色是 0xAARRGGBB 整数，UI 层用 Color(int) 取。
class CompanionSpec {
  const CompanionSpec({
    required this.id,
    required this.hair,
    required this.hairShade,
    required this.eye,
    required this.outfit,
    required this.outfitShade,
    required this.trim,
    required this.hairStyle,
    required this.baseAccessory,
    required this.motif,
  });

  final String id;
  final int hair;
  final int hairShade;
  final int eye;
  final int outfit;
  final int outfitShade;
  final int trim;
  final CompanionHair hairStyle;
  final CompanionAccessory baseAccessory;
  final CompanionMotif motif;

  /// 亲密度越高头饰越华丽；皇冠只给 Lv.5。
  CompanionAccessory accessoryFor(int level) {
    if (level >= 5) return CompanionAccessory.crown;
    if (level >= 4) return CompanionAccessory.star;
    return baseAccessory;
  }
}

/// 问记娘：正主。不是任何 AI 产品，用问记自己的紫 × 青品牌色，永远排首位。
const CompanionSpec kCompanionHostSpec = CompanionSpec(
  id: kCompanionHostId,
  hair: 0xFF7C6BF0,
  hairShade: 0xFF4433A8,
  eye: 0xFF35C2D6,
  outfit: 0xFFF6F2FF,
  outfitShade: 0xFFCFC3F7,
  trim: 0xFF6C5CE7,
  hairStyle: CompanionHair.wavy,
  baseAccessory: CompanionAccessory.star,
  motif: CompanionMotif.star,
);

/// 各大 AI 的原创角色参数。key 与 [kBuiltInAiApps] / usage_tips 的 appKey 一致。
/// 配色只作气质暗示，不复制任何官方视觉识别。
const Map<String, CompanionSpec> kCompanionSpecs = <String, CompanionSpec>{
  'doubao': CompanionSpec(
    id: 'doubao', hair: 0xFF7C8CF5, hairShade: 0xFF3E4CB0, eye: 0xFFFF6B8A,
    outfit: 0xFFFFF3F6, outfitShade: 0xFFFFC9D8, trim: 0xFF8C9CF8,
    hairStyle: CompanionHair.twinTails, baseAccessory: CompanionAccessory.bow,
    motif: CompanionMotif.bean,
  ),
  'kimi': CompanionSpec(
    id: 'kimi', hair: 0xFF2F4BA8, hairShade: 0xFF1B2C6B, eye: 0xFF7FA6F0,
    outfit: 0xFFEEF3FF, outfitShade: 0xFFB9C9F0, trim: 0xFF3E5FBF,
    hairStyle: CompanionHair.bob, baseAccessory: CompanionAccessory.clip,
    motif: CompanionMotif.moon,
  ),
  'qwenwork': CompanionSpec(
    id: 'qwenwork', hair: 0xFF7A6BF0, hairShade: 0xFF5B3FB0, eye: 0xFFB79BFF,
    outfit: 0xFFF5F0FF, outfitShade: 0xFFD8C7FA, trim: 0xFF615CED,
    hairStyle: CompanionHair.wavy, baseAccessory: CompanionAccessory.star,
    motif: CompanionMotif.cloud,
  ),
  'ernie': CompanionSpec(
    id: 'ernie', hair: 0xFF4F7FE0, hairShade: 0xFF264B9E, eye: 0xFFE86A5A,
    outfit: 0xFFF0F5FF, outfitShade: 0xFFBFD3F5, trim: 0xFF4A7BE8,
    hairStyle: CompanionHair.straight, baseAccessory: CompanionAccessory.clip,
    motif: CompanionMotif.ink,
  ),
  'yuanbao': CompanionSpec(
    id: 'yuanbao', hair: 0xFFE86A55, hairShade: 0xFFA8332A, eye: 0xFFF5B942,
    outfit: 0xFFFFF6EC, outfitShade: 0xFFF6D9B0, trim: 0xFFE8564A,
    hairStyle: CompanionHair.bun, baseAccessory: CompanionAccessory.bow,
    motif: CompanionMotif.coin,
  ),
  'chatglm': CompanionSpec(
    id: 'chatglm', hair: 0xFF6278DE, hairShade: 0xFF33479C, eye: 0xFF8FA6F5,
    outfit: 0xFFF1F3FF, outfitShade: 0xFFC4CDF5, trim: 0xFF5A6FE0,
    hairStyle: CompanionHair.straight, baseAccessory: CompanionAccessory.glasses,
    motif: CompanionMotif.crystal,
  ),
  'bigmodel': CompanionSpec(
    id: 'bigmodel', hair: 0xFF4396D8, hairShade: 0xFF1E5A96, eye: 0xFF63C6E8,
    outfit: 0xFFEDF8FF, outfitShade: 0xFFB7E2F5, trim: 0xFF3E8FD8,
    hairStyle: CompanionHair.short, baseAccessory: CompanionAccessory.glasses,
    motif: CompanionMotif.crystal,
  ),
  'metaso': CompanionSpec(
    id: 'metaso', hair: 0xFF46B48A, hairShade: 0xFF1F7459, eye: 0xFF66D6AC,
    outfit: 0xFFEFFBF5, outfitShade: 0xFFBCEBD5, trim: 0xFF3FAE7E,
    hairStyle: CompanionHair.bob, baseAccessory: CompanionAccessory.clip,
    motif: CompanionMotif.tower,
  ),
  'yuewen': CompanionSpec(
    id: 'yuewen', hair: 0xFFF2A557, hairShade: 0xFFB56A22, eye: 0xFFFFC978,
    outfit: 0xFFFFF7EC, outfitShade: 0xFFF7DDB6, trim: 0xFFF0A04B,
    hairStyle: CompanionHair.short, baseAccessory: CompanionAccessory.ahoge,
    motif: CompanionMotif.arrow,
  ),
  'hailuo': CompanionSpec(
    id: 'hailuo', hair: 0xFF48BFCB, hairShade: 0xFF1C788A, eye: 0xFF79E0E8,
    outfit: 0xFFEDFAFC, outfitShade: 0xFFB6E9EF, trim: 0xFF3FB8C8,
    hairStyle: CompanionHair.wavy, baseAccessory: CompanionAccessory.star,
    motif: CompanionMotif.shell,
  ),
  'cherry studio': CompanionSpec(
    id: 'cherry studio', hair: 0xFFDD5273, hairShade: 0xFF952440, eye: 0xFFFF8AA3,
    outfit: 0xFFFFF0F4, outfitShade: 0xFFF8C6D3, trim: 0xFFD8446B,
    hairStyle: CompanionHair.twinTails, baseAccessory: CompanionAccessory.bow,
    motif: CompanionMotif.cherry,
  ),
  'chatbox': CompanionSpec(
    id: 'chatbox', hair: 0xFF738CAC, hairShade: 0xFF3E5474, eye: 0xFF9FB8D6,
    outfit: 0xFFF2F5F9, outfitShade: 0xFFCBD6E4, trim: 0xFF6E86A8,
    hairStyle: CompanionHair.short, baseAccessory: CompanionAccessory.headphones,
    motif: CompanionMotif.chatBox,
  ),
  'lm studio': CompanionSpec(
    id: 'lm studio', hair: 0xFF726A90, hairShade: 0xFF3E3759, eye: 0xFFA79FC8,
    outfit: 0xFFF4F2F9, outfitShade: 0xFFD2CBDF, trim: 0xFF6B6488,
    hairStyle: CompanionHair.bob, baseAccessory: CompanionAccessory.glasses,
    motif: CompanionMotif.chip,
  ),
  'ollama': CompanionSpec(
    id: 'ollama', hair: 0xFF55555F, hairShade: 0xFF2B2B33, eye: 0xFF9A9AA8,
    outfit: 0xFFF5F5F6, outfitShade: 0xFFD3D3D8, trim: 0xFF4A4A55,
    hairStyle: CompanionHair.bun, baseAccessory: CompanionAccessory.ahoge,
    motif: CompanionMotif.llama,
  ),
  'workbuddy': CompanionSpec(
    id: 'workbuddy', hair: 0xFF35B994, hairShade: 0xFF1B7A61, eye: 0xFF5FD8B4,
    outfit: 0xFFEDFBF6, outfitShade: 0xFFB4EAD6, trim: 0xFF2FB98F,
    hairStyle: CompanionHair.short, baseAccessory: CompanionAccessory.clip,
    motif: CompanionMotif.leaf,
  ),
  'trae': CompanionSpec(
    id: 'trae', hair: 0xFF7364E6, hairShade: 0xFF3E32A0, eye: 0xFF9C8CFF,
    outfit: 0xFFF2F0FF, outfitShade: 0xFFCFC7F7, trim: 0xFF6A5AE0,
    hairStyle: CompanionHair.short, baseAccessory: CompanionAccessory.ahoge,
    motif: CompanionMotif.bolt,
  ),
  'dsh': CompanionSpec(
    id: 'dsh', hair: 0xFF3F63C8, hairShade: 0xFF1E3784, eye: 0xFF6E92EF,
    outfit: 0xFFEEF2FF, outfitShade: 0xFFBFCBF2, trim: 0xFF3A5FC8,
    hairStyle: CompanionHair.straight, baseAccessory: CompanionAccessory.headphones,
    motif: CompanionMotif.gear,
  ),
  'deepseek': CompanionSpec(
    id: 'deepseek', hair: 0xFF5374F0, hairShade: 0xFF2842A8, eye: 0xFF88A0FF,
    outfit: 0xFFF0F3FF, outfitShade: 0xFFC3CDFB, trim: 0xFF4D6BFF,
    hairStyle: CompanionHair.wavy, baseAccessory: CompanionAccessory.star,
    motif: CompanionMotif.wave,
  ),
  'chatgpt': CompanionSpec(
    id: 'chatgpt', hair: 0xFF10A37F, hairShade: 0xFF0A6E55, eye: 0xFF19C29D,
    outfit: 0xFFEEF9F5, outfitShade: 0xFFB6E7D7, trim: 0xFF10A37F,
    hairStyle: CompanionHair.bob, baseAccessory: CompanionAccessory.clip,
    motif: CompanionMotif.bubble,
  ),
  'claude': CompanionSpec(
    id: 'claude', hair: 0xFFD97757, hairShade: 0xFF9E4A31, eye: 0xFFF0A97F,
    outfit: 0xFFFFF5EE, outfitShade: 0xFFF0D2BC, trim: 0xFFD97757,
    hairStyle: CompanionHair.wavy, baseAccessory: CompanionAccessory.bow,
    motif: CompanionMotif.book,
  ),
  'gemini': CompanionSpec(
    id: 'gemini', hair: 0xFF7283EA, hairShade: 0xFF3949A8, eye: 0xFF9BC4F5,
    outfit: 0xFFF1F4FF, outfitShade: 0xFFC6D2F8, trim: 0xFF6C7DE8,
    hairStyle: CompanionHair.short, baseAccessory: CompanionAccessory.star,
    motif: CompanionMotif.twinStar,
  ),
};

/// 内置立绘分组：六套原创形象（Q 版 / 正常比例各一张），按品牌色系归类。
/// 同组角色共用一张立绘，由名字、专属徽记与品牌色区分身份。
String companionArtGroup(String appKey) => switch (appKey) {
      kCompanionHostId || 'qwenwork' || 'trae' => 'violet',
      'cherry studio' => 'rose',
      'yuanbao' || 'yuewen' || 'claude' => 'amber',
      'chatbox' || 'lm studio' || 'ollama' => 'slate',
      'hailuo' || 'workbuddy' || 'metaso' || 'chatgpt' => 'teal',
      _ => 'blue',
    };

/// 内置立绘资源路径；[CompanionArtStyle] 决定 Q 版还是正常比例。
String companionAssetFor(CompanionSpec spec, CompanionArtStyle style) =>
    'assets/companions/${companionArtGroup(spec.id)}_${style.id}.png';

/// 累计使用时长 → 亲密度等级 1~5。只改头饰与光点，不改角色身份。
int bondLevelFor(int totalMillis) {
  final hours = totalMillis / 3600000;
  if (hours >= 200) return 5;
  if (hours >= 50) return 4;
  if (hours >= 10) return 3;
  if (hours >= 1) return 2;
  return 1;
}

/// 问记娘的亲密度按「有记录的天数」算：她陪的是你坚持用问记这件事。
int hostBondLevelFor(int activeDays) {
  if (activeDays >= 60) return 5;
  if (activeDays >= 21) return 4;
  if (activeDays >= 7) return 3;
  if (activeDays >= 3) return 2;
  return 1;
}

/// 名册里的一行：某个角色当前的排位与亲密度。
class CompanionRosterEntry {
  const CompanionRosterEntry({
    required this.appKey,
    required this.spec,
    required this.displayName,
    required this.todayMillis,
    required this.totalMillis,
    required this.bond,
    required this.rank,
  });

  final String appKey;
  final CompanionSpec spec;
  final String displayName;

  /// 今日输入毫秒（决定「争宠」排位）。
  final int todayMillis;

  /// 累计输入毫秒（决定亲密度）。
  final int totalMillis;

  /// 亲密度等级 1~5。
  final int bond;

  /// 今日排名，1 起；问记娘固定 0（正主不参与排名）。
  final int rank;

  bool get isHost => appKey == kCompanionHostId;
}

/// 一届名册：正主 + 全部客人（按今日时长降序，其次累计时长）。
class CompanionRoster {
  const CompanionRoster({required this.host, required this.guests});

  final CompanionRosterEntry host;
  final List<CompanionRosterEntry> guests;

  /// 贴士的 appKey -> 说话角色。通用贴士、问记娘、未知应用都由正主代念。
  CompanionRosterEntry entryFor(String? appKey) {
    if (appKey == null ||
        appKey.isEmpty ||
        appKey == kCompanionHostId ||
        appKey == 'generic') {
      return host;
    }
    for (final guest in guests) {
      if (guest.appKey == appKey) return guest;
    }
    return host;
  }

  /// 今日陪用户最久的 AI（无数据时为 null）。
  String? get topAppKey =>
      guests.isNotEmpty && guests.first.todayMillis > 0
          ? guests.first.appKey
          : null;

  CompanionRosterEntry? get topGuest =>
      topAppKey == null ? null : guests.first;
}

/// 从记录聚合出本届名册。records 通常传当年（或全量）记录，顺序不限。
///
/// 全部角色始终在列（哪怕从没用过），这样零数据时也有角色可点、有话可说，
/// 不会出现「没人陪你」的空房间。
CompanionRoster buildCompanionRoster(
  List<DailyRecord> records, {
  required DateTime now,
  Map<String, String> aliases = const <String, String>{},
}) {
  final todayKey = formatDateKey(now);
  final today = <String, int>{};
  final total = <String, int>{};
  final names = <String, String>{};
  var hostDays = 0;

  for (final day in records) {
    if (day.inputMillis > 0) hostDays++;
    for (final app in day.apps.values) {
      if (app.inputMillis <= 0) continue;
      total[app.appKey] = (total[app.appKey] ?? 0) + app.inputMillis;
      if (day.date == todayKey) {
        today[app.appKey] = (today[app.appKey] ?? 0) + app.inputMillis;
      }
      names.putIfAbsent(app.appKey, () => app.displayName);
    }
  }

  final host = CompanionRosterEntry(
    appKey: kCompanionHostId,
    spec: kCompanionHostSpec,
    displayName: kCompanionHostId,
    todayMillis: 0,
    totalMillis: 0,
    bond: hostBondLevelFor(hostDays),
    rank: 0,
  );

  final guests = <CompanionRosterEntry>[
    for (final entry in kCompanionSpecs.entries)
      CompanionRosterEntry(
        appKey: entry.key,
        spec: entry.value,
        displayName: aliases[entry.key] ?? names[entry.key] ?? entry.key,
        todayMillis: today[entry.key] ?? 0,
        totalMillis: total[entry.key] ?? 0,
        bond: bondLevelFor(total[entry.key] ?? 0),
        rank: 0,
      ),
  ];

  guests.sort((a, b) {
    final byToday = b.todayMillis.compareTo(a.todayMillis);
    if (byToday != 0) return byToday;
    final byTotal = b.totalMillis.compareTo(a.totalMillis);
    if (byTotal != 0) return byTotal;
    return a.appKey.compareTo(b.appKey);
  });

  final ranked = <CompanionRosterEntry>[
    for (var i = 0; i < guests.length; i++)
      CompanionRosterEntry(
        appKey: guests[i].appKey,
        spec: guests[i].spec,
        displayName: guests[i].displayName,
        todayMillis: guests[i].todayMillis,
        totalMillis: guests[i].totalMillis,
        bond: guests[i].bond,
        rank: guests[i].todayMillis > 0 ? i + 1 : 0,
      ),
  ];

  return CompanionRoster(host: host, guests: ranked);
}

/// 心情：决定眉眼嘴与台词前缀。深夜优先级低于「今日第一」，避免盖过得意。
CompanionMood companionMood({
  required CompanionRosterEntry entry,
  required CompanionRoster roster,
  required DateTime now,
  required bool isSpeaking,
}) {
  final lateNight = now.hour >= 23 || now.hour < 5;
  if (entry.isHost) {
    if (lateNight) return CompanionMood.sleepy;
    return isSpeaking ? CompanionMood.happy : CompanionMood.neutral;
  }
  if (entry.totalMillis <= 0) return CompanionMood.shy;
  if (entry.todayMillis > 0 && entry.rank == 1) return CompanionMood.proud;
  if (lateNight) return CompanionMood.sleepy;
  if (entry.todayMillis <= 0) return CompanionMood.jealous;
  if (entry.rank > 1 && roster.topAppKey != null) {
    return CompanionMood.worried;
  }
  return CompanionMood.happy;
}

/// 台词前缀的 i18n key。前缀是一句短语气，正文仍是原小贴士文本。
///
/// [isRelay] 表示问记娘在替一个没有专属角色的应用代念贴士。
String companionLineKey({
  required CompanionMood mood,
  required bool isHost,
  required bool isRelay,
}) {
  if (isHost) {
    return isRelay ? 'companionLineRelay' : 'companionLineHost';
  }
  return switch (mood) {
    CompanionMood.proud => 'companionLineProud',
    CompanionMood.jealous => 'companionLineJealous',
    CompanionMood.shy => 'companionLineShy',
    CompanionMood.sleepy => 'companionLineSleepy',
    CompanionMood.worried => 'companionLineWorried',
    CompanionMood.happy => 'companionLineHappy',
    CompanionMood.neutral => 'companionLineNeutral',
  };
}
