import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_themes.dart';

/// عالم الثيم: خلفية مركّبة (تدرّج + مشهد أو نمط) ومادة كروت خاصة بيه.
///
/// كله رسم على الـcanvas: تدرّجات وأشكال بسيطة، مفيش صور ولا خدمات مدفوعة،
/// والرسم بيحصل مرة واحدة لكل شاشة (shouldRepaint = false) عشان ميكلّفش
/// الألعاب حاجة.
class WorldBackground extends StatelessWidget {
  final ShlaTheme theme;
  final Widget child;

  const WorldBackground({super.key, required this.theme, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: _WorldPainter(theme)),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

class _WorldPainter extends CustomPainter {
  final ShlaTheme theme;

  _WorldPainter(this.theme);

  @override
  void paint(Canvas canvas, Size size) {
    final p = theme.p;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.bg2, p.bg],
        ).createShader(rect),
    );
    switch (theme.id) {
      case 'night':
        _night(canvas, size, p);
      case 'neon':
        _neon(canvas, size, p);
      case 'desert':
        _desert(canvas, size, p);
      case 'sea':
        _sea(canvas, size, p);
      case 'royal':
        _royal(canvas, size, p);
      case 'ocean':
        _ocean(canvas, size, p);
      case 'space':
        _space(canvas, size, p);
      case 'temple':
        _temple(canvas, size, p);
      case 'lava':
        _lava(canvas, size, p);
      case 'pixel':
        _pixel(canvas, size, p);
      case 'city':
        _city(canvas, size, p);
      case 'rain':
        _rain(canvas, size, p);
      case 'snow':
        _snow(canvas, size, p);
      case 'jungle':
        _jungle(canvas, size, p);
      case 'library':
        _library(canvas, size, p);
      case 'market':
        _market(canvas, size, p);
      case 'brass':
        _brass(canvas, size, p);
      case 'cafe':
        _cafe(canvas, size, p);
      case 'stadium':
        _stadium(canvas, size, p);
      case 'classroom':
        _classroom(canvas, size, p);
      case 'beach':
        _beach(canvas, size, p);
      case 'farm':
        _farm(canvas, size, p);
      case 'amusement':
        _amusement(canvas, size, p);
      default:
        _cream(canvas, size, p);
    }
  }


  /// مطر ورعد: سحاب داكن، خطوط مطر مايلة، برق، وبرك على الأرض.
  void _rain(Canvas canvas, Size s, ShlaPalette p) {
    final cloud = Paint()..color = const Color(0xFF070E14).withValues(alpha: 0.55);
    for (final c in [
      Offset(s.width * 0.12, s.height * 0.07),
      Offset(s.width * 0.66, s.height * 0.13),
    ]) {
      for (var i = 0; i < 5; i++) {
        canvas.drawOval(
          Rect.fromCenter(
            center: c.translate(i * 20.0, (i % 2) * 7.0),
            width: s.width * 0.34,
            height: s.height * 0.05,
          ),
          cloud,
        );
      }
    }
    final drop = Paint()
      ..color = const Color(0xFFCFE8FF).withValues(alpha: 0.26)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 80; i++) {
      final x = (i * 61.0) % (s.width + 90) - 40;
      final y = (i * 97.0) % (s.height + 60) - 30;
      canvas.drawLine(Offset(x, y), Offset(x - 13, y + 32), drop);
    }
    final bolt = Path()
      ..moveTo(s.width * 0.68, s.height * 0.14)
      ..lineTo(s.width * 0.60, s.height * 0.28)
      ..lineTo(s.width * 0.68, s.height * 0.28)
      ..lineTo(s.width * 0.58, s.height * 0.44);
    canvas.drawPath(
      bolt,
      Paint()
        ..color = const Color(0xFFFFF3B0).withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < 3; i++) {
      final y = s.height * (0.84 + i * 0.05);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            s.width * (0.06 + i * 0.08),
            y,
            s.width * (0.88 - i * 0.16),
            10,
          ),
          const Radius.circular(5),
        ),
        Paint()..color = const Color(0xFF6FB3E0).withValues(alpha: 0.10),
      );
    }
  }

  /// تلج: شرفات جليد في الأركان، نقط تلج، وكتل ثلج في القاع.
  void _snow(Canvas canvas, Size s, ShlaPalette p) {
    final shard = Path()
      ..moveTo(0, 0)
      ..lineTo(s.width * 0.34, 0)
      ..lineTo(0, s.height * 0.20)
      ..close();
    canvas.drawPath(
      shard,
      Paint()..color = const Color(0xFF9FCBE6).withValues(alpha: 0.85),
    );
    final shard2 = Path()
      ..moveTo(s.width, 0)
      ..lineTo(s.width, s.height * 0.15)
      ..lineTo(s.width * 0.72, 0)
      ..close();
    canvas.drawPath(
      shard2,
      Paint()..color = const Color(0xFFB4D8EC).withValues(alpha: 0.85),
    );
    for (var i = 0; i < 70; i++) {
      final x = (i * 53.0) % s.width;
      final y = (i * 89.0) % s.height;
      canvas.drawCircle(
        Offset(x, y),
        1.2 + (i % 3),
        Paint()..color = const Color(0xFF8FBFDC).withValues(alpha: 0.55),
      );
    }
    for (var i = 0; i < 3; i++) {
      final path = Path()..moveTo(0, s.height * (0.80 + i * 0.06));
      path.quadraticBezierTo(
        s.width * 0.30,
        s.height * (0.74 + i * 0.06),
        s.width * 0.60,
        s.height * (0.82 + i * 0.05),
      );
      path.quadraticBezierTo(
        s.width * 0.85,
        s.height * (0.88 + i * 0.04),
        s.width,
        s.height * (0.80 + i * 0.06),
      );
      path
        ..lineTo(s.width, s.height)
        ..lineTo(0, s.height)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = const Color(0xFFF9FDFF).withValues(alpha: 0.9),
      );
    }
  }

  /// غابة: أعمدة ضوء بين الشجر، ورق كبير في الأركان، وشجيرات في القاع.
  void _jungle(Canvas canvas, Size s, ShlaPalette p) {
    for (var i = 0; i < 3; i++) {
      final x = s.width * (0.18 + i * 0.26);
      final beam = Path()
        ..moveTo(x, 0)
        ..lineTo(x + s.width * 0.12, 0)
        ..lineTo(x + s.width * 0.26, s.height)
        ..lineTo(x + s.width * 0.10, s.height)
        ..close();
      canvas.drawPath(
        beam,
        Paint()..color = const Color(0xFFE9FFC9).withValues(alpha: 0.055),
      );
    }
    final leaf = Paint()..color = const Color(0xFF08251A).withValues(alpha: 0.9);
    for (var i = 0; i < 4; i++) {
      final isLeft = i.isEven;
      canvas.save();
      canvas.translate(isLeft ? 0.0 : s.width, s.height * (0.01 + i * 0.05));
      canvas.rotate(isLeft ? -0.35 : 0.35);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(isLeft ? s.width * 0.10 : -s.width * 0.10, s.height * 0.05),
          width: s.width * 0.58,
          height: s.height * 0.13,
        ),
        leaf,
      );
      canvas.restore();
    }
    for (var i = 0; i < 9; i++) {
      final r = s.width * (0.10 + (i % 3) * 0.03);
      canvas.drawCircle(
        Offset(s.width * (i * 0.12), s.height * (0.97 + (i % 2) * 0.02)),
        r,
        Paint()..color = const Color(0xFF0D3122).withValues(alpha: 0.95),
      );
    }
  }

  /// مكتبة: رفوف وكتب على الجانبين، وشباك مقوّس في النص.
  void _library(Canvas canvas, Size s, ShlaPalette p) {
    final wood = Paint()..color = const Color(0xFF35210F);
    final shelfPaint = Paint()..color = const Color(0xFF4E3320);
    const bookColors = [
      Color(0xFF8A5A32),
      Color(0xFF6B4A2A),
      Color(0xFF9C6B3A),
      Color(0xFF7A3F2A),
      Color(0xFF5E6B3A),
    ];
    for (final isRight in [false, true]) {
      final left = isRight ? s.width * 0.80 : 0.0;
      canvas.drawRect(Rect.fromLTWH(left, 0, s.width * 0.20, s.height), wood);
      for (var r = 1; r <= 5; r++) {
        final y = s.height * (r * 0.17);
        canvas.drawRect(Rect.fromLTWH(left, y, s.width * 0.20, 5), shelfPaint);
        var x = left + 6.0;
        var k = r;
        while (x < left + s.width * 0.20 - 10) {
          final w = 6.0 + (k % 3) * 3;
          final h = 24.0 + (k % 2) * 7;
          canvas.drawRect(
            Rect.fromLTWH(x, y - h, w, h),
            Paint()..color = bookColors[k % bookColors.length],
          );
          x += w + 4;
          k++;
        }
      }
    }
    // رف كامل في القاع + كتب واقفة (بيبان في الشريط اللي تحت الكروت)
    final bandY = s.height * 0.90;
    canvas.drawRect(Rect.fromLTWH(0, bandY, s.width, s.height * 0.10), Paint()..color = const Color(0xFF2A1A10));
    canvas.drawRect(Rect.fromLTWH(0, bandY, s.width, 4), Paint()..color = const Color(0xFF5A3B22));
    var bx = 4.0;
    var bi = 0;
    while (bx < s.width - 6) {
      final w = 7.0 + (bi % 4) * 4;
      final h = s.height * 0.055 + (bi % 3) * 6;
      canvas.drawRect(Rect.fromLTWH(bx, bandY - h, w, h), Paint()..color = bookColors[bi % bookColors.length]);
      bx += w + 5;
      bi++;
    }
    // هالة لمبة قراية على اليمين
    canvas.drawCircle(
      Offset(s.width * 0.88, bandY - s.height * 0.06),
      s.width * 0.22,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFD98A).withValues(alpha: 0.22),
            const Color(0xFFFFD98A).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: Offset(s.width * 0.88, bandY - s.height * 0.06), radius: s.width * 0.22)),
    );
    final win = Rect.fromCenter(
      center: Offset(s.width * 0.5, s.height * 0.10),
      width: s.width * 0.32,
      height: s.height * 0.20,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        win,
        topLeft: const Radius.circular(70),
        topRight: const Radius.circular(70),
      ),
      Paint()..color = const Color(0xFFFFE2A8).withValues(alpha: 0.18),
    );
  }

  /// سوق مصري: خيام مخططة فوق، فوانيس معلقة، وأرضية بلاط.
  void _market(Canvas canvas, Size s, ShlaPalette p) {
    final stripeA = Paint()..color = const Color(0xFFB4462A).withValues(alpha: 0.9);
    final stripeB = Paint()..color = const Color(0xFF8C2F1C).withValues(alpha: 0.9);
    final arcW = s.width / 7;
    for (var i = 0; i < 7; i++) {
      final path = Path()
        ..moveTo(i * arcW, 0)
        ..lineTo((i + 1) * arcW, 0)
        ..quadraticBezierTo((i + 0.5) * arcW, s.height * 0.09, i * arcW, 0)
        ..close();
      canvas.drawPath(path, i.isEven ? stripeA : stripeB);
    }
    for (final f in [
      [s.width * 0.16, s.height * 0.17, 22.0],
      [s.width * 0.50, s.height * 0.26, 30.0],
      [s.width * 0.82, s.height * 0.15, 19.0],
    ]) {
      final x = f[0];
      final y = f[1];
      final r = f[2];
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, y - r),
        Paint()
          ..color = const Color(0xFF3A2410)
          ..strokeWidth = 1.4,
      );
      canvas.drawCircle(
        Offset(x, y),
        r * 1.7,
        Paint()..color = const Color(0xFFFFB14E).withValues(alpha: 0.15),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - r * 0.7, y - r, r * 1.4, r * 2),
          Radius.circular(r * 0.6),
        ),
        Paint()..color = const Color(0xFFFFC46A).withValues(alpha: 0.92),
      );
      canvas.drawRect(
        Rect.fromLTWH(x - r * 0.28, y - r * 1.4, r * 0.56, r * 0.42),
        Paint()..color = const Color(0xFF7A4A16),
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(0, s.height * 0.88, s.width, s.height * 0.12),
      Paint()..color = const Color(0xFF1C0D04).withValues(alpha: 0.55),
    );
    // سجادة مشرّحة في القاع (بنية، مش لون)
    final rugTop = s.height * 0.93;
    canvas.drawRect(Rect.fromLTWH(0, rugTop, s.width, s.height * 0.07), Paint()..color = const Color(0xFF7A2A14));
    final tri = Path();
    final tw = s.width / 14;
    for (var i = 0; i < 14; i++) {
      tri
        ..moveTo(i * tw, rugTop)
        ..lineTo(i * tw + tw * 0.5, rugTop + s.height * 0.022)
        ..lineTo(i * tw + tw, rugTop)
        ..close();
    }
    canvas.drawPath(tri, Paint()..color = const Color(0xFFFFB14E).withValues(alpha: 0.55));
    canvas.drawRect(
      Rect.fromLTWH(0, rugTop + s.height * 0.024, s.width, 2),
      Paint()..color = const Color(0xFFFFD9A0).withValues(alpha: 0.25),
    );
    // فانوس قاعد في القاع
    final lx = s.width * 0.10;
    final ly = rugTop - s.height * 0.02;
    canvas.drawCircle(Offset(lx, ly), s.width * 0.13, Paint()..color = const Color(0xFFFFB14E).withValues(alpha: 0.14));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(lx - 14, ly - 20, 28, 40), const Radius.circular(12)),
      Paint()..color = const Color(0xFFFFC46A).withValues(alpha: 0.9),
    );
    for (var i = 0; i < 6; i++) {
      canvas.drawLine(
        Offset(i * s.width / 6, s.height * 0.88),
        Offset(i * s.width / 6 - 22, s.height),
        Paint()
          ..color = const Color(0xFFFFB14E).withValues(alpha: 0.08)
          ..strokeWidth = 2,
      );
    }
  }

  /// نحاس وتروس: ترسين مسننين، مواسير، وبراشيم على الحرف.
  void _brass(Canvas canvas, Size s, ShlaPalette p) {
    void gear(Offset c, double r, int teeth) {
      final body = Paint()..color = const Color(0xFF6B5228);
      for (var i = 0; i < teeth; i++) {
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate((i / teeth) * 2 * math.pi);
        canvas.drawRect(
          Rect.fromLTWH(-r * 0.13, -r * 1.20, r * 0.26, r * 0.32),
          body,
        );
        canvas.restore();
      }
      canvas.drawCircle(c, r, body);
      canvas.drawCircle(c, r * 0.70, Paint()..color = const Color(0xFF191410));
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = const Color(0xFFD9A441).withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    gear(Offset(s.width * 0.12, s.height * 0.88), s.width * 0.19, 12);
    gear(Offset(s.width * 0.87, s.height * 0.10), s.width * 0.13, 10);
    gear(Offset(s.width * 0.72, s.height * 0.95), s.width * 0.12, 9);
    // ماسورة أفقية على القاع
    canvas.drawLine(
      Offset(0, s.height * 0.965),
      Offset(s.width, s.height * 0.965),
      Paint()
        ..color = const Color(0xFF4A3823)
        ..strokeWidth = 16
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(0, s.height * 0.962),
      Offset(s.width, s.height * 0.962),
      Paint()
        ..color = const Color(0xFF8A6A34).withValues(alpha: 0.7)
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    final path = Path()
      ..moveTo(0, s.height * 0.32)
      ..lineTo(s.width * 0.22, s.height * 0.32)
      ..lineTo(s.width * 0.30, s.height * 0.44)
      ..lineTo(s.width * 0.30, s.height * 0.60);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF3E3020)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF6B5228)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    for (var i = 0; i < 12; i++) {
      canvas.drawCircle(
        Offset(6 + i * (s.width - 12) / 11, s.height - 8),
        2.6,
        Paint()..color = const Color(0xFFD9A441).withValues(alpha: 0.28),
      );
    }
  }


  /// مقهى قاهري: مشربية في القاع، لمبة معلقة، وترابيزات مستديرة.
  void _cafe(Canvas canvas, Size s, ShlaPalette p) {
    // شبكة مشربية (معينات) في شريط تحت البار
    final lattice = Paint()
      ..color = const Color(0xFFC98A4B).withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    const cell = 22.0;
    for (var y = 0.0; y < s.height * 0.16; y += cell) {
      for (var x = 0.0; x < s.width; x += cell) {
        final cx = x + cell / 2;
        final cy = y + cell / 2;
        final path = Path()
          ..moveTo(cx, cy - cell * 0.34)
          ..lineTo(cx + cell * 0.34, cy)
          ..lineTo(cx, cy + cell * 0.34)
          ..lineTo(cx - cell * 0.34, cy)
          ..close();
        canvas.drawPath(path, lattice);
      }
    }
    // لمبة معلقة
    final lampX = s.width * 0.5;
    canvas.drawLine(
      Offset(lampX, 0),
      Offset(lampX, s.height * 0.10),
      Paint()
        ..color = const Color(0xFF3A2A18)
        ..strokeWidth = 1.6,
    );
    canvas.drawCircle(
      Offset(lampX, s.height * 0.115),
      s.width * 0.30,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFD9A0).withValues(alpha: 0.20),
            const Color(0xFFFFD9A0).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(
            center: Offset(lampX, s.height * 0.115), radius: s.width * 0.30)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(lampX - 16, s.height * 0.10)
        ..lineTo(lampX + 16, s.height * 0.10)
        ..lineTo(lampX + 8, s.height * 0.135)
        ..lineTo(lampX - 8, s.height * 0.135)
        ..close(),
      Paint()..color = const Color(0xFFFFCE85).withValues(alpha: 0.9),
    );
    // ترابيزات مستديرة في القاع
    for (final t in [
      [s.width * 0.18, s.height * 0.94, s.width * 0.13],
      [s.width * 0.52, s.height * 0.97, s.width * 0.16],
      [s.width * 0.86, s.height * 0.93, s.width * 0.12],
    ]) {
      canvas.drawCircle(Offset(t[0], t[1]), t[2], Paint()..color = const Color(0xFF3E2C1B));
      canvas.drawCircle(
        Offset(t[0], t[1]),
        t[2],
        Paint()
          ..color = const Color(0xFFC98A4B).withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  /// ملعب: خطوط جزّ طولية، كشافات من الأركان، ودائرة المنتصف.
  void _stadium(Canvas canvas, Size s, ShlaPalette p) {
    final dark = Paint()..color = const Color(0xFF0E2A18);
    final light = Paint()..color = const Color(0xFF163A22);
    final band = s.width / 7;
    for (var i = 0; i < 8; i++) {
      canvas.drawRect(
        Rect.fromLTWH(i * band, 0, band, s.height),
        i.isEven ? dark : light,
      );
    }
    // كشافات
    for (final c in [Offset(0, 0), Offset(s.width, 0)]) {
      final cone = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + (c.dx == 0 ? s.width * 0.52 : -s.width * 0.52), 0)
        ..lineTo(c.dx + (c.dx == 0 ? s.width * 0.30 : -s.width * 0.30), s.height * 0.62)
        ..close();
      canvas.drawPath(
        cone,
        Paint()..color = const Color(0xFFEFFFE0).withValues(alpha: 0.05),
      );
    }
    // دائرة المنتصف وخط
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawCircle(Offset(s.width * 0.5, s.height * 0.97), s.width * 0.30, line);
    canvas.drawLine(
      Offset(0, s.height * 0.995),
      Offset(s.width, s.height * 0.995),
      line,
    );
  }

  /// فصل وسبورة: سبورة خضرا بإطار خشب، طباشير، وأرضية باركيه.
  void _classroom(Canvas canvas, Size s, ShlaPalette p) {
    final board = Rect.fromLTWH(
      s.width * 0.08,
      s.height * 0.035,
      s.width * 0.84,
      s.height * 0.19,
    );
    canvas.drawRect(board.inflate(7), Paint()..color = const Color(0xFF8A5A32));
    canvas.drawRect(board, Paint()..color = const Color(0xFF25463A));
    final chalk = Paint()
      ..color = const Color(0xFFEAF4EC).withValues(alpha: 0.35)
      ..strokeWidth = 2;
    for (var i = 0; i < 4; i++) {
      final y = board.top + board.height * (0.26 + i * 0.17);
      canvas.drawLine(
        Offset(board.left + 14, y),
        Offset(board.left + board.width * (0.45 + (i % 3) * 0.14), y),
        chalk,
      );
    }
    // طباشير متطاير
    for (var i = 0; i < 26; i++) {
      canvas.drawCircle(
        Offset(s.width * ((i * 37) % 100) / 100, board.bottom + ((i * 53) % 90)),
        1.2,
        Paint()..color = Colors.white.withValues(alpha: 0.25),
      );
    }
    // باركيه في القاع
    final plank = Paint()
      ..color = const Color(0xFFC9A876).withValues(alpha: 0.35)
      ..strokeWidth = 1.6;
    for (var i = 0; i < 5; i++) {
      final y = s.height * (0.86 + i * 0.03);
      canvas.drawLine(Offset(0, y), Offset(s.width, y), plank);
    }
  }

  /// شاطئ: بحر بموج في النص، رمل في القاع، شمسية ونورس.
  void _beach(Canvas canvas, Size s, ShlaPalette p) {
    final horizon = s.height * 0.52;
    canvas.drawRect(
      Rect.fromLTWH(0, horizon, s.width, s.height * 0.22),
      Paint()..color = const Color(0xFF7FC6DE).withValues(alpha: 0.55),
    );
    for (var i = 0; i < 3; i++) {
      final y = horizon + s.height * (0.04 + i * 0.055);
      final wave = Path()..moveTo(0, y);
      for (var x = 0.0; x < s.width; x += s.width / 6) {
        wave.quadraticBezierTo(x + s.width / 12, y - 7, x + s.width / 6, y);
      }
      canvas.drawPath(
        wave,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    }
    // رمل
    canvas.drawRect(
      Rect.fromLTWH(0, s.height * 0.74, s.width, s.height * 0.26),
      Paint()..color = const Color(0xFFF2DCA8).withValues(alpha: 0.75),
    );
    // شمسية
    final ux = s.width * 0.80;
    final uy = s.height * 0.70;
    canvas.drawLine(
      Offset(ux, uy),
      Offset(ux - 6, uy + s.height * 0.10),
      Paint()
        ..color = const Color(0xFF9A6B3A)
        ..strokeWidth = 3,
    );
    final umbrella = Path()
      ..moveTo(ux - s.width * 0.13, uy)
      ..quadraticBezierTo(ux, uy - s.height * 0.11, ux + s.width * 0.13, uy)
      ..close();
    canvas.drawPath(umbrella, Paint()..color = const Color(0xFFE05A4B).withValues(alpha: 0.85));
    canvas.drawPath(
      umbrella,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // نورس
    for (final g in [Offset(s.width * 0.22, s.height * 0.28), Offset(s.width * 0.36, s.height * 0.22)]) {
      canvas.drawPath(
        Path()
          ..moveTo(g.dx - 9, g.dy)
          ..quadraticBezierTo(g.dx - 4, g.dy - 5, g.dx, g.dy)
          ..quadraticBezierTo(g.dx + 4, g.dy - 5, g.dx + 9, g.dy),
        Paint()
          ..color = const Color(0xFF3E5666).withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  /// مزرعة: خطوط حرث بمنظور، سور، وشمس.
  void _farm(Canvas canvas, Size s, ShlaPalette p) {
    // تلال
    for (var i = 0; i < 2; i++) {
      final path = Path()
        ..moveTo(0, s.height * (0.40 + i * 0.05))
        ..quadraticBezierTo(s.width * 0.3, s.height * (0.30 + i * 0.05),
            s.width * 0.62, s.height * (0.42 + i * 0.04))
        ..quadraticBezierTo(s.width * 0.85, s.height * (0.48 + i * 0.04),
            s.width, s.height * (0.40 + i * 0.05))
        ..lineTo(s.width, s.height)
        ..lineTo(0, s.height)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = const Color(0xFF9CC47A).withValues(alpha: 0.45 - i * 0.12),
      );
    }
    // شمس
    canvas.drawCircle(
      Offset(s.width * 0.16, s.height * 0.10),
      s.width * 0.09,
      Paint()..color = const Color(0xFFFFD24D).withValues(alpha: 0.8),
    );
    // خطوط حرث بمنظور
    final furrow = Paint()
      ..color = const Color(0xFF7A5A32).withValues(alpha: 0.30)
      ..strokeWidth = 2.6;
    for (var i = -4; i <= 4; i++) {
      canvas.drawLine(
        Offset(s.width * 0.5 + i * s.width * 0.035, s.height * 0.52),
        Offset(s.width * 0.5 + i * s.width * 0.22, s.height),
        furrow,
      );
    }
    // سور
    final post = Paint()..color = const Color(0xFF9A7A4A).withValues(alpha: 0.75);
    for (var i = 0; i < 9; i++) {
      final x = i * s.width / 8;
      canvas.drawRect(Rect.fromLTWH(x, s.height * 0.44, 4, s.height * 0.08), post);
    }
    canvas.drawLine(
      Offset(0, s.height * 0.465),
      Offset(s.width, s.height * 0.465),
      Paint()
        ..color = const Color(0xFF9A7A4A).withValues(alpha: 0.6)
        ..strokeWidth = 2,
    );
  }

  /// ملاهي: عجلة كبيرة وأعلام ملوّنة على خط متدلّي.
  void _amusement(Canvas canvas, Size s, ShlaPalette p) {
    // عجلة
    final c = Offset(s.width * 0.72, s.height * 0.30);
    final r = s.width * 0.26;
    final metal = Paint()
      ..color = const Color(0xFFFF7BC0).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    canvas.drawCircle(c, r, metal);
    canvas.drawCircle(c, r * 0.18, metal);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final edge = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      canvas.drawLine(c, edge, metal);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: edge, width: 12, height: 10),
          const Radius.circular(3),
        ),
        Paint()..color = const Color(0xFFFFD93D).withValues(alpha: 0.8),
      );
    }
    // حامل
    canvas.drawLine(
      c,
      Offset(c.dx, s.height * 0.62),
      Paint()
        ..color = const Color(0xFF6B4A8A)
        ..strokeWidth = 5,
    );
    // أعلام
    final cord = Path()
      ..moveTo(0, s.height * 0.06)
      ..quadraticBezierTo(s.width * 0.5, s.height * 0.15, s.width, s.height * 0.05);
    canvas.drawPath(
      cord,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    const flagColors = [0xFFFF7BC0, 0xFFFFD93D, 0xFF7FE0C0, 0xFF9BB8F0, 0xFFFF9A6A];
    for (var i = 0; i < 9; i++) {
      final t = i / 8;
      final x = s.width * t;
      final y = s.height * (0.06 + 0.09 * (1 - (2 * t - 1) * (2 * t - 1)));
      final flag = Path()
        ..moveTo(x - 9, y)
        ..lineTo(x + 9, y)
        ..lineTo(x, y + 16)
        ..close();
      canvas.drawPath(
        flag,
        Paint()..color = Color(flagColors[i % flagColors.length]).withValues(alpha: 0.85),
      );
    }
    // أرضية بنور
    canvas.drawRect(
      Rect.fromLTWH(0, s.height * 0.90, s.width, s.height * 0.10),
      Paint()..color = const Color(0xFF120A22).withValues(alpha: 0.7),
    );
    for (var i = 0; i < 10; i++) {
      canvas.drawCircle(
        Offset(s.width * (0.05 + i * 0.10), s.height * 0.945),
        2.4,
        Paint()..color = const Color(0xFFFFD93D).withValues(alpha: 0.5),
      );
    }
  }

  /// فاتح: ورق دافي، شبكة نقط خفيفة، وهالتين.
  void _cream(Canvas canvas, Size s, ShlaPalette p) {
    final r = Offset.zero & s;
    canvas.drawCircle(
      Offset(s.width * 0.85, s.height * 0.08),
      s.width * 0.7,
      Paint()
        ..shader = RadialGradient(colors: [
          p.accent.withValues(alpha: 0.10),
          p.accent.withValues(alpha: 0.0),
        ]).createShader(r),
    );
    canvas.drawCircle(
      Offset(s.width * 0.1, s.height * 0.85),
      s.width * 0.6,
      Paint()
        ..shader = RadialGradient(colors: [
          p.tilePastels[2].withValues(alpha: 0.10),
          p.tilePastels[2].withValues(alpha: 0.0),
        ]).createShader(r),
    );
    final dot = Paint()..color = p.ink.withValues(alpha: 0.035);
    for (var y = 12.0; y < s.height; y += 26) {
      for (var x = 12.0; x < s.width; x += 26) {
        canvas.drawCircle(Offset(x, y), 1.1, dot);
      }
    }
  }

  /// ليلي: سما ونجوم وأفق متوهّج وتلال.
  void _night(Canvas canvas, Size s, ShlaPalette p) {
    final rect = Offset.zero & s;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, 0.95),
          radius: 1.1,
          colors: [
            const Color(0xFF6B4BA8).withValues(alpha: 0.42),
            const Color(0xFF3B2B63).withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );
    final rnd = math.Random(7);
    for (var i = 0; i < 70; i++) {
      final x = rnd.nextDouble() * s.width;
      final y = rnd.nextDouble() * s.height * 0.72;
      final rr = 0.5 + rnd.nextDouble() * 1.2;
      canvas.drawCircle(
        Offset(x, y),
        rr,
        Paint()..color = Colors.white.withValues(alpha: 0.15 + rnd.nextDouble() * 0.55),
      );
    }
    for (var i = 0; i < 5; i++) {
      final x = s.width * (0.12 + i * 0.19);
      final y = s.height * (0.10 + (i % 3) * 0.13);
      _sparkle(canvas, Offset(x, y), 3.2 + (i % 2) * 1.6, Colors.white);
    }
    // القمر
    final moon = Offset(s.width * 0.80, s.height * 0.10);
    canvas.drawCircle(
      moon,
      26,
      Paint()
        ..shader = RadialGradient(colors: [
          Colors.white.withValues(alpha: 0.30),
          Colors.white.withValues(alpha: 0.0),
        ]).createShader(Rect.fromCircle(center: moon, radius: 26)),
    );
    canvas.drawCircle(moon, 9, Paint()..color = const Color(0xFFFFF6E0).withValues(alpha: 0.92));
    // التلال
    final hill = Path()
      ..moveTo(0, s.height * 0.86)
      ..quadraticBezierTo(s.width * 0.25, s.height * 0.78, s.width * 0.5, s.height * 0.85)
      ..quadraticBezierTo(s.width * 0.78, s.height * 0.92, s.width, s.height * 0.83)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(hill, Paint()..color = const Color(0xFF0C0918).withValues(alpha: 0.55));
  }

  /// نيون: شبكة منظورية وهج.
  void _neon(Canvas canvas, Size s, ShlaPalette p) {
    final rect = Offset.zero & s;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.9),
          radius: 1.2,
          colors: [
            const Color(0xFF00E5FF).withValues(alpha: 0.16),
            const Color(0xFF00E5FF).withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );
    final horizon = s.height * 0.62;
    final vp = Offset(s.width / 2, horizon);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFF00E5FF).withValues(alpha: 0.18);
    for (var i = -6; i <= 6; i++) {
      canvas.drawLine(vp, Offset(s.width / 2 + i * s.width * 0.22, s.height), line);
    }
    var y = horizon + 8;
    var gap = 8.0;
    while (y < s.height) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y), line);
      gap *= 1.35;
      y += gap;
    }
    canvas.drawRect(
      Rect.fromLTWH(0, s.height * 0.74, s.width, s.height * 0.26),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFFF3DA6).withValues(alpha: 0.0),
            const Color(0xFFFF3DA6).withValues(alpha: 0.14),
          ],
        ).createShader(Rect.fromLTWH(0, s.height * 0.74, s.width, s.height * 0.26)),
    );
  }

  /// صحراء: شمس وهجيرة وكثبان.
  void _desert(Canvas canvas, Size s, ShlaPalette p) {
    final rect = Offset.zero & s;
    final sun = Offset(s.width * 0.78, s.height * 0.12);
    canvas.drawCircle(
      sun,
      s.width * 0.42,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFC46B).withValues(alpha: 0.45),
          const Color(0xFFFFC46B).withValues(alpha: 0.0),
        ]).createShader(Rect.fromCircle(center: sun, radius: s.width * 0.42)),
    );
    canvas.drawCircle(sun, 30, Paint()..color = const Color(0xFFFFE0A3).withValues(alpha: 0.55));
    final dune1 = Path()
      ..moveTo(0, s.height * 0.80)
      ..quadraticBezierTo(s.width * 0.35, s.height * 0.70, s.width * 0.68, s.height * 0.81)
      ..quadraticBezierTo(s.width * 0.86, s.height * 0.87, s.width, s.height * 0.80)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(dune1, Paint()..color = const Color(0xFFD9A96A).withValues(alpha: 0.45));
    final dune2 = Path()
      ..moveTo(0, s.height * 0.90)
      ..quadraticBezierTo(s.width * 0.30, s.height * 0.82, s.width * 0.60, s.height * 0.90)
      ..quadraticBezierTo(s.width * 0.84, s.height * 0.96, s.width, s.height * 0.88)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(dune2, Paint()..color = const Color(0xFFB9813F).withValues(alpha: 0.40));
  }

  /// بحر: عمق وأشعة ضوء.
  void _sea(Canvas canvas, Size s, ShlaPalette p) {
    final rect = Offset.zero & s;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.1, -1.0),
          radius: 1.1,
          colors: [
            const Color(0xFFBDEBF3).withValues(alpha: 0.55),
            const Color(0xFFBDEBF3).withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );
    for (var i = 0; i < 6; i++) {
      final x = s.width * (0.05 + i * 0.18);
      final w = s.width * 0.10;
      final path = Path()
        ..moveTo(x, 0)
        ..lineTo(x + w, 0)
        ..lineTo(x + w + s.width * 0.30, s.height)
        ..lineTo(x + s.width * 0.22, s.height)
        ..close();
      canvas.drawPath(path, Paint()..color = Colors.white.withValues(alpha: 0.055));
    }
    final wave = Path()
      ..moveTo(0, s.height * 0.88)
      ..quadraticBezierTo(s.width * 0.3, s.height * 0.84, s.width * 0.55, s.height * 0.89)
      ..quadraticBezierTo(s.width * 0.8, s.height * 0.94, s.width, s.height * 0.87)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(wave, Paint()..color = const Color(0xFF0B4A5C).withValues(alpha: 0.16));
  }

  /// ذهبي: رخام وعروق دهب وفينييت.
  void _royal(Canvas canvas, Size s, ShlaPalette p) {
    final rect = Offset.zero & s;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.9, -0.9),
          radius: 1.2,
          colors: [
            const Color(0xFFFFC233).withValues(alpha: 0.20),
            const Color(0xFFFFC233).withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );
    final vein = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0xFFFFD873).withValues(alpha: 0.16);
    for (var i = 0; i < 5; i++) {
      final y0 = s.height * (0.15 + i * 0.17);
      final path = Path()
        ..moveTo(-20, y0)
        ..cubicTo(
          s.width * 0.3, y0 - s.height * 0.05,
          s.width * 0.6, y0 + s.height * 0.06,
          s.width + 20, y0 - s.height * 0.02,
        );
      canvas.drawPath(path, vein);
    }
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          radius: 1.0,
          colors: [
            Colors.transparent,
            const Color(0xFF0E0A18).withValues(alpha: 0.45),
          ],
          stops: const [0.62, 1.0],
        ).createShader(rect),
    );
  }


  /// تحت الماء: فقاعات وشعاب وضوء من فوق.
  void _ocean(Canvas canvas, Size s, ShlaPalette p) {
    final rect = Offset.zero & s;
    for (var i = 0; i < 3; i++) {
      final c = Offset(s.width * (0.2 + i * 0.3), -s.height * 0.05);
      canvas.drawCircle(
        c,
        s.width * 0.45,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFF9FF3FF).withValues(alpha: 0.16),
            const Color(0xFF9FF3FF).withValues(alpha: 0.0),
          ]).createShader(Rect.fromCircle(center: c, radius: s.width * 0.45)),
      );
    }
    final rnd = math.Random(21);
    for (var i = 0; i < 16; i++) {
      final o = Offset(
        rnd.nextDouble() * s.width,
        rnd.nextDouble() * s.height * 0.9,
      );
      final r = 3 + rnd.nextDouble() * 12;
      canvas.drawCircle(
        o,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Colors.white.withValues(alpha: 0.14 + rnd.nextDouble() * 0.16),
      );
      canvas.drawCircle(
        o + Offset(-r * 0.3, -r * 0.35),
        r * 0.22,
        Paint()..color = Colors.white.withValues(alpha: 0.22),
      );
    }
    final reef = Path()
      ..moveTo(0, s.height * 0.90)
      ..quadraticBezierTo(s.width * 0.18, s.height * 0.84, s.width * 0.36, s.height * 0.91)
      ..quadraticBezierTo(s.width * 0.58, s.height * 0.98, s.width * 0.74, s.height * 0.89)
      ..quadraticBezierTo(s.width * 0.9, s.height * 0.83, s.width, s.height * 0.92)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(reef, Paint()..color = const Color(0xFF02121A).withValues(alpha: 0.65));
    for (var i = 0; i < 5; i++) {
      final x = s.width * (0.08 + i * 0.22);
      final path = Path()
        ..moveTo(x, s.height)
        ..quadraticBezierTo(x + 14, s.height * 0.92, x - 8, s.height * 0.86);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF1E7A6E).withValues(alpha: 0.35),
      );
    }
  }

  /// الفضاء: كوكب بحلقة، سديم، ونجوم.
  void _space(Canvas canvas, Size s, ShlaPalette p) {
    final rect = Offset.zero & s;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.7, 0.6),
          radius: 1.0,
          colors: [
            const Color(0xFF7B4BFF).withValues(alpha: 0.16),
            const Color(0xFF7B4BFF).withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );
    final rnd = math.Random(99);
    for (var i = 0; i < 90; i++) {
      canvas.drawCircle(
        Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height),
        0.5 + rnd.nextDouble() * 1.1,
        Paint()..color = Colors.white.withValues(alpha: 0.2 + rnd.nextDouble() * 0.6),
      );
    }
    // كوكب بحلقة
    final planet = Offset(s.width * 0.80, s.height * 0.10);
    final pr = s.width * 0.16;
    canvas.save();
    canvas.translate(planet.dx, planet.dy);
    canvas.rotate(-0.35);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: pr * 3.1, height: pr * 0.85),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = const Color(0xFFC9A7FF).withValues(alpha: 0.30),
    );
    canvas.restore();
    canvas.drawCircle(
      planet,
      pr * 1.9,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFC9A7FF).withValues(alpha: 0.22),
          const Color(0xFFC9A7FF).withValues(alpha: 0.0),
        ]).createShader(Rect.fromCircle(center: planet, radius: pr * 1.9)),
    );
    canvas.drawCircle(
      planet,
      pr,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xFF6B45B8), const Color(0xFF1A1030)],
        ).createShader(Rect.fromCircle(center: planet, radius: pr)),
    );
    // مذنّب
    canvas.drawLine(
      Offset(s.width * 0.05, s.height * 0.42),
      Offset(s.width * 0.42, s.height * 0.30),
      Paint()
        ..strokeWidth = 1.6
        ..shader = LinearGradient(colors: [
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.55),
        ]).createShader(Rect.fromLTWH(s.width * 0.05, s.height * 0.30, s.width * 0.37, s.height * 0.12)),
    );
  }

  /// معبد قديم: أعمدة منقوشة ومشاعل وأرضية حجر.
  void _temple(Canvas canvas, Size s, ShlaPalette p) {
    final colW = s.width * 0.16;
    for (var i = 0; i < 7; i++) {
      final x = i * colW - 4;
      canvas.drawRect(
        Rect.fromLTWH(x, 0, colW - 6, s.height * 0.84),
        Paint()..color = const Color(0xFFC9AE7E).withValues(alpha: i.isEven ? 0.45 : 0.22),
      );
      // حزام محفور
      for (var k = 0; k < 3; k++) {
        final y = s.height * (0.12 + k * 0.26);
        canvas.drawRect(
          Rect.fromLTWH(x, y, colW - 6, 3),
          Paint()..color = const Color(0xFF8A6A3C).withValues(alpha: 0.35),
        );
      }
    }
    // مشعلين
    for (final fx in [0.12, 0.88]) {
      final c = Offset(s.width * fx, s.height * 0.44);
      canvas.drawCircle(
        c,
        s.width * 0.22,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFFFFB24D).withValues(alpha: 0.35),
            const Color(0xFFFFB24D).withValues(alpha: 0.0),
          ]).createShader(Rect.fromCircle(center: c, radius: s.width * 0.22)),
      );
      canvas.drawCircle(c, 4, Paint()..color = const Color(0xFFFFD98A));
    }
    // أرضية
    canvas.drawRect(
      Rect.fromLTWH(0, s.height * 0.84, s.width, s.height * 0.16),
      Paint()..color = const Color(0xFFB9995F).withValues(alpha: 0.45),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, s.height * 0.84, s.width, 4),
      Paint()..color = const Color(0xFF7A5C2E).withValues(alpha: 0.45),
    );
  }

  /// بركان: شقوق نار وحمم وبركان في الآخر.
  void _lava(Canvas canvas, Size s, ShlaPalette p) {
    final rect = Offset.zero & s;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, 0.85),
          radius: 1.1,
          colors: [
            const Color(0xFFFF6A1F).withValues(alpha: 0.30),
            const Color(0xFFFF6A1F).withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );
    // شقوق
    final crack = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 9
      ..color = const Color(0xFFFF6A1F).withValues(alpha: 0.16);
    final lines = <List<Offset>>[
      [Offset(0.05, 0.30), Offset(0.22, 0.36), Offset(0.34, 0.31)],
      [Offset(0.70, 0.14), Offset(0.80, 0.22), Offset(0.96, 0.19)],
      [Offset(0.10, 0.62), Offset(0.26, 0.66), Offset(0.38, 0.60)],
      [Offset(0.62, 0.55), Offset(0.74, 0.62), Offset(0.92, 0.57)],
    ];
    for (final l in lines) {
      final path = Path()..moveTo(l[0].dx * s.width, l[0].dy * s.height);
      for (var i = 1; i < l.length; i++) {
        path.lineTo(l[i].dx * s.width, l[i].dy * s.height);
      }
      canvas.drawPath(path, glow);
      canvas.drawPath(path, crack
        ..strokeWidth = 2.2
        ..color = const Color(0xFFFFB067).withValues(alpha: 0.55));
    }
    // بركان
    final volc = Path()
      ..moveTo(s.width * 0.22, s.height)
      ..lineTo(s.width * 0.44, s.height * 0.74)
      ..lineTo(s.width * 0.56, s.height * 0.74)
      ..lineTo(s.width * 0.78, s.height)
      ..close();
    canvas.drawPath(volc, Paint()..color = const Color(0xFF120706).withValues(alpha: 0.85));
    canvas.drawCircle(
      Offset(s.width * 0.50, s.height * 0.74),
      s.width * 0.10,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFB067).withValues(alpha: 0.55),
          const Color(0xFFFFB067).withValues(alpha: 0.0),
        ]).createShader(Rect.fromCircle(
          center: Offset(s.width * 0.50, s.height * 0.74),
          radius: s.width * 0.10,
        )),
    );
    // حمم طايرة
    final rnd = math.Random(5);
    for (var i = 0; i < 30; i++) {
      canvas.drawCircle(
        Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height * 0.7),
        0.8 + rnd.nextDouble() * 1.8,
        Paint()
          ..color = const Color(0xFFFFC46B)
              .withValues(alpha: 0.20 + rnd.nextDouble() * 0.45),
      );
    }
  }

  /// بكسل: مربعات ٨ بكسل، سما منقّطة، شمس مربعة، وأرضية سلالم.
  void _pixel(Canvas canvas, Size s, ShlaPalette p) {
    const u = 8.0;
    final cols = (s.width / u).ceil();
    final rows = (s.height / u).ceil();
    final sky = Paint()..color = const Color(0xFF243463).withValues(alpha: 0.55);
    final sky2 = Paint()..color = const Color(0xFF2E3F75).withValues(alpha: 0.45);
    for (var y = 0; y < rows * 0.55; y++) {
      for (var x = 0; x < cols; x++) {
        if ((x + y).isEven) {
          canvas.drawRect(Rect.fromLTWH(x * u, y * u, u, u), sky);
        } else if ((x * 3 + y) % 5 == 0) {
          canvas.drawRect(Rect.fromLTWH(x * u, y * u, u, u), sky2);
        }
      }
    }
    // شمس بكسل
    final sun = Offset(s.width * 0.78, s.height * 0.12);
    for (var dy = -3; dy <= 3; dy++) {
      for (var dx = -3; dx <= 3; dx++) {
        if (dx * dx + dy * dy <= 9) {
          canvas.drawRect(
            Rect.fromLTWH(sun.dx + dx * u, sun.dy + dy * u, u, u),
            Paint()..color = const Color(0xFFFFD93D).withValues(alpha: 0.92),
          );
        }
      }
    }
    // تلال بكسل على خط الأرض (بتمسك العين تحت)
    final hill = Paint()..color = const Color(0xFF1B2A50);
    for (var h = 0; h < 5; h++) {
      final w = s.width * (0.16 + (h % 2) * 0.06);
      final left = s.width * (h * 0.22) - w * 0.25;
      final top = s.height * (0.74 - (h % 3) * 0.03);
      for (var k = 0; k < 4; k++) {
        canvas.drawRect(
          Rect.fromLTWH(left + k * (w / 4), top + k * u, w / 4 + 0.5, s.height),
          hill,
        );
      }
    }
    // أرضية سلالم
    final ground = Paint()..color = const Color(0xFF16203C);
    for (var step = 0; step < 4; step++) {
      final y = s.height * (0.80 + step * 0.05);
      final inset = s.width * (0.06 * step);
      canvas.drawRect(Rect.fromLTWH(inset, y, s.width - inset * 2, s.height), ground);
    }
    // سحاب بكسل
    for (final c in [
      Offset(s.width * 0.18, s.height * 0.22),
      Offset(s.width * 0.55, s.height * 0.32),
    ]) {
      for (var i = 0; i < 4; i++) {
        canvas.drawRect(
          Rect.fromLTWH(c.dx + i * u, c.dy, u, u),
          Paint()..color = Colors.white.withValues(alpha: 0.12),
        );
      }
    }
  }

  /// مدينة ٢٠٩٠: أبراج منوّرة ووهج أفق.
  void _city(Canvas canvas, Size s, ShlaPalette p) {
    final rect = Offset.zero & s;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, 0.9),
          radius: 1.0,
          colors: [
            const Color(0xFF4FD1FF).withValues(alpha: 0.18),
            const Color(0xFF4FD1FF).withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );
    final heights = [0.34, 0.52, 0.28, 0.62, 0.40, 0.72, 0.30, 0.56, 0.36];
    final w = s.width / heights.length;
    final tower = Paint()..color = const Color(0xFF0A1428).withValues(alpha: 0.92);
    final window = Paint()..color = const Color(0xFF7FE7FF).withValues(alpha: 0.35);
    for (var i = 0; i < heights.length; i++) {
      final h = s.height * heights[i];
      final left = i * w + 1;
      canvas.drawRect(Rect.fromLTWH(left, s.height - h, w - 2, h), tower);
      for (var y = s.height - h + 8; y < s.height - 6; y += 12) {
        for (var x = left + 4; x < left + w - 6; x += 9) {
          if (((x + y) ~/ 9).isEven) {
            canvas.drawRect(Rect.fromLTWH(x, y, 4, 5), window);
          }
        }
      }
    }
    // خطوط طيران
    for (var i = 0; i < 3; i++) {
      final y = s.height * (0.18 + i * 0.09);
      canvas.drawLine(
        Offset(s.width * 0.1, y + 10),
        Offset(s.width * 0.9, y),
        Paint()
          ..strokeWidth = 1.6
          ..shader = LinearGradient(colors: [
            const Color(0xFF4FD1FF).withValues(alpha: 0.0),
            const Color(0xFF4FD1FF).withValues(alpha: 0.45),
            const Color(0xFF4FD1FF).withValues(alpha: 0.0),
          ]).createShader(Rect.fromLTWH(s.width * 0.1, y, s.width * 0.8, 10)),
      );
    }
  }

  void _sparkle(Canvas canvas, Offset p, double r, Color color) {
    final path = Path()
      ..moveTo(p.dx, p.dy - r)
      ..quadraticBezierTo(p.dx + r * 0.18, p.dy - r * 0.18, p.dx + r, p.dy)
      ..quadraticBezierTo(p.dx + r * 0.18, p.dy + r * 0.18, p.dx, p.dy + r)
      ..quadraticBezierTo(p.dx - r * 0.18, p.dy + r * 0.18, p.dx - r, p.dy)
      ..quadraticBezierTo(p.dx - r * 0.18, p.dy - r * 0.18, p.dx, p.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.85));
  }

  @override
  bool shouldRepaint(_WorldPainter old) => old.theme.id != theme.id;
}

