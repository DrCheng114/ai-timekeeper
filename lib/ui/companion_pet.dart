// 问记 v2.8 桌宠（试行）：**一个透明置顶窗里同时放好几只**桌宠。
//
// 每只桌宠可以独立拖动、右键隐藏 / 选动作模板；没被手动指定时，会按角色
// 人设与当前状态，隔一会儿自动触发一段动作。
//
// 动作内容全部来自 AI 视频模型生成的帧序列（assets/pet_motions/），
// 这里只做「什么时候播哪一段」，不生成动作、不做骨骼动画。
// 零新依赖、不改 windows/ 原生侧；进出仍走 window_manager 的可逆 API。

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:window_manager/legacy.dart' show DragToMoveArea;

import '../i18n.dart';
import '../models.dart';
import '../services/ai_companions.dart';
import '../services/pet_motions.dart';
import '../services/recorder.dart';
import 'app_theme.dart';
import 'companion_painter.dart';
import 'pet_frame_player.dart';

/// 单只桌宠在窗口内的落点（相对左上角，逻辑像素）。
class _PetPlacement {
  const _PetPlacement({required this.x, required this.y});
  final double x;
  final double y;
}

class CompanionPetPage extends StatefulWidget {
  const CompanionPetPage({
    super.key,
    required this.recorder,
    required this.strings,
    required this.style,
    required this.onExitPet,
  });

  final Recorder recorder;
  final Strings strings;
  final CompanionArtStyle style;
  final VoidCallback onExitPet;

  @override
  State<CompanionPetPage> createState() => _CompanionPetPageState();
}

class _CompanionPetPageState extends State<CompanionPetPage> {
  /// appKey -> 位置。名册变化时为新成员补一个默认落点。
  final Map<String, _PetPlacement> _placements = <String, _PetPlacement>{};

  /// appKey -> 右键临时指定的模板 id（null = 跟随全局设置）。
  final Map<String, String?> _motionOverrides = <String, String?>{};

  /// appKey -> 当前正在播放的一次性动作；null = 站着不动。
  final Map<String, PetMotionTemplate?> _activeMotion =
      <String, PetMotionTemplate?>{};

  Timer? _autoTimer;
  final math.Random _random = math.Random();
  bool _menuOpen = false;

  @override
  void initState() {
    super.initState();
    _syncPlacements();
    _scheduleNextAuto();
  }

  @override
  void didUpdateWidget(covariant CompanionPetPage old) {
    super.didUpdateWidget(old);
    // 配置（名册 / 解锁状态）变化后同步落点，不在 build 里改状态。
    _syncPlacements();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    super.dispose();
  }

  /// 沿用 v2.7 规则：桌宠只显示已解锁的 AI 娘；问记娘永远在场。
  List<String> _keys() => widget.recorder.config.petRoster
      .where((k) =>
          k == kCompanionHostId || widget.recorder.isCompanionUnlocked(k))
      .toList(growable: false);

  /// 初始落点：横向均匀铺开、纵向轻微错落，避免几只完全重叠。
  void _syncPlacements() {
    final keys = _keys();
    for (var i = 0; i < keys.length; i++) {
      _placements.putIfAbsent(
        keys[i],
        () => _PetPlacement(x: 24 + i * 152.0, y: 40 + (i % 2) * 26.0),
      );
    }
    final stale = _placements.keys.where((k) => !keys.contains(k)).toList();
    for (final k in stale) {
      _placements.remove(k);
      _motionOverrides.remove(k);
      _activeMotion.remove(k);
    }
  }

  void _scheduleNextAuto() {
    _autoTimer?.cancel();
    final sec = kPetAutoMinSec +
        _random.nextInt(kPetAutoMaxSec - kPetAutoMinSec + 1);
    _autoTimer = Timer(Duration(seconds: sec), _triggerAuto);
  }

  /// 自动触发：只挑「该角色确实有素材」且符合当前人设/状态的动作。
  void _triggerAuto() {
    if (!mounted) return;
    final keys = _keys();
    if (keys.isNotEmpty) {
      final key = keys[_random.nextInt(keys.length)];
      // 右键手动锁定模板时不打断用户的选择。
      final override = _motionOverrides[key];
      final globalId = widget.recorder.config.petMotionId;
      final manual = (override != null && override != kPetMotionAuto)
          ? override
          : (override == kPetMotionAuto
              ? null
              : (globalId != kPetMotionAuto ? globalId : null));
      if (manual == null) {
        final status = _statusKey();
        final mood = petMoodFor(key, status);
        final motion = pickAutoMotion(key, mood);
        if (motion != null) {
          setState(() => _activeMotion[key] = motion);
          // 一次性动作：播一个来回后回到静态立绘，然后排下一次。
          final playMs = motion.steps * motion.stepDuration.inMilliseconds;
          Timer(Duration(milliseconds: playMs + 240), () {
            if (!mounted) return;
            setState(() => _activeMotion[key] = null);
          });
        }
      }
    }
    _scheduleNextAuto();
  }

