// 问记 v2.6 AI 娘：内置原创立绘 + 纯代码兜底绘制层。
//
// 默认显示 assets/companions/ 下的原创图片资源（本项目自行生成，不联网、
// 不落盘、不含第三方素材）；CustomPainter 只在资源缺失时兜底。
// 用户可在数据目录 companions/ 放自己的图片覆盖（问记娘除外）。
// 两版形象均为端庄设计：圆领长袖、五官细致，不含任何性化或挑逗设计。

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../services/ai_companions.dart';
import 'app_theme.dart';

/// 一条「由某个 AI 娘说出口」的小贴士。
///
/// 文本仍来自 usage_tips.dart（三语齐全），这里只补上说话者，
/// 不另起一套内容体系。[formatted] 保留旧的 `[名字] 正文` 形态，
/// 让「全部贴士」面板、提醒兜底等老代码无需改动。
@immutable
class SpokenTip {
  const SpokenTip({
    required this.appKey,
    required this.speakerName,
    required this.text,
    this.lang = '',
  });

  /// 'generic' 或未知名单一律由问记娘代念。
  final String appKey;
  final String speakerName;
  final String text;

  /// 生成这条贴士时的界面语言。语言切换后若仍残留旧语言文本，显示层据此校正。
  final String lang;

  String get formatted => '[$speakerName] $text';

  static const SpokenTip empty = SpokenTip(
    appKey: 'generic',
    speakerName: '',
    text: '',
  );

  SpokenTip withText(String value) => SpokenTip(
        appKey: appKey,
        speakerName: speakerName,
        text: value,
        lang: lang,
      );

  SpokenTip withLang(String value) => SpokenTip(
        appKey: appKey,
        speakerName: speakerName,
        text: text,
        lang: value,
      );
}

/// 画一个原创 Q 版 / 正常比例的拟人角色。
///
/// 同一套骨架靠 [CompanionSpec] 换发色、瞳色、服装、发型与头饰来区分角色；
/// [bond] 升级头饰与环绕光点，[mood] 改眉眼嘴，[t] 是 0~1 的呼吸相位。
class CompanionPainter extends CustomPainter {
  const CompanionPainter({
    required this.spec,
    required this.style,
    required this.mood,
    required this.bond,
    required this.t,
    this.decorations = true,
  });

  final CompanionSpec spec;
  final CompanionArtStyle style;
  final CompanionMood mood;
  final int bond;
  final double t;
  final bool decorations;

  static const Color _skin = Color(0xFFFFE6D8);
  static const Color _skinShade = Color(0xFFF3C9B8);
  static const Color _blush = Color(0xFFFF9FB4);
  static const Color _eyeDark = Color(0xFF2C2440);
  static const Color _white = Color(0xFFFFFFFF);

  @override
  void paint(Canvas canvas, Size size) {
    final bool chibi = style == CompanionArtStyle.chibi;
    final double w = size.width;
    final double h = size.height;
    final double cx = w / 2;

    final double headW = chibi ? w * 0.62 : w * 0.335;
    final double headH = chibi ? headW * 0.94 : headW * 1.16;
    final double headCy = chibi ? h * 0.40 : h * 0.265;
    final double bob = math.sin(t * math.pi * 2) * (chibi ? 1.6 : 1.0);

    canvas.save();
    canvas.translate(0, bob);

    _paintAura(canvas, cx, headCy, headW, headH, chibi);
    if (decorations) _paintBondSparks(canvas, cx, headCy, headW, headH);
    _paintBackHair(canvas, cx, headCy, headW, headH, chibi);
    _paintBody(canvas, cx, headCy, headW, headH, w, h, chibi);
    _paintNeck(canvas, cx, headCy, headW, headH, chibi);
    _paintFace(canvas, cx, headCy, headW, headH, chibi);
    _paintFrontHair(canvas, cx, headCy, headW, headH, chibi);
    _paintAccessory(canvas, cx, headCy, headW, headH, chibi);
    _paintBrows(canvas, cx, headCy, headW, headH, chibi);
    _paintEyes(canvas, cx, headCy, headW, headH, chibi);
    _paintBlush(canvas, cx, headCy, headW, headH, chibi);
    _paintMouth(canvas, cx, headCy, headW, headH, chibi);

    canvas.restore();
  }

  Paint _fill(int color) => Paint()
    ..color = Color(color)
    ..style = PaintingStyle.fill
    ..isAntiAlias = true;