/// مادة الكروت لكل ثيم: ورق، زجاج، رمل، معدن.
class ShlaSurfaces {
  static ShlaTheme get _t => ThemeService.current.value;

  /// [solid] forces a fully opaque surface: anything that has other content
  /// directly behind it (a result overlay over a game board, for example)
  /// must not let that content show through the card.
  static BoxDecoration card({double radius = 24, bool solid = false}) =>
      cardFor(_t, radius: radius, solid: solid);

  /// نفس شكل الكارت لكن لثيم معيّن مش لازم يكون الثيم الحالي: المتجر
  /// بيعرض معاينة حقيقية لكل ثيم، فمحتاج يرسم كارت كل ثيم بلوحته هو.
  static BoxDecoration cardFor(ShlaTheme t, {double radius = 24, bool solid = false}) {
    final p = t.p;
    final br = BorderRadius.circular(radius);
    switch (t.id) {
      case 'night':
        return BoxDecoration(
          color: p.surface.withValues(alpha: solid ? 1.0 : 0.80),
          borderRadius: br,
          border: Border.all(color: Colors.white.withValues(alpha: solid ? 0.16 : 0.10), width: 1.2),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.40), blurRadius: 20, offset: const Offset(0, 10)),
          ],
        );
      case 'neon':
        return BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              p.surface.withValues(alpha: solid ? 1.0 : 0.95),
              p.bg2.withValues(alpha: solid ? 1.0 : 0.95),
            ],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.28), width: 1.2),
          boxShadow: [
            BoxShadow(color: const Color(0xFF00E5FF).withValues(alpha: 0.14), blurRadius: 18, offset: const Offset(0, 6)),
          ],
        );
      case 'desert':
        return BoxDecoration(
          color: p.surface,
          borderRadius: br,
          border: Border.all(color: const Color(0xFFCBA96F), width: 1.6),
          boxShadow: [
            BoxShadow(color: const Color(0xFF8A5A2B).withValues(alpha: 0.18), blurRadius: 14, offset: const Offset(0, 7)),
          ],
        );
      case 'sea':
        return BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, const Color(0xFFF2FBFD)],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFAED6DE), width: 1.4),
          boxShadow: [
            BoxShadow(color: const Color(0xFF0B4A5C).withValues(alpha: 0.14), blurRadius: 16, offset: const Offset(0, 8)),
          ],
        );
      case 'royal':
        return BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [p.surface, p.bg2],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFFFC233).withValues(alpha: 0.45), width: 1.4),
          boxShadow: [
            BoxShadow(color: const Color(0xFFFFC233).withValues(alpha: 0.12), blurRadius: 20, offset: const Offset(0, 8)),
          ],
        );
      case 'ocean':
        return BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              p.surface.withValues(alpha: solid ? 1.0 : 0.92),
              const Color(0xFF06222F),
            ],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFF35E0D0).withValues(alpha: 0.30), width: 1.2),
          boxShadow: [
            BoxShadow(color: const Color(0xFF35E0D0).withValues(alpha: 0.10), blurRadius: 18, offset: const Offset(0, 8)),
          ],
        );
      case 'space':
        return BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [const Color(0xFF181233), const Color(0xFF0B0820)],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFC9A7FF).withValues(alpha: 0.32), width: 1.2),
          boxShadow: [
            BoxShadow(color: const Color(0xFFC9A7FF).withValues(alpha: 0.12), blurRadius: 20, offset: const Offset(0, 8)),
          ],
        );
      case 'temple':
        return BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [const Color(0xFFF7ECD6), const Color(0xFFEADCC0)],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFB08E58), width: 2),
          boxShadow: [
            BoxShadow(color: const Color(0xFF6B4A1E).withValues(alpha: 0.22), blurRadius: 12, offset: const Offset(0, 6)),
          ],
        );
      case 'lava':
        return BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [const Color(0xFF321814), const Color(0xFF1C0C0A)],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFFF7A2F).withValues(alpha: 0.34), width: 1.4),
          boxShadow: [
            BoxShadow(color: const Color(0xFFFF7A2F).withValues(alpha: 0.16), blurRadius: 18, offset: const Offset(0, 8)),
          ],
        );
      case 'pixel':
        return BoxDecoration(
          color: const Color(0xFF1B2547),
          borderRadius: BorderRadius.circular(0),
          border: Border.all(color: const Color(0xFF4A5C96), width: 3),
        );
      case 'city':
        return BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [const Color(0xFF1A2647), const Color(0xFF0D1428)],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFF4FD1FF).withValues(alpha: 0.26), width: 1.2),
          boxShadow: [
            BoxShadow(color: const Color(0xFF4FD1FF).withValues(alpha: 0.12), blurRadius: 20, offset: const Offset(0, 8)),
          ],
        );
      case 'rain':
        return BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [const Color(0xFF1E2E3C), const Color(0xFF111C26)],
          ),
          borderRadius: br,
          border: Border.all(color: Colors.white.withValues(alpha: 0.14), width: 1.2),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8)),
          ],
        );
      case 'snow':
        return BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFFFFF), Color(0xFFEAF4FC)],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFB7D6EA), width: 1.6),
          boxShadow: [
            BoxShadow(color: const Color(0xFF7FB0D0).withValues(alpha: 0.22), blurRadius: 16, offset: const Offset(0, 7)),
          ],
        );
      case 'jungle':
        return BoxDecoration(
          color: p.surface,
          borderRadius: br,
          border: Border.all(color: const Color(0xFF7FD98A).withValues(alpha: 0.28), width: 1.4),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.38), blurRadius: 18, offset: const Offset(0, 8)),
          ],
        );
      case 'library':
        return BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [const Color(0xFF3A2718), const Color(0xFF26180F)],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFC89B5A).withValues(alpha: 0.45), width: 1.3),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.42), blurRadius: 18, offset: const Offset(0, 8)),
          ],
        );
      case 'market':
        return BoxDecoration(
          color: const Color(0xFF3A1D0C),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFFFB14E).withValues(alpha: 0.42), width: 1.6),
          boxShadow: [
            BoxShadow(color: const Color(0xFFFFB14E).withValues(alpha: 0.12), blurRadius: 18, offset: const Offset(0, 8)),
          ],
        );
      case 'brass':
        return BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF3A2E1C), Color(0xFF241C12)],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFD9A441).withValues(alpha: 0.40), width: 1.5),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.40), blurRadius: 16, offset: const Offset(0, 8)),
          ],
        );
      case 'cafe':
        return BoxDecoration(
          color: const Color(0xFF2E2116),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFC98A4B).withValues(alpha: 0.38), width: 1.4),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.40), blurRadius: 18, offset: const Offset(0, 8)),
          ],
        );
      case 'stadium':
        return BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF14301F), Color(0xFF0B1C12)],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFF6FE08A).withValues(alpha: 0.30), width: 1.3),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.38), blurRadius: 18, offset: const Offset(0, 8)),
          ],
        );
      case 'classroom':
        return BoxDecoration(
          color: const Color(0xFFFFFDF7),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFCFC7B4), width: 1.8),
          boxShadow: [
            BoxShadow(color: const Color(0xFF8A7A50).withValues(alpha: 0.16), blurRadius: 14, offset: const Offset(0, 6)),
          ],
        );
      case 'beach':
        return BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFFFFF), Color(0xFFFFF6E6)],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFE3D2B4), width: 1.8),
          boxShadow: [
            BoxShadow(color: const Color(0xFF2E8FB8).withValues(alpha: 0.16), blurRadius: 16, offset: const Offset(0, 7)),
          ],
        );
      case 'farm':
        return BoxDecoration(
          color: const Color(0xFFFFFFFF),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFC9DCB2), width: 1.8),
          boxShadow: [
            BoxShadow(color: const Color(0xFF4E8B3A).withValues(alpha: 0.16), blurRadius: 16, offset: const Offset(0, 7)),
          ],
        );
      case 'amusement':
        return BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2A1848), Color(0xFF1A1030)],
          ),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFFF7BC0).withValues(alpha: 0.42), width: 1.4),
          boxShadow: [
            BoxShadow(color: const Color(0xFFFF7BC0).withValues(alpha: 0.16), blurRadius: 20, offset: const Offset(0, 8)),
          ],
        );
      case 'glass':
        return BoxDecoration(
          color: Colors.white.withValues(alpha: solid ? 1.0 : 0.72),
          borderRadius: br,
          border: Border.all(color: Colors.white.withValues(alpha: solid ? 1.0 : 0.85), width: 1.4),
          boxShadow: [
            BoxShadow(color: const Color(0xFF1D3B57).withValues(alpha: 0.12), blurRadius: 26, offset: const Offset(0, 12)),
          ],
        );
      case 'stars':
        return BoxDecoration(
          color: p.surface.withValues(alpha: solid ? 1.0 : 0.86),
          borderRadius: br,
          border: Border.all(color: const Color(0xFFFFD86B).withValues(alpha: solid ? 0.30 : 0.20), width: 1.2),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 22, offset: const Offset(0, 10)),
          ],
        );
      case 'sakura':
        return BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(radius * 1.35),
          border: Border.all(color: const Color(0xFFF2A9C6), width: 1.6),
          boxShadow: [
            BoxShadow(color: const Color(0xFFE85C8A).withValues(alpha: 0.16), blurRadius: 20, offset: const Offset(0, 9)),
          ],
        );
      case 'reef':
        return BoxDecoration(
          color: p.surface,
          borderRadius: br,
          border: Border.all(color: const Color(0xFF7FD8E6), width: 1.8),
          boxShadow: [
            BoxShadow(color: const Color(0xFF0E7C8C).withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 8)),
          ],
        );
      case 'steam':
        return BoxDecoration(
          color: p.surface,
          borderRadius: br,
          border: Border.all(color: const Color(0xFFD3CAB6), width: 2.2),
          boxShadow: const [
            BoxShadow(color: Color(0x22394B43), blurRadius: 14, offset: Offset(0, 6)),
          ],
        );
      case 'andalusi':
        return BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(radius * 0.55),
          border: Border.all(color: const Color(0xFF1F5E52), width: 2.4),
          boxShadow: [
            BoxShadow(color: const Color(0xFFC0562B).withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, 7)),
          ],
        );
      default:
        return BoxDecoration(
          color: p.surface,
          borderRadius: br,
          border: Border.all(color: p.border, width: 2),
        );
    }
  }
}
