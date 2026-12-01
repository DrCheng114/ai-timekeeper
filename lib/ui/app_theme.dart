// 问记 v2.4 主题系统：一套调色板 + 一层程序化绘制的背景装饰。
//
// 背景一律用多色渐变，绝不纯色填充；彩色皮肤各自带点缀（星空有星星与
// 流星、粉樱有飘落花瓣、极光有波浪光带），只有纯黑 / 纯白两套刻意留白。
// 装饰全部用 CustomPainter 现画，不引入图片资源，也不影响任何计时逻辑。

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models.dart';

/// 背景装饰类型。
enum SkinDecoration { none, aurora, petals, stars }

/// 全应用调色板：界面只读这里的语义色，不写死颜色。
///
/// v2.4 起由 [AppPalette.forSkin] 按皮肤生成，[background] 只作兜底色，
/// 真正的背景是 [gradient] 多色渐变。
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.skin,
    required this.background,
    required this.gradient,
    required this.gradientBegin,
    required this.gradientEnd,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.line,
    required this.input,
    required this.wait,
    required this.danger,
    required this.track,
    required this.accent,
    required this.accent2,
    required this.glow,
    required this.inverseSurface,
    required this.inverseInk,
    required this.decoration,
  });

  final AppSkin skin;
  final Color background;
  final List<Color> gradient;
  final Alignment gradientBegin;
  final Alignment gradientEnd;
  final Color surface;
  final Color ink;
  final Color muted;
  final Color line;
  final Color input;
  final Color wait;
  final Color danger;
  final Color track;
  final Color accent;
  final Color accent2;
  final Color glow;
  final Color inverseSurface;
  final Color inverseInk;
  final SkinDecoration decoration;

  bool get isDark => skin.isDark;

  /// 以 [accent] 作背景时应使用的前景色，按亮度自动取反。
  /// 纯黑皮肤的 accent 是纯白，若前景也写死白色会变成「白底白字」完全看不见。
  Color get onAccent => accent.computeLuminance() > 0.5
      ? const Color(0xFF17171C)
      : Colors.white;

  /// 按皮肤生成整套配色。新增皮肤只要在这里加一个分支。
  static AppPalette forSkin(AppSkin skin) => switch (skin) {
    AppSkin.aurora => const AppPalette(
      skin: AppSkin.aurora,
      background: Color(0xFFF2EFFF),
      gradient: <Color>[
        Color(0xFFF4F0FF),
        Color(0xFFE7F3FF),
        Color(0xFFEAFBF6),
        Color(0xFFFDF0F7),
      ],
      gradientBegin: Alignment.topLeft,
      gradientEnd: Alignment.bottomRight,
      surface: Color(0xF2FFFFFF),
      ink: Color(0xFF252344),
      muted: Color(0xFF7A7898),
      line: Color(0x55B9AEF0),
      input: Color(0xFF4F7DFF),
      wait: Color(0xFFE9922F),
      danger: Color(0xFFC4436B),
      track: Color(0x669BA8E8),
      accent: Color(0xFF6C5CE7),
      accent2: Color(0xFF38B8C8),
      glow: Color(0xFFF07FB0),
      inverseSurface: Color(0xFF252344),
      inverseInk: Color(0xFFFFFFFF),
      decoration: SkinDecoration.aurora,
    ),
    AppSkin.rose => const AppPalette(
      skin: AppSkin.rose,
      background: Color(0xFFFFF0F5),
      gradient: <Color>[
        Color(0xFFFFF6F8),
        Color(0xFFFFE6F0),
        Color(0xFFFCE9F4),
        Color(0xFFFFF4E9),
      ],
      gradientBegin: Alignment.topLeft,
      gradientEnd: Alignment.bottomRight,
      surface: Color(0xF5FFF9FB),
      ink: Color(0xFF4B2A3B),
      muted: Color(0xFF9A7488),
      line: Color(0x66E9A9C6),
      input: Color(0xFFDE5488),
      wait: Color(0xFFE39A55),
      danger: Color(0xFFB93A63),
      track: Color(0x66E3A9C4),
      accent: Color(0xFFDE5488),
      accent2: Color(0xFFF49ABE),
      glow: Color(0xFFFFC6D9),
      inverseSurface: Color(0xFF4B2A3B),
      inverseInk: Color(0xFFFFFFFF),
      decoration: SkinDecoration.petals,
    ),
    AppSkin.starry => const AppPalette(
      skin: AppSkin.starry,
      background: Color(0xFF0B0618),
      gradient: <Color>[
        Color(0xFF090415),
        Color(0xFF1A0A33),
        Color(0xFF2C1250),
        Color(0xFF120826),
      ],
      gradientBegin: Alignment.topLeft,
      gradientEnd: Alignment.bottomRight,
      surface: Color(0xD31C1233),
      ink: Color(0xFFF2ECFF),
      muted: Color(0xFFAA9BCB),
      line: Color(0x665B3F8F),
      input: Color(0xFF7FA0FF),
      wait: Color(0xFFF0BE72),
      danger: Color(0xFFFF8FA8),
      track: Color(0x664A3A78),
      accent: Color(0xFFB193FF),
      accent2: Color(0xFF6FD2E8),
      glow: Color(0xFF8C63E8),
      inverseSurface: Color(0xFFF2ECFF),
      inverseInk: Color(0xFF0B0618),
      decoration: SkinDecoration.stars,
    ),
    AppSkin.pureBlack => const AppPalette(
      skin: AppSkin.pureBlack,
      background: Color(0xFF000000),
      gradient: <Color>[Color(0xFF000000), Color(0xFF000000)],
      gradientBegin: Alignment.topLeft,
      gradientEnd: Alignment.bottomRight,
      surface: Color(0xFF0B0B0B),
      ink: Color(0xFFF2F2F2),
      muted: Color(0xFF9A9A9A),
      line: Color(0xFF2C2C2C),
      input: Color(0xFFE6E6E6),
      wait: Color(0xFF8A8A8A),
      danger: Color(0xFFD8D8D8),
      track: Color(0xFF1E1E1E),
      accent: Color(0xFFFFFFFF),
      accent2: Color(0xFFBDBDBD),
      glow: Color(0xFF404040),
      inverseSurface: Color(0xFFF2F2F2),
      inverseInk: Color(0xFF000000),
      decoration: SkinDecoration.none,
    ),
    AppSkin.pureWhite => const AppPalette(
      skin: AppSkin.pureWhite,
      background: Color(0xFFFFFFFF),
      gradient: <Color>[Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
      gradientBegin: Alignment.topLeft,
      gradientEnd: Alignment.bottomRight,
      surface: Color(0xFFFFFFFF),
      ink: Color(0xFF111111),
      muted: Color(0xFF777777),
      line: Color(0xFFE3E3E3),
      input: Color(0xFF3D3D3D),
      wait: Color(0xFF9B9B9B),
      danger: Color(0xFF444444),
      track: Color(0xFFF0F0F0),
      accent: Color(0xFF1A1A1A),
      accent2: Color(0xFF8A8A8A),
      glow: Color(0xFFCCCCCC),
      inverseSurface: Color(0xFF111111),
      inverseInk: Color(0xFFFFFFFF),
      decoration: SkinDecoration.none,
    ),
  };

  /// 兜底：老代码里 `AppPalette.light / .dark` 仍可引用。
  static final AppPalette light = forSkin(AppSkin.aurora);
  static final AppPalette dark = forSkin(AppSkin.starry);

  @override
  AppPalette copyWith({
    AppSkin? skin,
    Color? background,
    List<Color>? gradient,
    Alignment? gradientBegin,
    Alignment? gradientEnd,
    Color? surface,
    Color? ink,
    Color? muted,
    Color? line,
    Color? input,
    Color? wait,
    Color? danger,
    Color? track,
    Color? accent,
    Color? accent2,
    Color? glow,
    Color? inverseSurface,
    Color? inverseInk,
    SkinDecoration? decoration,
  }) {
    return AppPalette(
      skin: skin ?? this.skin,
      background: background ?? this.background,
      gradient: gradient ?? this.gradient,
      gradientBegin: gradientBegin ?? this.gradientBegin,
      gradientEnd: gradientEnd ?? this.gradientEnd,
      surface: surface ?? this.surface,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      line: line ?? this.line,
      input: input ?? this.input,
      wait: wait ?? this.wait,
      danger: danger ?? this.danger,
      track: track ?? this.track,
      accent: accent ?? this.accent,
      accent2: accent2 ?? this.accent2,
      glow: glow ?? this.glow,
      inverseSurface: inverseSurface ?? this.inverseSurface,
      inverseInk: inverseInk ?? this.inverseInk,
      decoration: decoration ?? this.decoration,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    final count = math.min(gradient.length, other.gradient.length);
    return AppPalette(
      skin: t < 0.5 ? skin : other.skin,
      background: mix(background, other.background),
      gradient: List<Color>.generate(
        count,
        (i) => Color.lerp(gradient[i], other.gradient[i], t) ?? gradient[i],
      ),
      gradientBegin: Alignment.lerp(gradientBegin, other.gradientBegin, t) ??
          gradientBegin,
      gradientEnd: Alignment.lerp(gradientEnd, other.gradientEnd, t) ??
          gradientEnd,
      surface: mix(surface, other.surface),
      ink: mix(ink, other.ink),
      muted: mix(muted, other.muted),
      line: mix(line, other.line),
      input: mix(input, other.input),
      wait: mix(wait, other.wait),
      danger: mix(danger, other.danger),
      track: mix(track, other.track),
      accent: mix(accent, other.accent),
      accent2: mix(accent2, other.accent2),
      glow: mix(glow, other.glow),
      inverseSurface: mix(inverseSurface, other.inverseSurface),
      inverseInk: mix(inverseInk, other.inverseInk),
      decoration: t < 0.5 ? decoration : other.decoration,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

/// 渐变背景 + 装饰层。把 Scaffold 放进来当 child，背景色设为透明即可。
class SkinBackdrop extends StatelessWidget {
  const SkinBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: p.gradient,
                begin: p.gradientBegin,
                end: p.gradientEnd,
              ),
            ),
          ),
        ),
        if (p.decoration != SkinDecoration.none)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: SkinPainter(p)),
              ),
            ),
          ),
        child,
      ],
    );
  }
}