  String _statusKey() {
    final snapshot = widget.recorder.snapshot;
    if (widget.recorder.isPaused) return 'Paused';
    return switch (snapshot.status) {
      TrackingStatus.typing => 'Typing',
      TrackingStatus.waiting => 'Waiting',
      TrackingStatus.away => 'Away',
      _ => 'Idle',
    };
  }

  CompanionRosterEntry _entry(String key) {
    return CompanionRosterEntry(
      appKey: key,
      spec: key == kCompanionHostId
          ? kCompanionHostSpec
          : (kCompanionSpecs[key] ?? kCompanionHostSpec),
      displayName: key,
      todayMillis: 0,
      totalMillis: 0,
      bond: 3,
      rank: 0,
    );
  }

  String _name(String key, Strings s) {
    if (key == kCompanionHostId) return s.companionHostName;
    return localizedDisplayName(
      key,
      kBuiltInAiApps[key]?.displayName ?? key,
      s.lang.id,
    );
  }

  /// 当前应播放的模板：右键指定 > 全局设置 > 无（自动）。
  PetMotionTemplate? _lockedMotion(String key) {
    final override = _motionOverrides[key];
    final id = override ??
        (widget.recorder.config.petMotionId == kPetMotionAuto
            ? null
            : widget.recorder.config.petMotionId);
    if (id == null || id == kPetMotionAuto) return null;
    final t = petMotionById(id);
    if (t == null || !t.supports(key)) return null;
    return t;
  }

  void _move(String key, Offset delta, Size bounds) {
    final cur = _placements[key] ?? const _PetPlacement(x: 0, y: 0);
    const petW = 148.0;
    const petH = 224.0;
    final maxX = math.max(0.0, bounds.width - petW);
    final maxY = math.max(0.0, bounds.height - petH);
    setState(() {
      _placements[key] = _PetPlacement(
        x: (cur.x + delta.dx).clamp(0.0, maxX),
        y: (cur.y + delta.dy).clamp(0.0, maxY),
      );
    });
  }

  void _hide(String key) {
    widget.recorder.setPetRoster(key, add: false);
    setState(_syncPlacements);
    _toast(widget.strings.petHiddenToast);
  }

