import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'dressed_mascot.dart' show anchorPoint;

/// الوسخ على ريش فرفوش: نقط طين وتراب صغيرة بحواف حادة، مرسومة على مراسي
/// الجسم في الفريم الحالي (بطن، منقار، جوانح)، فبتفضل ملزوقة في جسمه مهما
/// اتغيّرت وقفته — مش طبقة ثابتة على الشاشة.
class DirtLayer extends StatelessWidget {
  const DirtLayer({
    super.key,
    required this.skin,
    required this.frame,
    required this.size,
    required this.level,
  });

  final String skin;

  /// اسم الفريم الحالي، عشان الوسخ يتبع وضعيته.
  final String frame;
  final double size;

  /// ٠ نضيف، ١ شوية، ٢ كتير.
  final int level;

  @override
  Widget build(BuildContext context) {
    if (level <= 0) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        painter: _DirtPainter(
          skin: skin,
          frame: frame,
          size: size,
          level: level,
        ),
      ),
    );
  }
}

class _DirtPainter extends CustomPainter {
  _DirtPainter({
    required this.skin,
    required this.frame,
    required this.size,
    required this.level,
  });

  final String skin;
  final String frame;
  final double size;
  final int level;

  /// عدد البقع في كل حالة: قليلة وواسعة، مش رشّة نقط.
  static const List<int> _counts = <int>[0, 4, 7];

  /// ألوان التراب: بنّي ورمادي، كلهم بهتان.
  static const List<int> _tones = <int>[0xFF6B4A2A, 0xFF5A5148, 0xFF7A6144];

  @override
  void paint(Canvas canvas, Size box) {
    final s = size / 384.0;
    Offset at(String anchor, Offset fallback) =>
        (anchorPoint(skin, frame, anchor) ?? fallback) * s;

    final chest = at('chest', const Offset(192, 250));
    final waist = at('waist', const Offset(190, 262));
    final belly = Offset(
      (chest.dx + waist.dx) / 2,
      (chest.dy + waist.dy) / 2 + 6 * s,
    );
    final wingL = chest + Offset(-73 * s, -3 * s);
    final wingR = chest + Offset(67 * s, -3 * s);

    final rnd = math.Random(level == 1 ? 31 : 57);
    final count = _counts[level.clamp(0, 2)];
    for (var i = 0; i < count; i++) {
      final roll = rnd.nextDouble();
      Offset c;
      double r;
      if (roll < 0.72) {
        // البطن: أكبر بقعتين، واسعة وطرية.
        final a = rnd.nextDouble() * math.pi * 2;
        final d = math.sqrt(rnd.nextDouble()) * 0.8;
        c = belly + Offset(math.cos(a) * 30 * d * s, math.sin(a) * 34 * d * s);
        r = (9 + rnd.nextDouble() * 7) * s;
      } else {
        // الجوانح: بقعة أهدى على الريش.
        final left = rnd.nextBool();
        c = (left ? wingL : wingR) +
            Offset(
              (rnd.nextDouble() - 0.5) * 16 * s,
              (rnd.nextDouble() - 0.5) * 46 * s,
            );
        r = (6 + rnd.nextDouble() * 4) * s;
      }
      final tone = Color(_tones[(i + level) % _tones.length]);
      _softSpot(canvas, c, r, tone, rnd);
    }
  }

  /// بقعة تراب بحواف ناعمة: تدرّج دائري بيختفي من غير حرف حاد.
  void _softSpot(Canvas canvas, Offset c, double r, Color tone, math.Random rnd) {
    // شكل البقعة مش دايرة بالظبط: بنرسم اتنين-تلات دواير متداخلة.
    final lobes = 2 + (rnd.nextInt(2));
    for (var k = 0; k < lobes; k++) {
      final off = k == 0
          ? Offset.zero
          : Offset(
              (rnd.nextDouble() - 0.5) * r * 0.9,
              (rnd.nextDouble() - 0.5) * r * 0.9,
            );
      final rr = r * (k == 0 ? 1.0 : 0.55 + rnd.nextDouble() * 0.35);
      final center = c + off;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            tone.withAlpha(k == 0 ? 96 : 70),
            tone.withAlpha(0),
          ],
          stops: const <double>[0.0, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: rr));
      canvas.drawCircle(center, rr, paint);
    }
  }

  @override
  bool shouldRepaint(_DirtPainter old) =>
      old.level != level || old.frame != frame || old.size != size;
}