/// 纯程序化绘制的装饰。固定随机种子，窗口缩放时图案不会乱跳。
/// 公开给主题预览卡片复用，保证缩略图和实际背景长得一样。
class SkinPainter extends CustomPainter {
  const SkinPainter(this.p);

  final AppPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rand = math.Random(20261201);
    switch (p.decoration) {
      case SkinDecoration.stars:
        _paintStars(canvas, size, rand);
        break;
      case SkinDecoration.petals:
        _paintPetals(canvas, size, rand);
        break;
      case SkinDecoration.aurora:
        _paintAurora(canvas, size, rand);
        break;
      case SkinDecoration.none:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant SkinPainter old) => old.p.skin != p.skin;

  void _glow(Canvas canvas, Offset center, double radius, Color color) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[color, color.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  /// 黑紫星空：银河光带 + 星云 + 大小不一的星星 + 四角亮星 + 流星。
  void _paintStars(Canvas canvas, Size size, math.Random rand) {
    // 斜向银河：一条柔和的紫蓝色带。
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-0.52);
    final band = Rect.fromCenter(
      center: Offset.zero,
      width: size.width * 1.7,
      height: size.height * 0.62,
    );
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Colors.transparent,
            p.glow.withValues(alpha: 0.10),
            p.accent.withValues(alpha: 0.16),
            p.accent2.withValues(alpha: 0.07),
            Colors.transparent,
          ],
        ).createShader(band),
    );
    canvas.restore();

    _glow(canvas, Offset(size.width * 0.12, size.height * 0.18),
        size.width * 0.42, p.glow.withValues(alpha: 0.16));
    _glow(canvas, Offset(size.width * 0.88, size.height * 0.76),
        size.width * 0.40, p.accent.withValues(alpha: 0.13));

    // 背景星尘。
    final dust =
        (size.width * size.height / 4600).round().clamp(50, 170);
    for (var i = 0; i < dust; i++) {
      final x = rand.nextDouble() * size.width;
      final y = rand.nextDouble() * size.height;
      final r = 0.35 + rand.nextDouble() * 1.15;
      final a = 0.20 + rand.nextDouble() * 0.62;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = Colors.white.withValues(alpha: a),
      );
    }

    // 四角亮星，是这套主题最显眼的点缀。
    for (var i = 0; i < 11; i++) {
      final x = size.width * (0.06 + rand.nextDouble() * 0.88);
      final y = size.height * (0.05 + rand.nextDouble() * 0.90);
      final r = 2.4 + rand.nextDouble() * 3.4;
      _sparkle(
        canvas,
        Offset(x, y),
        r,
        (i % 3 == 0 ? p.accent2 : Colors.white).withValues(alpha: 0.9),
      );
    }

    // 两三颗流星：沿斜线渐隐的一串光点。
    for (var m = 0; m < 2; m++) {
      final startX = size.width * (0.15 + rand.nextDouble() * 0.6);
      final startY = size.height * (0.05 + rand.nextDouble() * 0.35);
      final len = 70 + rand.nextDouble() * 90;
      for (var s = 0; s < 16; s++) {
        final t = s / 15;
        canvas.drawCircle(
          Offset(startX + len * t, startY + len * t * 0.45),
          (1 - t) * 1.8 + 0.3,
          Paint()
            ..color = Colors.white.withValues(alpha: (1 - t) * 0.55),
        );
      }
    }
  }

  void _sparkle(Canvas canvas, Offset c, double r, Color color) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r * 2.2)
      ..quadraticBezierTo(
          c.dx + r * 0.28, c.dy - r * 0.28, c.dx + r * 2.2, c.dy)
      ..quadraticBezierTo(
          c.dx + r * 0.28, c.dy + r * 0.28, c.dx, c.dy + r * 2.2)
      ..quadraticBezierTo(
          c.dx - r * 0.28, c.dy + r * 0.28, c.dx - r * 2.2, c.dy)
      ..quadraticBezierTo(
          c.dx - r * 0.28, c.dy - r * 0.28, c.dx, c.dy - r * 2.2)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawCircle(
      c,
      r * 0.34,
      Paint()..color = Colors.white.withValues(alpha: 0.92),
    );
  }

  /// 粉樱：柔光晕 + 飘落的花瓣 + 底部暖光。
  void _paintPetals(Canvas canvas, Size size, math.Random rand) {
    _glow(canvas, Offset(size.width * 0.08, size.height * 0.10),
        size.width * 0.55, p.glow.withValues(alpha: 0.55));
    _glow(canvas, Offset(size.width * 0.94, size.height * 0.62),
        size.width * 0.50, p.accent2.withValues(alpha: 0.28));
    _glow(canvas, Offset(size.width * 0.42, size.height * 1.02),
        size.width * 0.62, const Color(0xFFFFE0B8).withValues(alpha: 0.35));

    for (var i = 0; i < 30; i++) {
      final x = rand.nextDouble() * size.width;
      final y = rand.nextDouble() * size.height;
      final w = 6 + rand.nextDouble() * 15;
      final h = w * (0.42 + rand.nextDouble() * 0.24);
      final color = switch (i % 3) {
        0 => p.accent,
        1 => p.accent2,
        _ => p.glow,
      };
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(rand.nextDouble() * math.pi * 2);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        Paint()..color = color.withValues(alpha: 0.10 + rand.nextDouble() * 0.20),
      );
      canvas.restore();
    }
  }

  /// 极光：三条波浪光带 + 少量微光点。
  void _paintAurora(Canvas canvas, Size size, math.Random rand) {
    final bandColors = <Color>[p.accent, p.accent2, p.glow];
    for (var band = 0; band < 3; band++) {
      final path = Path();
      final baseY = size.height * (0.12 + band * 0.20);
      final amp = 22.0 + band * 12;
      path.moveTo(0, baseY);
      for (var x = 0.0; x <= size.width; x += 8) {
        final y = baseY +
            math.sin((x / size.width) * math.pi * 2 + band * 1.25) * amp;
        path.lineTo(x, y);
      }
      path.lineTo(size.width, baseY + 120);
      path.lineTo(0, baseY + 120);
      path.close();
      canvas.drawPath(
        path,
        Paint()..color = bandColors[band].withValues(alpha: 0.075),
      );
    }

    _glow(canvas, Offset(size.width * 0.86, size.height * 0.08),
        size.width * 0.45, p.glow.withValues(alpha: 0.22));

    for (var i = 0; i < 28; i++) {
      final x = rand.nextDouble() * size.width;
      final y = rand.nextDouble() * size.height;
      canvas.drawCircle(
        Offset(x, y),
        0.6 + rand.nextDouble() * 1.3,
        Paint()..color = Colors.white.withValues(alpha: 0.25 + rand.nextDouble() * 0.35),
      );
    }
  }
}