  Paint _stroke(int color, double width) => Paint()
    ..color = Color(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  void _paintAura(Canvas c, double cx, double cy, double hw, double hh,
      bool chibi) {
    if (!decorations) return;
    final radius = hw * (chibi ? 1.05 : 1.25) * (1 + 0.03 * math.sin(t * math.pi * 2));
    final paint = Paint()
      ..shader = ui.Gradient.radial(
        Offset(cx, cy),
        radius,
        <Color>[
          Color(spec.trim).withValues(alpha: 0.18),
          Color(spec.trim).withValues(alpha: 0.0),
        ],
        <double>[0.0, 1.0],
      );
    c.drawCircle(Offset(cx, cy), radius, paint);
  }

  void _paintBondSparks(Canvas c, double cx, double cy, double hw, double hh) {
    final count = (bond - 1).clamp(0, 4);
    if (count == 0) return;
    final radius = hw * 0.78;
    for (var i = 0; i < count; i++) {
      final angle = t * math.pi * 2 + i * math.pi * 2 / count - math.pi / 2;
      final ox = cx + math.cos(angle) * radius;
      final oy = cy + math.sin(angle) * radius * 0.72;
      final r = 2.2 + 0.9 * math.sin(t * math.pi * 2 + i);
      _spark(c, Offset(ox, oy), r, _fill(0xFFFFE9A8));
    }
  }

  void _spark(Canvas c, Offset o, double r, Paint paint) {
    final path = Path()
      ..moveTo(o.dx, o.dy - r * 2)
      ..quadraticBezierTo(o.dx + r * 0.35, o.dy - r * 0.35, o.dx + r * 2,
          o.dy)
      ..quadraticBezierTo(o.dx + r * 0.35, o.dy + r * 0.35, o.dx,
          o.dy + r * 2)
      ..quadraticBezierTo(o.dx - r * 0.35, o.dy + r * 0.35, o.dx - r * 2,
          o.dy)
      ..quadraticBezierTo(o.dx - r * 0.35, o.dy - r * 0.35, o.dx,
          o.dy - r * 2)
      ..close();
    c.drawPath(path, paint);
  }

  void _paintBackHair(Canvas c, double cx, double cy, double hw, double hh,
      bool chibi) {
    final rect = Rect.fromCenter(
      center: Offset(cx, cy + hh * 0.12),
      width: hw * (chibi ? 1.18 : 1.14),
      height: hh * (chibi ? 1.22 : 1.34),
    );
    final path = Path()
      ..moveTo(rect.left, cy + hh * 0.02)
      ..quadraticBezierTo(rect.left - hw * 0.06, cy - hh * 0.55, cx,
          cy - hh * 0.58)
      ..quadraticBezierTo(rect.right + hw * 0.06, cy - hh * 0.55, rect.right,
          cy + hh * 0.02)
      ..lineTo(rect.right + hw * 0.02, rect.bottom)
      ..quadraticBezierTo(cx, rect.bottom + hh * 0.10, rect.left - hw * 0.02,
          rect.bottom)
      ..close();
    c.drawPath(path, _fill(spec.hairShade));

    if (spec.hairStyle == CompanionHair.twinTails) {
      for (final side in <double>[-1, 1]) {
        final tail = Rect.fromCenter(
          center: Offset(cx + side * hw * 0.68, cy + hh * 0.30),
          width: hw * 0.34,
          height: hh * (chibi ? 0.78 : 0.95),
        );
        c.drawOval(tail, _fill(spec.hairShade));
        c.drawOval(
          tail.deflate(3),
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(tail.left, tail.top),
              Offset(tail.right, tail.bottom),
              <Color>[Color(spec.hair), Color(spec.hairShade)],
            ),
        );
        // 发圈
        c.drawCircle(
          Offset(cx + side * hw * 0.60, cy - hh * 0.12),
          hw * 0.065,
          _fill(spec.trim),
        );
      }
    }
  }

  void _paintBody(Canvas c, double cx, double cy, double hw, double hh,
      double w, double h, bool chibi) {
    final top = cy + hh * 0.42;
    final shoulder = chibi ? hw * 0.42 : w * 0.29;
    final hem = chibi ? hw * 0.54 : w * 0.34;
    final bottom = h + 12;

    final path = Path()
      ..moveTo(cx - shoulder, top + hh * 0.10)
      ..quadraticBezierTo(cx - shoulder * 1.06, top, cx - hw * 0.20, top)
      ..lineTo(cx + hw * 0.20, top)
      ..quadraticBezierTo(cx + shoulder * 1.06, top, cx + shoulder,
          top + hh * 0.10)
      ..lineTo(cx + hem, bottom)
      ..lineTo(cx - hem, bottom)
      ..close();

    final bodyPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(cx - hem, top),
        Offset(cx + hem, bottom),
        <Color>[Color(spec.outfit), Color(spec.outfitShade)],
      );
    c.drawPath(path, bodyPaint);
    c.drawPath(path, _stroke(spec.trim, chibi ? 2.0 : 2.4));

    // 领口：小 V 形，沿用 trim 色，衣服覆盖到腰部，不做任何暴露设计。
    final collar = Path()
      ..moveTo(cx - hw * 0.20, top + 1)
      ..quadraticBezierTo(cx, top + hh * (chibi ? 0.17 : 0.10),
          cx + hw * 0.20, top + 1);
    c.drawPath(collar, _stroke(spec.trim, chibi ? 2.6 : 3.0));

    // 胸前小徽记：各 AI 模型特点的抽象象征（双子星、鲸鱼浪、云纹…），
    // 是原创几何图形，不是任何厂商 logo。
    _paintMotif(
      c,
      Offset(cx, top + hh * (chibi ? 0.34 : 0.26)),
      chibi ? 7.5 : 8.5,
    );

