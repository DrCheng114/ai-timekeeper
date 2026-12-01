// 问记 v2.8 桌宠动作模板注册表（纯 Dart，不依赖 Flutter / 原生 / 网络）。
//
// 重要：动作内容**不是代码生成的**。每段动作由 AI 视频模型以角色立绘为首帧
// 生成，再抽帧、去白底、压成透明 PNG 帧序列放进 assets/pet_motions/。
// 本文件只描述「有哪些模板、什么时候该播、素材在哪、覆盖哪些角色」，
// 播放由 UI 层的帧序列播放器负责。没有骨骼节点 / 骨架插值 / 程序化动画。

import '../models.dart';
import 'ai_companions.dart';

/// 一段动作的循环方式。
enum PetMotionLoop {
  /// 正放到底后倒放回起点（首尾姿态接近时衔接柔和，不生硬）。
  pingPong,

  /// 播一遍就停，回到静态立绘。适合自动触发的一次性小动作。
  once,
}

/// 桌宠的心情标签，用于把动作模板匹配到角色人设与当前状态。
enum PetMotionMood { gentle, lively, sleepy, proud, focused }

/// 一个动作模板。
class PetMotionTemplate {
  const PetMotionTemplate({
    required this.id,
    required this.nameKey,
    required this.hintKey,
    required this.frameCount,
    required this.fps,
    required this.loop,
    required this.moods,
    required this.available,
    this.dir = '',
    this.supportedKeys = const <String>{kCompanionHostId},
  });

  /// 模板 id，存进 config.petMotionId。
  final String id;

  /// 三语文案 key（在 i18n.dart 里查表）。
  final String nameKey;
  final String hintKey;

  /// 帧序列长度与播放帧率。
  final int frameCount;
  final int fps;

  final PetMotionLoop loop;
  final Set<PetMotionMood> moods;

  /// 是否已经产出素材。试行版只有打招呼这一条是 true，
  /// 其余作为可扩展槽位显示在菜单里并标注「制作中」，不会假装能动。
  final bool available;

  /// assets/pet_motions/ 下的子目录名。
  final String dir;

  /// 哪些角色有这一段动作的帧素材。试行版仅正主问记娘有，
  /// 避免把问记娘的脸套到别的 AI 娘身上。
  final Set<String> supportedKeys;

  bool supports(String appKey) => available && supportedKeys.contains(appKey);

  /// 第 [index] 帧的资源路径，index 从 0 起。
  String assetPath(int index) {
    final n = index.clamp(0, frameCount - 1).toString().padLeft(3, '0');
    return 'assets/$kPetMotionsDirName/$dir/f_$n.png';
  }

  /// pingPong 一个来回的总步数（首尾帧不重复），用于计算播放时长。
  int get steps => loop == PetMotionLoop.pingPong
      ? (frameCount * 2 - 2).clamp(1, 1 << 30)
      : frameCount;

  Duration get stepDuration => Duration(
        milliseconds: (1000 / fps).round().clamp(16, 1000),
      );
}

