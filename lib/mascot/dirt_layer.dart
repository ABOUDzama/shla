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

  /// عدد النقط في كل حالة.
  static const List<int> _counts = <int>[0, 11, 26];

  @override
  void paint(Canvas canvas, Size box) {
    final s = size / 384.0;
    Offset at(String anchor, Offset fallback) =>
        (anchorPoint(skin, frame, anchor) ?? fallback) * s;

    final chest = at('chest', const Offset(192, 250));
    final waist = at('waist', const Offset(190, 262));
    final eye = at('eye', const Offset(194, 122));
    // البطن في نص المسافة بين الصدر والوسط، والمنقار تحت العين بشوية.
    final belly = Offset(
      (chest.dx + waist.dx) / 2,
      (chest.dy + waist.dy) / 2 + 6 * s,
    );
    final beak = eye + Offset(-9 * s, 24 * s);
    // الجوانح: قياس من الفريم نفسه — الجناح الشمال من ٩٨ لـ ١٣٩ واليمين من
    // ٢٣٩ لـ ٢٧٨ على عرض ٣٨٤، فمركزهم بعيد عن الصدر بحوالي ٧٠ بكسل.
    final wingL = chest + Offset(-73 * s, -3 * s);
    final wingR = chest + Offset(67 * s, -3 * s);

    final rnd = math.Random(level == 1 ? 31 : 57);
    final count = _counts[level.clamp(0, 2)];
    for (var i = 0; i < count; i++) {
      final roll = rnd.nextDouble();
      Offset c;
      double r;
      if (roll < 0.56) {
        // البطن: أكتر حاجة بتتوسّخ.
        final a = rnd.nextDouble() * math.pi * 2;
        final d = math.sqrt(rnd.nextDouble());
        c = belly + Offset(math.cos(a) * 34 * d * s, math.sin(a) * 44 * d * s);
        r = (1.6 + math.pow(rnd.nextDouble(), 1.7) * 5.2) * s;
      } else if (roll < 0.84) {
        // الجوانح: نقط أصغر على الريش.
        final left = rnd.nextBool();
        c = (left ? wingL : wingR) +
            Offset(
              (rnd.nextDouble() - 0.5) * 22 * s,
              (rnd.nextDouble() - 0.5) * 64 * s,
            );
        r = (1.4 + math.pow(rnd.nextDouble(), 1.5) * 3.6) * s;
      } else {
        // حبة على المنقار، وحواليها رشّة صغيرة.
        c = beak +
            Offset(
              (rnd.nextDouble() - 0.5) * 11 * s,
              (rnd.nextDouble() - 0.5) * 5 * s,
            );
        r = (1.0 + rnd.nextDouble() * 1.3) * s;
      }
      _spot(canvas, c, r, rnd, s);
      if (level >= 2 && i % 5 == 0) {
        // حبيبات تراب فاتحة على حرف البطن، عشان الوسخ يبان طبقات مش نقط بس.
        _dust(
          canvas,
          belly + Offset((rnd.nextDouble() - 0.5) * 62 * s, (rnd.nextDouble() - 0.1) * 58 * s),
          (0.7 + rnd.nextDouble() * 1.1) * s,
        );
      }
      // رشّة طين حوالين البقع الكبيرة، زي ما الطين بيتنطر.
      if (r > 3.4 * s) {
        for (var k = 0; k < 3; k++) {
          final a = rnd.nextDouble() * math.pi * 2;
          final dd = r * (1.5 + rnd.nextDouble() * 1.4);
          _spot(
            canvas,
            c + Offset(math.cos(a) * dd, math.sin(a) * dd * 0.9),
            r * (0.18 + rnd.nextDouble() * 0.22),
            rnd,
            s,
          );
        }
      }
    }
  }

  /// حبيبة تراب فاتحة صغيرة.
  void _dust(Canvas canvas, Offset c, double r) {
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF9C7A4A).withAlpha(210));
  }

  /// بقعة طين: مضلع غير منتظم بحواف حادة (مش بلور)، بجسم غامق وحرف فاتح
  /// فوق، عشان تبان مادة طرية مش نقطة مسطّحة.
  void _spot(Canvas canvas, Offset c, double r, math.Random rnd, double s) {
    Path blob(double scale, Offset shift) {
      final path = Path();
      const points = 9;
      final phase = rnd.nextDouble() * math.pi;
      for (var i = 0; i < points; i++) {
        final a = phase + i * 2 * math.pi / points;
        final rad = r * scale * (0.68 + rnd.nextDouble() * 0.55);
        final p = c + shift + Offset(math.cos(a) * rad, math.sin(a) * rad * 0.84);
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      return path;
    }

    canvas.drawPath(
      blob(1.0, Offset.zero),
      Paint()..color = const Color(0xFF4A3016).withAlpha(240),
    );
    // اللمعة الفاتحة للبقع الكبيرة بس: على المنقار الصغير بتبان زي بهتان،
    // وهو اللي شكّى منه.
    if (r > 2.2 * s) {
      canvas.drawPath(
        blob(0.62, Offset(-r * 0.16, -r * 0.2)),
        Paint()..color = const Color(0xFF7A5730).withAlpha(225),
      );
    }
  }

  @override
  bool shouldRepaint(_DirtPainter old) =>
      old.level != level || old.frame != frame || old.size != size;
}