    if (!chibi) {
      // 正常比例版补一条肩线，让半身立绘更有结构。
      c.drawLine(
        Offset(cx - shoulder, top + hh * 0.12),
        Offset(cx - shoulder * 0.55, top + hh * 0.02),
        _stroke(spec.trim, 1.6),
      );
      c.drawLine(
        Offset(cx + shoulder, top + hh * 0.12),
        Offset(cx + shoulder * 0.55, top + hh * 0.02),
        _stroke(spec.trim, 1.6),
      );
    }
  }

  /// 胸前小点缀。全部是几何抽象图形，只借「模型特点」的意象，不复制 logo。
  void _paintMotif(Canvas c, Offset o, double r) {
    final fill = _fill(spec.hairShade);
    final light = _fill(0xFFFFE9A8);
    final line = _stroke(spec.hairShade, 1.3);
    c.save();
    c.translate(o.dx, o.dy);
    switch (spec.motif) {
      case CompanionMotif.star:
        _spark(c, Offset.zero, r * 0.48, light);
      case CompanionMotif.bubble:
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: Offset(0, -r * 0.15),
                width: r * 1.75,
                height: r * 1.2),
            Radius.circular(r * 0.36),
          ),
          fill,
        );
        c.drawPath(
          Path()
            ..moveTo(-r * 0.35, r * 0.30)
            ..lineTo(-r * 0.55, r * 0.72)
            ..lineTo(0, r * 0.36)
            ..close(),
          fill,
        );
        c.drawCircle(Offset(-r * 0.28, -r * 0.15), r * 0.10, light);
        c.drawCircle(Offset(0, -r * 0.15), r * 0.10, light);
        c.drawCircle(Offset(r * 0.28, -r * 0.15), r * 0.10, light);
      case CompanionMotif.book:
        c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: Offset(-r * 0.38, 0),
                  width: r * 0.72,
                  height: r * 1.25),
              const Radius.circular(2)),
          fill,
        );
        c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: Offset(r * 0.38, 0),
                  width: r * 0.72,
                  height: r * 1.25),
              const Radius.circular(2)),
          fill,
        );
        c.drawLine(Offset(0, -r * 0.6), Offset(0, r * 0.6), light);
      case CompanionMotif.twinStar:
        _spark(c, Offset(-r * 0.42, -r * 0.20), r * 0.30, fill);
        _spark(c, Offset(r * 0.42, r * 0.20), r * 0.34, light);
      case CompanionMotif.wave:
        for (var i = 0; i < 2; i++) {
          final y = (i - 0.5) * r * 0.62;
          c.drawPath(
            Path()
              ..moveTo(-r * 0.85, y)
              ..quadraticBezierTo(-r * 0.42, y - r * 0.42, 0, y)
              ..quadraticBezierTo(r * 0.42, y + r * 0.42, r * 0.85, y),
            i == 0 ? fill : line,
          );
        }
      case CompanionMotif.bean:
        c.drawOval(
          Rect.fromCenter(
              center: Offset.zero, width: r * 1.25, height: r * 1.65),
          fill,
        );
        c.drawPath(
          Path()
            ..moveTo(-r * 0.18, -r * 0.55)
            ..quadraticBezierTo(r * 0.30, 0, -r * 0.12, r * 0.6),
          light,
        );
      case CompanionMotif.moon:
        c.drawCircle(Offset(-r * 0.14, 0), r * 0.72, fill);
        c.drawCircle(Offset(r * 0.32, -r * 0.20), r * 0.62,
            _fill(spec.outfit));
      case CompanionMotif.cloud:
        c.drawCircle(Offset(-r * 0.42, r * 0.10), r * 0.40, fill);
        c.drawCircle(Offset(0, -r * 0.20), r * 0.55, fill);
        c.drawCircle(Offset(r * 0.46, r * 0.10), r * 0.40, fill);
        c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: Offset(0, r * 0.30),
                  width: r * 1.75,
                  height: r * 0.42),
              Radius.circular(r * 0.20)),
          fill,
        );
      case CompanionMotif.coin:
        c.drawCircle(Offset.zero, r * 0.78, fill);
        c.drawCircle(Offset.zero, r * 0.54, _fill(spec.outfit));
        c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: Offset.zero, width: r * 0.48, height: r * 0.48),
              const Radius.circular(2)),
          fill,
        );
      case CompanionMotif.ink:
        c.drawPath(
          Path()
            ..moveTo(-r * 0.85, r * 0.20)
            ..quadraticBezierTo(-r * 0.30, -r * 0.55, r * 0.10, r * 0.10)
            ..quadraticBezierTo(r * 0.45, r * 0.55, r * 0.85, -r * 0.10),
          fill,
        );
        c.drawCircle(Offset(r * 0.60, -r * 0.48), r * 0.14, light);
      case CompanionMotif.crystal:
        final hex = Path()
          ..moveTo(0, -r * 0.82)
          ..lineTo(r * 0.70, -r * 0.40)
          ..lineTo(r * 0.70, r * 0.40)
          ..lineTo(0, r * 0.82)
          ..lineTo(-r * 0.70, r * 0.40)
          ..lineTo(-r * 0.70, -r * 0.40)
          ..close();
        c.drawPath(hex, fill);
        c.drawLine(Offset(0, -r * 0.82), Offset(0, r * 0.82), light);
        c.drawLine(Offset(-r * 0.70, -r * 0.40), Offset(r * 0.70, r * 0.40), light);
      case CompanionMotif.tower:
        c.drawPath(
          Path()
            ..moveTo(-r * 0.62, r * 0.72)
            ..lineTo(-r * 0.42, -r * 0.72)
            ..lineTo(r * 0.42, -r * 0.72)
            ..lineTo(r * 0.62, r * 0.72)
            ..close(),
          fill,
        );
        for (final y in <double>[-0.30, 0.10, 0.48]) {
          c.drawLine(Offset(-r * 0.55, r * y), Offset(r * 0.55, r * y), light);
        }
      case CompanionMotif.arrow:
        c.drawPath(
          Path()
            ..moveTo(0, -r * 0.82)
            ..lineTo(r * 0.62, -r * 0.10)
            ..lineTo(r * 0.24, -r * 0.10)
            ..lineTo(r * 0.24, r * 0.78)
            ..lineTo(-r * 0.24, r * 0.78)
            ..lineTo(-r * 0.24, -r * 0.10)
            ..lineTo(-r * 0.62, -r * 0.10)
            ..close(),
          fill,
        );
      case CompanionMotif.shell:
        for (var i = 0; i < 3; i++) {
          final rr = r * (0.30 + i * 0.24);
          c.drawArc(
            Rect.fromCircle(center: Offset.zero, radius: rr),
            math.pi * 0.15,
            math.pi * 1.45,
            false,
            i == 0 ? fill : line,
          );
        }
      case CompanionMotif.cherry:
        c.drawCircle(Offset(-r * 0.34, r * 0.30), r * 0.38, fill);
        c.drawCircle(Offset(r * 0.34, r * 0.34), r * 0.36, fill);
        c.drawPath(
          Path()
            ..moveTo(-r * 0.30, r * 0.02)
            ..quadraticBezierTo(0, -r * 0.75, r * 0.32, r * 0.02),
          line,
        );
        c.drawLine(Offset(0, -r * 0.50), Offset(r * 0.18, -r * 0.82), line);
      case CompanionMotif.chatBox:
        c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: Offset(0, -r * 0.10),
                  width: r * 1.75,
                  height: r * 1.15),
              Radius.circular(r * 0.28)),
          fill,
        );
        c.drawPath(
          Path()
            ..moveTo(-r * 0.28, r * 0.42)
            ..lineTo(-r * 0.48, r * 0.76)
            ..lineTo(r * 0.02, r * 0.44)
            ..close(),
          fill,
        );
        for (final x in <double>[-0.42, 0, 0.42]) {
          c.drawCircle(Offset(r * x, -r * 0.10), r * 0.09, light);
        }
      case CompanionMotif.chip:
        c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: Offset.zero, width: r * 1.15, height: r * 1.15),
              const Radius.circular(3)),
          fill,
        );
        c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: Offset.zero, width: r * 0.55, height: r * 0.55),
              const Radius.circular(2)),
          light,
        );
        for (final side in <double>[-1, 1]) {
          for (final k in <double>[-0.35, 0, 0.35]) {
            c.drawLine(
              Offset(side * r * 0.58, r * k),
              Offset(side * r * 0.85, r * k),
              line,
            );
            c.drawLine(
              Offset(r * k, side * r * 0.58),
              Offset(r * k, side * r * 0.85),
              line,
            );
          }
        }
      case CompanionMotif.llama:
        c.drawOval(
          Rect.fromCenter(
              center: Offset(0, r * 0.20), width: r * 1.05, height: r * 1.25),
          fill,
        );
        c.drawPath(
          Path()
            ..moveTo(-r * 0.42, -r * 0.28)
            ..lineTo(-r * 0.32, -r * 0.90)
            ..lineTo(-r * 0.08, -r * 0.36)
            ..close(),
          fill,
        );
        c.drawPath(
          Path()
            ..moveTo(r * 0.42, -r * 0.28)
            ..lineTo(r * 0.32, -r * 0.90)
            ..lineTo(r * 0.08, -r * 0.36)
            ..close(),
          fill,
        );
      case CompanionMotif.leaf:
        c.drawPath(
          Path()
            ..moveTo(-r * 0.65, r * 0.65)
            ..quadraticBezierTo(-r * 0.75, -r * 0.55, r * 0.72, -r * 0.72)
            ..quadraticBezierTo(r * 0.55, r * 0.70, -r * 0.65, r * 0.65)
            ..close(),
          fill,
        );
        c.drawLine(
            Offset(-r * 0.55, r * 0.55), Offset(r * 0.55, -r * 0.55), light);
      case CompanionMotif.bolt:
        c.drawPath(
          Path()
            ..moveTo(r * 0.18, -r * 0.85)
            ..lineTo(-r * 0.48, r * 0.10)
            ..lineTo(-r * 0.04, r * 0.10)
            ..lineTo(-r * 0.20, r * 0.85)
            ..lineTo(r * 0.52, -r * 0.16)
            ..lineTo(r * 0.06, -r * 0.16)
            ..close(),
          fill,
        );
      case CompanionMotif.gear:
        c.drawCircle(Offset.zero, r * 0.55, fill);
        c.drawCircle(Offset.zero, r * 0.26, _fill(spec.outfit));
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          c.save();
          c.rotate(a);
          c.drawRect(
            Rect.fromCenter(
                center: Offset(0, -r * 0.70),
                width: r * 0.26,
                height: r * 0.32),
            fill,
          );
          c.restore();
        }
    }
    c.restore();
  }

  void _paintNeck(Canvas c, double cx, double cy, double hw, double hh,
      bool chibi) {
    final rect = Rect.fromCenter(
      center: Offset(cx, cy + hh * 0.46),
      width: hw * (chibi ? 0.20 : 0.17),
      height: hh * 0.20,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      _fill(_skinShade.toARGB32()),
    );
  }

  void _paintFace(Canvas c, double cx, double cy, double hw, double hh,
      bool chibi) {
    final rect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: hw,
      height: hh,
    );
    final paint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(cx, rect.top),
        Offset(cx, rect.bottom),
        <Color>[_skin, _skinShade],
      );
    c.drawOval(rect, paint);
    // 下巴略收，Q 版更圆、正常比例更尖一点。
    c.drawOval(rect, _stroke(0x22B08A80, 1.0));

    if (!chibi) {
      for (final side in <double>[-1, 1]) {
        c.drawOval(
          Rect.fromCenter(
            center: Offset(cx + side * hw * 0.50, cy + hh * 0.04),
            width: hw * 0.075,
            height: hh * 0.10,
          ),
          _fill(_skinShade.toARGB32()),
        );
      }
    }
  }

  void _paintFrontHair(Canvas c, double cx, double cy, double hw, double hh,
      bool chibi) {
    final hairPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(cx, cy - hh * 0.55),
        Offset(cx, cy + hh * 0.10),
        <Color>[Color(spec.hair), Color(spec.hairShade)],
      );

    // 头顶「帽子」：弧顶 + 下缘刘海。不同发型换下缘曲线。
    final top = cy - hh * 0.56;
    final brim = cy - hh * 0.10;
    final path = Path()
      ..moveTo(cx - hw * 0.50, brim + hh * 0.06)
      ..quadraticBezierTo(cx - hw * 0.56, top, cx, top)
      ..quadraticBezierTo(cx + hw * 0.56, top, cx + hw * 0.50,
          brim + hh * 0.06);

    switch (spec.hairStyle) {
      case CompanionHair.straight:
        path
          ..quadraticBezierTo(cx + hw * 0.30, brim + hh * 0.16,
              cx + hw * 0.10, brim + hh * 0.10)
          ..quadraticBezierTo(cx, brim + hh * 0.20, cx - hw * 0.10,
              brim + hh * 0.10)
          ..quadraticBezierTo(cx - hw * 0.30, brim + hh * 0.16,
              cx - hw * 0.50, brim + hh * 0.06);
      case CompanionHair.bob:
        path
          ..quadraticBezierTo(cx + hw * 0.34, brim + hh * 0.20,
              cx + hw * 0.28, brim + hh * 0.30)
          ..lineTo(cx - hw * 0.16, brim + hh * 0.16)
          ..lineTo(cx - hw * 0.50, brim + hh * 0.06);
      case CompanionHair.short:
      case CompanionHair.twinTails:
        path
          ..quadraticBezierTo(cx + hw * 0.28, brim + hh * 0.22,
              cx + hw * 0.14, brim + hh * 0.06)
          ..quadraticBezierTo(cx + hw * 0.04, brim + hh * 0.20,
              cx - hw * 0.10, brim + hh * 0.12)
          ..quadraticBezierTo(cx - hw * 0.30, brim + hh * 0.20,
              cx - hw * 0.50, brim + hh * 0.06);
      case CompanionHair.bun:
        path
          ..lineTo(cx + hw * 0.18, brim + hh * 0.10)
          ..quadraticBezierTo(cx, brim + hh * 0.02, cx - hw * 0.18,
              brim + hh * 0.10)
          ..lineTo(cx - hw * 0.50, brim + hh * 0.06);
      case CompanionHair.wavy:
        path
          ..quadraticBezierTo(cx + hw * 0.42, brim + hh * 0.22,
              cx + hw * 0.26, brim + hh * 0.10)
          ..quadraticBezierTo(cx + hw * 0.14, brim + hh * 0.24,
              cx + hw * 0.02, brim + hh * 0.12)
          ..quadraticBezierTo(cx - hw * 0.14, brim + hh * 0.24,
              cx - hw * 0.28, brim + hh * 0.10)
          ..quadraticBezierTo(cx - hw * 0.42, brim + hh * 0.20,
              cx - hw * 0.50, brim + hh * 0.06);
    }
    path.close();
    c.drawPath(path, hairPaint);

    // 两侧鬓发：垂到脸颊，让轮廓不空。
    for (final side in <double>[-1, 1]) {
      final sidePath = Path()
        ..moveTo(cx + side * hw * 0.48, brim)
        ..quadraticBezierTo(
          cx + side * hw * 0.56,
          cy + hh * 0.16,
          cx + side * hw * 0.44,
          cy + hh * (spec.hairStyle == CompanionHair.bob ? 0.30 : 0.40),
        )
        ..quadraticBezierTo(
          cx + side * hw * 0.40,
          cy + hh * 0.18,
          cx + side * hw * 0.40,
          brim + hh * 0.02,
        )
        ..close();
      c.drawPath(sidePath, hairPaint);
    }

    if (spec.hairStyle == CompanionHair.bun) {
      c.drawCircle(
        Offset(cx, top - hh * 0.06),
        hw * 0.16,
        _fill(spec.hair),
      );
      c.drawCircle(
        Offset(cx, top - hh * 0.06),
        hw * 0.16,
        _stroke(spec.hairShade, 1.4),
      );
    }

    // 发丝高光
    c.drawPath(
      Path()
        ..moveTo(cx - hw * 0.24, cy - hh * 0.44)
        ..quadraticBezierTo(cx - hw * 0.06, cy - hh * 0.52,
            cx + hw * 0.10, cy - hh * 0.40),
      _stroke(0x55FFFFFF, chibi ? 2.0 : 1.6),
    );
  }

  void _paintAccessory(Canvas c, double cx, double cy, double hw, double hh,
      bool chibi) {
    final acc = spec.accessoryFor(bond);
    final ax = cx + hw * 0.36;
    final ay = cy - hh * 0.40;
    final trim = _fill(spec.trim);

    switch (acc) {
      case CompanionAccessory.clip:
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: Offset(ax, ay), width: hw * 0.16, height: hh * 0.055),
            const Radius.circular(3),
          ),
          trim,
        );
        c.drawCircle(Offset(ax + hw * 0.06, ay), 2.0, _fill(0xFFFFE9A8));
      case CompanionAccessory.bow:
        for (final side in <double>[-1, 1]) {
          final p = Path()
            ..moveTo(ax, ay)
            ..lineTo(ax + side * hw * 0.18, ay - hh * 0.08)
            ..lineTo(ax + side * hw * 0.18, ay + hh * 0.08)
            ..close();
          c.drawPath(p, trim);
        }
        c.drawCircle(Offset(ax, ay), hw * 0.045, _fill(0xFFFFE9A8));
      case CompanionAccessory.star:
        _spark(c, Offset(ax, ay), hw * 0.055, _fill(0xFFFFE08A));
      case CompanionAccessory.crown:
        final p = Path()
          ..moveTo(cx - hw * 0.20, cy - hh * 0.52)
          ..lineTo(cx - hw * 0.16, cy - hh * 0.66)
          ..lineTo(cx - hw * 0.06, cy - hh * 0.56)
          ..lineTo(cx, cy - hh * 0.70)
          ..lineTo(cx + hw * 0.06, cy - hh * 0.56)
          ..lineTo(cx + hw * 0.16, cy - hh * 0.66)
          ..lineTo(cx + hw * 0.20, cy - hh * 0.52)
          ..close();
        c.drawPath(p, _fill(0xFFFFD66B));
        c.drawPath(p, _stroke(0xFFE0A83A, 1.2));
      case CompanionAccessory.headphones:
        c.drawArc(
          Rect.fromCenter(
              center: Offset(cx, cy - hh * 0.06),
              width: hw * 1.10,
              height: hh * 1.05),
          math.pi * 1.08,
          math.pi * 0.84,
          false,
          _stroke(spec.trim, chibi ? 3.4 : 3.0),
        );
        for (final side in <double>[-1, 1]) {
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(cx + side * hw * 0.53, cy),
                width: hw * 0.10,
                height: hh * 0.18,
              ),
              const Radius.circular(5),
            ),
            trim,
          );
        }
      case CompanionAccessory.glasses:
        for (final side in <double>[-1, 1]) {
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(cx + side * hw * 0.22, cy + hh * 0.02),
                width: hw * 0.30,
                height: hh * (chibi ? 0.17 : 0.11),
              ),
              const Radius.circular(6),
            ),
            _stroke(spec.trim, chibi ? 1.8 : 1.6),
          );
        }
        c.drawLine(
          Offset(cx - hw * 0.07, cy + hh * 0.02),
          Offset(cx + hw * 0.07, cy + hh * 0.02),
          _stroke(spec.trim, 1.6),
        );
      case CompanionAccessory.ahoge:
        c.drawPath(
          Path()
            ..moveTo(cx, cy - hh * 0.56)
            ..quadraticBezierTo(cx + hw * 0.10, cy - hh * 0.76,
                cx - hw * 0.04, cy - hh * 0.82),
          _stroke(spec.hair, chibi ? 3.0 : 2.4),
        );
      case CompanionAccessory.none:
        break;
    }
  }

  void _paintBrows(Canvas c, double cx, double cy, double hw, double hh,
      bool chibi) {
    final y = cy - hh * (chibi ? 0.14 : 0.10);
    final spread = hw * (chibi ? 0.22 : 0.20);
    final len = hw * 0.13;
    final paint = _stroke(spec.hairShade, chibi ? 2.0 : 1.6);
    for (final side in <double>[-1, 1]) {
      final x = cx + side * spread;
      final lift = switch (mood) {
        CompanionMood.worried => side * hh * 0.035,
        CompanionMood.jealous => -side * hh * 0.030,
        CompanionMood.proud => -hh * 0.018,
        _ => 0.0,
      };
      c.drawLine(
        Offset(x - len / 2, y + lift),
        Offset(x + len / 2, y - lift * 0.4),
        paint,
      );
    }
  }

  void _paintEyes(Canvas c, double cx, double cy, double hw, double hh,
      bool chibi) {
    final eyeY = cy + hh * (chibi ? 0.06 : 0.045);
    final spread = hw * (chibi ? 0.23 : 0.21);
    final eyeW = hw * (chibi ? 0.21 : 0.20);
    final eyeH = hh * (chibi ? 0.20 : 0.105);
    final halfClosed = mood == CompanionMood.sleepy ||
        mood == CompanionMood.jealous;

    for (final side in <double>[-1, 1]) {
      final ex = cx + side * spread;
      if (halfClosed) {
        // 半闭：一条柔和的弧线 + 下方睫毛，避免画成「闭眼睡觉」。
        c.drawPath(
          Path()
            ..moveTo(ex - eyeW / 2, eyeY + eyeH * 0.10)
            ..quadraticBezierTo(ex, eyeY - eyeH * 0.30,
                ex + eyeW / 2, eyeY + eyeH * 0.10),
          _stroke(_eyeDark.toARGB32(), chibi ? 2.6 : 2.2),
        );
        c.drawLine(
          Offset(ex - eyeW / 2, eyeY - eyeH * 0.06),
          Offset(ex + eyeW / 2, eyeY - eyeH * 0.06),
          _stroke(spec.hairShade, 1.4),
        );
        continue;
      }

      final rect = Rect.fromCenter(
        center: Offset(ex, eyeY),
        width: eyeW,
        height: eyeH,
      );
      c.drawOval(rect, _fill(_white.toARGB32()));

      final iris = Rect.fromCenter(
        center: Offset(ex, eyeY + eyeH * 0.06),
        width: eyeW * 0.72,
        height: eyeH * 0.86,
      );
      c.drawOval(
        iris,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(ex, iris.top),
            Offset(ex, iris.bottom),
            <Color>[Color(spec.eye), Color(spec.hairShade)],
          ),
      );
      c.drawOval(
        Rect.fromCenter(
          center: Offset(ex, eyeY + eyeH * 0.10),
          width: eyeW * 0.30,
          height: eyeH * 0.48,
        ),
        _fill(_eyeDark.toARGB32()),
      );
      // 高光：得意时多一颗星星。
      c.drawCircle(
        Offset(ex - eyeW * 0.18, eyeY - eyeH * 0.22),
        eyeW * 0.13,
        _fill(_white.toARGB32()),
      );
      c.drawCircle(
        Offset(ex + eyeW * 0.20, eyeY + eyeH * 0.16),
        eyeW * 0.07,
        _fill(0xCCFFFFFF),
      );
      if (mood == CompanionMood.proud) {
        _spark(c, Offset(ex + eyeW * 0.26, eyeY - eyeH * 0.30),
            eyeW * 0.055, _fill(0xFFFFE08A));
      }
      // 上睫毛
      c.drawPath(
        Path()
          ..moveTo(ex - eyeW / 2, eyeY - eyeH * 0.34)
          ..quadraticBezierTo(ex, eyeY - eyeH * 0.62,
              ex + eyeW / 2, eyeY - eyeH * 0.34),
        _stroke(spec.hairShade, chibi ? 2.6 : 2.0),
      );
    }
  }

  void _paintBlush(Canvas c, double cx, double cy, double hw, double hh,
      bool chibi) {
    final strong = mood == CompanionMood.shy ||
        mood == CompanionMood.happy ||
        mood == CompanionMood.jealous;
    final alpha = strong ? 0.42 : 0.22;
    for (final side in <double>[-1, 1]) {
      c.drawOval(
        Rect.fromCenter(
          center: Offset(cx + side * hw * 0.34, cy + hh * 0.22),
          width: hw * (chibi ? 0.17 : 0.14),
          height: hh * (chibi ? 0.075 : 0.045),
        ),
        _fill(_blush.withValues(alpha: alpha).toARGB32()),
      );
    }
  }

  void _paintMouth(Canvas c, double cx, double cy, double hw, double hh,
      bool chibi) {
    final y = cy + hh * (chibi ? 0.30 : 0.28);
    final w = hw * (chibi ? 0.10 : 0.075);
    final paint = _stroke(0xFFB4576B, chibi ? 2.0 : 1.6);
    switch (mood) {
      case CompanionMood.happy:
      case CompanionMood.proud:
        c.drawPath(
          Path()
            ..moveTo(cx - w, y - 1)
            ..quadraticBezierTo(cx, y + w * 0.9, cx + w, y - 1),
          paint,
        );
      case CompanionMood.jealous:
        c.drawPath(
          Path()
            ..moveTo(cx - w, y + 1)
            ..quadraticBezierTo(cx, y - w * 0.7, cx + w, y + 1),
          paint,
        );
      case CompanionMood.worried:
        c.drawPath(
          Path()
            ..moveTo(cx - w, y)
            ..quadraticBezierTo(cx - w * 0.4, y - w * 0.5, cx, y)
            ..quadraticBezierTo(cx + w * 0.4, y + w * 0.5, cx + w, y),
          paint,
        );
      case CompanionMood.shy:
      case CompanionMood.sleepy:
        c.drawOval(
          Rect.fromCenter(center: Offset(cx, y), width: w * 0.7, height: w * 0.8),
          _fill(0xFFB4576B),
        );
      case CompanionMood.neutral:
        c.drawLine(Offset(cx - w * 0.5, y), Offset(cx + w * 0.5, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CompanionPainter old) =>
      old.spec.id != spec.id ||
      old.style != style ||
      old.mood != mood ||
      old.bond != bond ||
      old.decorations != decorations ||
      old.t != t;
}

/// 带轻微呼吸动画的角色立绘；[imagePath] 非空时显示用户本机自定义图片。
class CompanionPortrait extends StatefulWidget {
  const CompanionPortrait({
    super.key,
    required this.entry,
    required this.style,
    required this.mood,
    this.imagePath,
    this.width = 104,
    this.height = 150,
    this.animate = true,
  });

  final CompanionRosterEntry entry;
  final CompanionArtStyle style;
  final CompanionMood mood;
  final String? imagePath;
  final double width;
  final double height;
  final bool animate;

  @override
  State<CompanionPortrait> createState() => _CompanionPortraitState();
}

class _CompanionPortraitState extends State<CompanionPortrait>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2600),
      )..repeat();
    }
  }

  @override
  void didUpdateWidget(covariant CompanionPortrait old) {
    super.didUpdateWidget(old);
    if (old.animate != widget.animate) {
      _controller?.dispose();
      _controller = widget.animate
          ? (AnimationController(
              vsync: this,
              duration: const Duration(milliseconds: 2600),
            )..repeat())
          : null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  /// 资源缺失时才回落到的纯代码形象。
  Widget _fallbackPaint() => RepaintBoundary(
        child: CustomPaint(
          painter: CompanionPainter(
            spec: widget.entry.spec,
            style: widget.style,
            mood: widget.mood,
            bond: widget.entry.bond,
            t: 0,
          ),
          size: Size(widget.width, widget.height),
        ),
      );

  Widget _builtIn(double t) {
    // 图片版保留极轻微的呼吸感，避免立绘显得死板。
    final scale = 1.0 + 0.012 * math.sin(t * math.pi * 2);
    return RepaintBoundary(
      child: Transform.scale(
        scale: scale,
        child: Image.asset(
          companionAssetFor(widget.entry.spec, widget.style),
          width: widget.width,
          height: widget.height,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => _fallbackPaint(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.imagePath;
    if (path != null) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.file(
            File(path),
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => _builtIn(0),
          ),
        ),
      );
    }
    final controller = _controller;
    if (controller == null) return _builtIn(0);
    return AnimatedBuilder(
      animation: controller,
      builder: (_, _) => _builtIn(controller.value),
    );
  }
}

/// 角色列表里的小头像：同一套绘制、无动画、可显示选中态。
class CompanionAvatar extends StatelessWidget {
  const CompanionAvatar({
    super.key,
    required this.entry,
    required this.style,
    required this.mood,
    required this.selected,
    required this.onTap,
    this.imagePath,
    this.size = 40,
  });

  final CompanionRosterEntry entry;
  final CompanionArtStyle style;
  final CompanionMood mood;
  final bool selected;
  final VoidCallback onTap;
  final String? imagePath;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: Tooltip(
        message: entry.displayName,
        child: Container(
          width: size,
          height: size + 6,
          margin: const EdgeInsets.only(right: 6),
          decoration: BoxDecoration(
            color: selected
                ? p.accent.withValues(alpha: 0.18)
                : p.surface,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? p.accent : p.line,
              width: selected ? 1.8 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: imagePath != null
              ? Image.file(
                  File(imagePath!),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.low,
                  errorBuilder: (_, _, _) => _paint(),
                )
              : _paint(),
        ),
      ),
    );
  }

  Widget _paint() => RepaintBoundary(
        child: Image.asset(
          companionAssetFor(entry.spec, style),
          width: size,
          height: size + 6,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          filterQuality: FilterQuality.low,
          errorBuilder: (_, _, _) => CustomPaint(
            painter: CompanionPainter(
              spec: entry.spec,
              style: style,
              mood: mood,
              bond: entry.bond,
              t: 0,
              decorations: false,
            ),
            size: Size(size, size + 6),
          ),
        ),
      );
}
