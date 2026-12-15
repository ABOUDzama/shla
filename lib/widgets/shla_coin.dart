import 'package:flutter/material.dart';

/// عملة الشلة: قرص ذهبي بحدود غامقة، وش بتدرّج، حلقة محفورة، وشرارة رباعية
/// في النص. مرسومة بالكود مش أيقونة جاهزة، عشان تفضل حادة على أي مقاس وتفضل
/// مقروءة على ١٦ بكسل: الشرارة بتفضل شكل باين، والحلقة بتدي إحساس العملة.
class ShlaCoin extends StatelessWidget {
  const ShlaCoin({super.key, this.size = 18});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _ShlaCoinPainter()),
      );
}

class _ShlaCoinPainter extends CustomPainter {
  const _ShlaCoinPainter();

  Path _diamond(Offset c, double rx, double ry) => Path()
    ..moveTo(c.dx, c.dy - ry)
    ..lineTo(c.dx + rx, c.dy)
    ..lineTo(c.dx, c.dy + ry)
    ..lineTo(c.dx - rx, c.dy)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;

    // الحد: قرص غامق أوسع شوية من الوش، فالعملة ليها حرف.
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFA96B08));

    // الوش: نور من فوق شمال، وظل تحت يمين.
    final face = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFFFEDB4), Color(0xFFF5C64A), Color(0xFFD3961A)],
        stops: <double>[0.0, 0.52, 1.0],
      ).createShader(Rect.fromCircle(center: c, radius: r * 0.86));
    canvas.drawCircle(c, r * 0.86, face);

    // حلقة محفورة جوه الوش: بتخلي الشكل يتقري عملة مش دايرة دهب.
    canvas.drawCircle(
      c,
      r * 0.66,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.11
        ..color = const Color(0x3DA56A00),
    );

    // شرارة رباعية: زودنا الطول في الرأسي عشان تبان نجمة مش معيّن.
    final spark = Path.combine(
      PathOperation.union,
      _diamond(c, r * 0.50, r * 0.30),
      _diamond(c, r * 0.30, r * 0.50),
    );
    canvas.drawPath(
      spark,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFFB67A0E), Color(0xFF8A5606)],
        ).createShader(Rect.fromCircle(center: c, radius: r * 0.5)),
    );
    // خط نور رفيع على الشرارة، زي حرف مضغوط في المعدن.
    canvas.drawPath(
      spark,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.06
        ..color = const Color(0x66FFF6D2),
    );

    // لمعة صغيرة فوق شمال.
    canvas.drawCircle(
      Offset(c.dx - r * 0.36, c.dy - r * 0.42),
      r * 0.12,
      Paint()..color = const Color(0x99FFFFFF),
    );
  }

  @override
  bool shouldRepaint(_ShlaCoinPainter oldDelegate) => false;
}