/// 主题选择用的缩略卡片：真实渐变 + 真实装饰，所见即所得。
///
/// 设置区与新手引导共用，避免两处各画一套预览。
class SkinChoiceCard extends StatelessWidget {
  const SkinChoiceCard({
    super.key,
    required this.skin,
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final AppSkin skin;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final current = context.palette;
    final preview = AppPalette.forSkin(skin);
    final width = compact ? 72.0 : 104.0;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: width,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: current.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? current.accent : current.line,
            width: selected ? 2 : 1,
          ),
          boxShadow: selected
              ? <BoxShadow>[
                  BoxShadow(
                    color: current.accent.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: compact ? 40 : 52,
                width: double.infinity,
                child: Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: preview.gradient,
                            begin: preview.gradientBegin,
                            end: preview.gradientEnd,
                          ),
                        ),
                      ),
                    ),
                    if (preview.decoration != SkinDecoration.none)
                      Positioned.fill(
                        child: CustomPaint(painter: SkinPainter(preview)),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 10 : 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: current.ink,
                    ),
                  ),
                ),
                if (selected) ...<Widget>[
                  const SizedBox(width: 2),
                  Icon(Icons.check_circle, size: compact ? 11 : 13,
                      color: current.accent),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 布局选择用的小胶囊，带一个横/竖示意图形。
class LayoutChoiceChip extends StatelessWidget {
  const LayoutChoiceChip({
    super.key,
    required this.layout,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final AppLayout layout;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? p.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? p.accent : p.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // 示意图形：横版是宽矩形分两栏，竖版是窄矩形分多行。
            Container(
              width: layout.isLandscape ? 20 : 10,
              height: 13,
              padding: const EdgeInsets.all(1.5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                border: Border.all(
                  color: selected ? p.onAccent : p.muted,
                  width: 1,
                ),
              ),
              child: layout.isLandscape
                  ? Row(
                      children: <Widget>[
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: selected ? p.onAccent : p.accent,
                              borderRadius: BorderRadius.circular(1),
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: (selected ? p.onAccent : p.accent)
                                  .withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(1),
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: <Widget>[
                        for (var i = 0; i < 3; i++)
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(bottom: i == 2 ? 0 : 1.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: (selected ? p.onAccent : p.accent)
                                      .withValues(alpha: 1 - i * 0.25),
                                  borderRadius: BorderRadius.circular(1),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? p.onAccent : p.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
