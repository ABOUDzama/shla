import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_themes.dart';

/// جزيئات الغلاف: طبقة خفيفة بتتحرك فوق غلاف اللعبة، ونوع الحركة بييجي من
/// الثيم (تلج بينزل، جمر بيطلع، نجوم بتلمع…). متعمولة بـCustomPainter عشان
/// تفضل رخيصة ومتحركهاش اللمس: الطبقة كلها IgnorePointer.
class ThemeFxLayer extends StatefulWidget {
  const ThemeFxLayer({super.key, this.count = 26, this.scale = 1.0});

  final int count;

  /// تكبير حجم الجزيئات: كارت اللعبة في الهوم صغير، فالجزيئات بحجم الإنترو
  /// بتبقى مش باينة. الرقم ده بيضرب نصف القطر بس.
  final double scale;

  @override
  State<ThemeFxLayer> createState() => _ThemeFxLayerState();
}

class _ThemeFxLayerState extends State<ThemeFxLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fx = ThemeService.palette.fx;
    if (fx == ShlaFx.none) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          painter: _FxPainter(
            fx: fx,
            t: _c.value,
            count: widget.count,
            scale: widget.scale,
            color: ThemeService.palette.accent,
            alt: ThemeService.palette.heroA,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _FxPainter extends CustomPainter {
  _FxPainter({
    required this.fx,
    required this.t,
    required this.count,
    required this.scale,
    required this.color,
    required this.alt,
  });

  final ShlaFx fx;
  final double t;
  final int count;
  final double scale;
  final Color color;
  final Color alt;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7);
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < count; i++) {
      final seedX = rnd.nextDouble();
      final seedY = rnd.nextDouble();
      final speed = 0.5 + rnd.nextDouble();
      final phase = rnd.nextDouble();
      final p = (t * speed + phase) % 1.0;
      double x = seedX * size.width;
      double y = seedY * size.height;
      double r = 1.6 + rnd.nextDouble() * 2.6;
      var alpha = 0.55;

      switch (fx) {
        case ShlaFx.snow:
          y = p * size.height;
          x += math.sin((p + seedX) * 6.28318) * 8;
        case ShlaFx.rain:
          y = p * size.height * 1.2;
          paint.strokeWidth = 1.2;
          canvas.drawLine(
            Offset(x, y),
            Offset(x - 3, y + 12),
            paint..color = color.withValues(alpha: 0.35),
          );
          continue;
        case ShlaFx.embers:
          y = size.height - p * size.height;
          x += math.sin((p + seedX) * 6.28318) * 6;
          alpha = 0.75 * (1 - p);
        case ShlaFx.bubbles:
          y = size.height - p * size.height;
          r = 2.5 + rnd.nextDouble() * 5;
          alpha = 0.35;
        case ShlaFx.petals:
        case ShlaFx.leaves:
          y = p * size.height;
          x += math.sin((p + seedX) * 9.4247) * 14;
          r = 2.6;
        case ShlaFx.confetti:
          y = p * size.height;
          x += math.sin((p + seedX) * 12.566) * 10;
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(x, y),
              width: r * 1.6,
              height: r * 2.6,
            ),
            paint..color = (i.isEven ? color : alt).withValues(alpha: 0.7),
          );
          continue;
        case ShlaFx.stars:
        case ShlaFx.sparkle:
          alpha = 0.25 + 0.75 * (0.5 + 0.5 * math.sin((t + phase) * 6.28318));
          r = 1.2 + rnd.nextDouble() * 2.0;
        case ShlaFx.neon:
          alpha = 0.35 + 0.35 * math.sin((t * 2 + phase) * 6.28318);
          r = 1.8;
        case ShlaFx.sand:
          x = p * size.width;
          y += math.sin((p + seedX) * 6.28318) * 4;
          alpha = 0.45;
        case ShlaFx.dust:
          x = p * size.width;
          y = seedY * size.height + math.sin((t + phase) * 6.28318) * 5;
          alpha = 0.25;
        case ShlaFx.pop:
          // مربعات ألوان بتتنطط: مش دوائر زي باقي الثيمات.
          x = p * size.width + math.sin((t * 3 + phase) * 6.28318) * 8;
          y = seedY * size.height +
              math.sin((t * 4 + phase) * 6.28318) * 12;
          r = 3.2 + rnd.nextDouble() * 2.4;
          alpha = 0.55 + 0.35 * math.sin((t * 3 + phase) * 6.28318);
        case ShlaFx.none:
          continue;
      }

      paint.color = (i % 3 == 0 ? alt : color).withValues(alpha: alpha);
      if (fx == ShlaFx.pop) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(x, y),
              width: r * 2 * scale,
              height: r * 2 * scale,
            ),
            const Radius.circular(2),
          ),
          paint,
        );
      } else {
        canvas.drawCircle(Offset(x, y), r * scale, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_FxPainter old) =>
      old.t != t || old.fx != fx || old.color != color || old.scale != scale;
}