  void _addOne() {
    final keys = _keys();
    if (keys.length >= kPetMaxCount) {
      _toast(widget.strings.petRosterFull);
      return;
    }
    // 只加已解锁的角色，且优先没在桌上的。
    final candidates = kCompanionSpecs.keys
        .where((k) =>
            !keys.contains(k) && widget.recorder.isCompanionUnlocked(k))
        .toList(growable: false);
    if (candidates.isEmpty) {
      _toast(widget.strings.petNoCandidate);
      return;
    }
    final pick = candidates[_random.nextInt(candidates.length)];
    widget.recorder.setPetRoster(pick, add: true);
    setState(_syncPlacements);
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text, style: const TextStyle(fontSize: 11)),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        width: 240,
      ),
    );
  }

  Future<void> _showPetMenu(String key, Offset global) async {
    if (_menuOpen) return;
    _menuOpen = true;
    final s = widget.strings;
    final box = context.findRenderObject() as RenderBox?;
    final local = box == null ? global : box.globalToLocal(global);
    // RelativeRect 的后两个参数是「距右/下边的距离」，必须用窗口尺寸换算，
    // 不能直接把坐标塞进去，否则菜单会跑到窗口外被裁掉。
    final size = box?.size ?? const Size(680, 420);
    final dx = local.dx.clamp(0.0, (size.width - 1).clamp(1.0, size.width));
    final dy = local.dy.clamp(0.0, (size.height - 1).clamp(1.0, size.height));
    final result = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        dx,
        dy,
        (size.width - dx).clamp(1.0, size.width),
        (size.height - dy).clamp(1.0, size.height),
      ),
      items: <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          value: 'hide',
          height: 34,
          child: Row(
            children: <Widget>[
              const Icon(Icons.visibility_off, size: 16),
              const SizedBox(width: 8),
              Text(s.petMenuHide, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: kPetMotionAuto,
          height: 34,
          child: Text(s.petMotionAuto, style: const TextStyle(fontSize: 12)),
        ),
        for (final t in kPetMotionTemplates)
          PopupMenuItem<String>(
            value: t.available ? t.id : 'soon_${t.id}',
            height: 34,
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 150,
                  child: Text(
                    s.petMotionName(t.nameKey),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                if (!t.available)
                  Text(
                    s.petMotionComingSoon,
                    style: TextStyle(fontSize: 10, color: Colors.grey),
                  ),
              ],
            ),
          ),
      ],
    );
    _menuOpen = false;
    if (!mounted || result == null) return;
    if (result == 'hide') {
      _hide(key);
      return;
    }
    if (result.startsWith('soon_')) {
      _toast(s.petNoMotion);
      return;
    }
    setState(() {
      _motionOverrides[key] = result;
      _activeMotion[key] = null;
    });
    if (result != kPetMotionAuto) {
      final t = petMotionById(result);
      if (t == null || !t.supports(key)) _toast(s.petNoMotion);
    }
  }

  Widget _staticPortrait(String key) {
    return CompanionPortrait(
      entry: _entry(key),
      style: widget.style,
      mood: CompanionMood.happy,
      width: 140,
      height: 200,
    );
  }

  Widget _petBody(String key, Strings s) {
    final locked = _lockedMotion(key);
    final active = _activeMotion[key];
    final motion = locked ?? active;
    if (motion != null && motion.supports(key)) {
      return PetFramePlayer(
        key: ValueKey<String>('${key}_${motion.id}_${locked != null}'),
        template: motion,
        width: 140,
        height: 200,
        playing: true,
        onOnceFinished: locked == null
            ? () {
                if (mounted) setState(() => _activeMotion[key] = null);
              }
            : null,
        fallback: _staticPortrait(key),
      );
    }
    return _staticPortrait(key);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = widget.strings;
    final keys = _keys();
    final statusKey = _statusKey();
    final variant = (DateTime.now().hour + DateTime.now().day) % 2 + 1;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bounds = constraints.biggest;
          return Stack(
            children: <Widget>[
              // 背景层：透明。左键拖整窗（DragToMoveArea），右键加一只桌宠。
              // 桌宠本身覆盖在上面，会优先消费自己的手势，不会被整窗拖走。
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onSecondaryTapDown: (_) => _addOne(),
                  child: DragToMoveArea(child: const SizedBox.expand()),
                ),
              ),
              for (final key in keys)
                Positioned(
                  left: _placements[key]?.x ?? 0,
                  top: _placements[key]?.y ?? 0,
                  child: _PetActor(
                    name: _name(key, s),
                    line: s.petLine(statusKey, variant),
                    palette: p,
                    body: _petBody(key, s),
                    onPan: (d) => _move(key, d, bounds),
                    onMenu: (pos) => _showPetMenu(key, pos),
                  ),
                ),
              // 右上角小工具条：加一只 / 返回主界面。
              Positioned(
                top: 6,
                right: 6,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _miniButton(
                      icon: Icons.add,
                      tooltip: s.petMenuAdd,
                      onTap: _addOne,
                    ),
                    const SizedBox(width: 5),
                    _miniButton(
                      icon: Icons.open_in_full,
                      tooltip: s.petExit,
                      onTap: widget.onExitPet,
                    ),
                  ],
                ),
              ),
              // 底部提示：动作素材说明（半透明，不抢眼）。
              Positioned(
                bottom: 4,
                left: 8,
                child: Text(
                  s.petDragHint,
                  style: TextStyle(
                    fontSize: 9,
                    color: p.muted.withValues(alpha: 0.8),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _miniButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: p.surface.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: p.line),
          ),
          child: Icon(icon, size: 14, color: p.accent),
        ),
      ),
    );
  }
}

/// 单只桌宠：手势层 + 台词气泡 + 名字。拖动改的是窗口内落点，不是原生窗口。
class _PetActor extends StatelessWidget {
  const _PetActor({
    required this.name,
    required this.line,
    required this.palette,
    required this.body,
    required this.onPan,
    required this.onMenu,
  });

  final String name;
  final String line;
  final AppPalette palette;
  final Widget body;
  final ValueChanged<Offset> onPan;
  final ValueChanged<Offset> onMenu;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanUpdate: (d) => onPan(d.delta),
      onSecondaryTapDown: (d) => onMenu(d.globalPosition),
      child: SizedBox(
        width: 148,
        height: 224,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 140,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: p.surface.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.line),
              ),
              child: Text(
                line,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: p.ink, height: 1.3),
              ),
            ),
            const SizedBox(height: 2),
            body,
            Text(
              name,
              style: TextStyle(
                fontSize: 10,
                color: p.ink,
                shadows: <Shadow>[Shadow(color: p.surface, blurRadius: 4)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