/// 试行版动作模板清单。
///
/// `greet` 是本次由生视频子代理产出的样片；其余 4 个是**预留槽位**，
/// 覆盖了「温柔 / 活泼 / 犯困 / 得意 / 专注」五类人设，后续按角色批量产出
/// 素材时只要把 available 打开、补齐 supportedKeys 与 dir 即可，UI 无需改动。
const List<PetMotionTemplate> kPetMotionTemplates = <PetMotionTemplate>[
  PetMotionTemplate(
    id: 'greet',
    nameKey: 'petMotionGreet',
    hintKey: 'petMotionGreetHint',
    frameCount: 24,
    fps: 12,
    loop: PetMotionLoop.pingPong,
    moods: <PetMotionMood>{PetMotionMood.gentle, PetMotionMood.lively},
    available: true,
    dir: 'greet',
  ),
  PetMotionTemplate(
    id: 'stretch',
    nameKey: 'petMotionStretch',
    hintKey: 'petMotionStretchHint',
    frameCount: 24,
    fps: 12,
    loop: PetMotionLoop.pingPong,
    moods: <PetMotionMood>{PetMotionMood.sleepy, PetMotionMood.lively},
    available: false,
    dir: 'stretch',
  ),
  PetMotionTemplate(
    id: 'read',
    nameKey: 'petMotionRead',
    hintKey: 'petMotionReadHint',
    frameCount: 24,
    fps: 12,
    loop: PetMotionLoop.pingPong,
    moods: <PetMotionMood>{PetMotionMood.focused, PetMotionMood.gentle},
    available: false,
    dir: 'read',
  ),
  PetMotionTemplate(
    id: 'cheer',
    nameKey: 'petMotionCheer',
    hintKey: 'petMotionCheerHint',
    frameCount: 24,
    fps: 12,
    loop: PetMotionLoop.once,
    moods: <PetMotionMood>{PetMotionMood.proud, PetMotionMood.lively},
    available: false,
    dir: 'cheer',
  ),
  PetMotionTemplate(
    id: 'doze',
    nameKey: 'petMotionDoze',
    hintKey: 'petMotionDozeHint',
    frameCount: 24,
    fps: 12,
    loop: PetMotionLoop.pingPong,
    moods: <PetMotionMood>{PetMotionMood.sleepy, PetMotionMood.focused},
    available: false,
    dir: 'doze',
  ),
];

/// 按 id 取模板；未知 id 一律回退到 null（调用方按 auto 处理）。
PetMotionTemplate? petMotionById(String id) {
  for (final t in kPetMotionTemplates) {
    if (t.id == id) return t;
  }
  return null;
}

/// 角色人设标签：由 ai_companions.dart 的 motif / 发型推一个主气质，
/// 用于自动触发时挑「符合人设」的动作，而不是全场随机乱动。
PetMotionMood petPersonaMood(String appKey) {
  if (appKey == kCompanionHostId) return PetMotionMood.gentle;
  final spec = kCompanionSpecs[appKey];
  if (spec == null) return PetMotionMood.gentle;
  return switch (spec.motif) {
    CompanionMotif.book ||
    CompanionMotif.ink ||
    CompanionMotif.tower ||
    CompanionMotif.chip ||
    CompanionMotif.gear ||
    CompanionMotif.crystal ||
    CompanionMotif.twinStar => PetMotionMood.focused,
    CompanionMotif.star ||
    CompanionMotif.cloud ||
    CompanionMotif.moon ||
    CompanionMotif.shell ||
    CompanionMotif.wave ||
    CompanionMotif.bubble => PetMotionMood.gentle,
    CompanionMotif.bean ||
    CompanionMotif.coin ||
    CompanionMotif.cherry ||
    CompanionMotif.bolt ||
    CompanionMotif.arrow ||
    CompanionMotif.chatBox ||
    CompanionMotif.leaf ||
    CompanionMotif.llama => PetMotionMood.lively,
  };
}

/// 当前状态叠加到角色人设上：离开 / 深夜偏犯困，输入中偏专注，
/// 等待则保留原本气质。
PetMotionMood petMoodFor(String appKey, String statusKey) {
  final persona = petPersonaMood(appKey);
  return switch (statusKey) {
    'Away' || 'Paused' => PetMotionMood.sleepy,
    'Typing' when persona == PetMotionMood.gentle => PetMotionMood.focused,
    _ => persona,
  };
}

/// 自动触发时挑一个动作：优先匹配当前心情 + 该角色确实有素材的模板。
/// 没有可用素材时返回 null，桌宠保持静态立绘（绝不用代码假装动作）。
PetMotionTemplate? pickAutoMotion(String appKey, PetMotionMood mood) {
  final candidates = kPetMotionTemplates
      .where((t) => t.supports(appKey) && t.moods.contains(mood))
      .toList(growable: false);
  if (candidates.isNotEmpty) return candidates.first;
  final fallback = kPetMotionTemplates
      .where((t) => t.supports(appKey))
      .toList(growable: false);
  return fallback.isEmpty ? null : fallback.first;
}

/// 已产出素材、且对 [appKey] 有效的模板数量（UI 判断是否显示空态）。
int availableMotionCount(String appKey) => kPetMotionTemplates
    .where((t) => t.supports(appKey))
    .length;
