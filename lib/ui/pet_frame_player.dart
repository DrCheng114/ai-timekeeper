// 问记 v2.8 桌宠帧序列播放器。
//
// 只负责「按帧率切换 AI 视频生成的 PNG」，不生成任何动作、不做骨骼插值。
// pingPong 让首尾姿态接近的片段能柔和循环；gaplessPlayback 避免换帧闪白。

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/pet_motions.dart';

class PetFramePlayer extends StatefulWidget {
  const PetFramePlayer({
    super.key,
    required this.template,
    required this.width,
    required this.height,
    this.playing = true,
    this.onOnceFinished,
    required this.fallback,
  });

  final PetMotionTemplate template;
  final double width;
  final double height;
  final bool playing;

  /// [PetMotionLoop.once] 播完一遍后回调；pingPong 不会触发。
  final VoidCallback? onOnceFinished;
  final Widget fallback;

  @override
  State<PetFramePlayer> createState() => _PetFramePlayerState();
}

class _PetFramePlayerState extends State<PetFramePlayer> {
  Timer? _timer;
  int _step = 0;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    if (widget.playing) _start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 预加载整段帧序列，避免播放第一遍时逐帧解码造成卡顿。
    if (!_precached) {
      _precached = true;
      for (var i = 0; i < widget.template.frameCount; i++) {
        precacheImage(
          AssetImage(widget.template.assetPath(i)),
          context,
        );
      }
    }
  }

  @override
  void didUpdateWidget(covariant PetFramePlayer old) {
    super.didUpdateWidget(old);
    if (old.template.id != widget.template.id) {
      _step = 0;
      _precached = false;
      // 下一帧由 didChangeDependencies/build 之外的帧再预载；这里直接重跑。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _precached) return;
        _precached = true;
        for (var i = 0; i < widget.template.frameCount; i++) {
          precacheImage(AssetImage(widget.template.assetPath(i)), context);
        }
      });
    }
    if (old.playing != widget.playing) {
      if (widget.playing) {
        _start();
      } else {
        _stop();
      }
    }
  }

  void _start() {
    _stop();
    _step = 0;
    _timer = Timer.periodic(widget.template.stepDuration, (_) => _tick());
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  void _tick() {
    if (!mounted || !widget.playing) return;
    final t = widget.template;
    if (t.loop == PetMotionLoop.once) {
      if (_step >= t.frameCount - 1) {
        _stop();
        widget.onOnceFinished?.call();
        return;
      }
      setState(() => _step++);
      return;
    }
    setState(() => _step = (_step + 1) % t.steps);
  }

  /// pingPong：0..n-1 正放，再 n-2..1 倒放，首尾帧不重复。
  int get _frameIndex {
    final t = widget.template;
    final n = t.frameCount;
    if (t.loop == PetMotionLoop.once || n <= 1) {
      return _step.clamp(0, n - 1);
    }
    final steps = t.steps;
    final s = _step % steps;
    return s < n ? s : steps - s;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: Image.asset(
        widget.template.assetPath(_frameIndex),
        width: widget.width,
        height: widget.height,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        // 素材缺失（例如后续模板还没产出）时静默回退到静态立绘，
        // 绝不用代码临时「画」一个动作糊弄过去。
        errorBuilder: (_, _, _) => widget.fallback,
      ),
    );
  }
}
