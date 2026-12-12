import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// الشكليات: ٦ إطارات للبروفايل و٨ ألقاب عربية.
///
/// الإطارات مش دوائر ملونة: كل واحد ليه مادة ودرجة لمعان واسم، عشان يبقى
/// حاجة تتحب تتحط، مش سواتش. والرسمة واحدة هنا وبتتستخدم في المتجر
/// والبروفايل بنفس الشكل.
class AvatarFrame {
  final String id;
  final String name;

  /// ألوان الحلقة بالترتيب (بتتعمل sweep gradient = لمعان معدن).
  final List<Color> stops;
  final Color glow;
  final bool sparkle;
  final String rarity;

  const AvatarFrame(
    this.id,
    this.name, {
    required this.stops,
    required this.glow,
    required this.rarity,
    this.sparkle = false,
  });
}

const List<AvatarFrame> kAvatarFrames = <AvatarFrame>[
  AvatarFrame('gold', 'ذهبي',
      stops: [Color(0xFF8A5A00), Color(0xFFFFE9A8), Color(0xFFFFC233),
        Color(0xFFFFF3C4), Color(0xFFD98E14), Color(0xFF8A5A00)],
      glow: Color(0xFFFFC233), rarity: 'أسطوري', sparkle: true),
  AvatarFrame('neon', 'نيون',
      stops: [Color(0xFF00E5FF), Color(0xFF7B5CFF), Color(0xFFFF3DA6),
        Color(0xFF00E5FF)],
      glow: Color(0xFF00E5FF), rarity: 'نادر'),
  AvatarFrame('emerald', 'زمردي',
      stops: [Color(0xFF0B5F45), Color(0xFF5BE8B0), Color(0xFF0E7C5A),
        Color(0xFF9CF7D2), Color(0xFF0B5F45)],
      glow: Color(0xFF35C99E), rarity: 'نادر'),
  AvatarFrame('sunset', 'غروب',
      stops: [Color(0xFFFF8A5C), Color(0xFFFFC233), Color(0xFFFF5F8D),
        Color(0xFFFF8A5C)],
      glow: Color(0xFFFF8A5C), rarity: 'مميز'),
  AvatarFrame('royal', 'ملكي',
      stops: [Color(0xFF3A1D6E), Color(0xFF9B7EDE), Color(0xFFE6D6FF),
        Color(0xFF6B45B8), Color(0xFF3A1D6E)],
      glow: Color(0xFF9B7EDE), rarity: 'أسطوري', sparkle: true),
  AvatarFrame('ice', 'جليدي',
      stops: [Color(0xFF8FC4FF), Color(0xFFFFFFFF), Color(0xFFBBD9FF),
        Color(0xFF5B9BFF), Color(0xFF8FC4FF)],
      glow: Color(0xFF7FB8FF), rarity: 'مميز'),
];

AvatarFrame? frameById(String? id) {
  for (final f in kAvatarFrames) {
    if (f.id == id) return f;
  }
  return null;
}

/// لقب: شكل ولون وأيقونة، بيقعد تحت الاسم زي الستاتس في بروفايل حقيقي.
class ProfileTitle {
  final String label;
  final IconData icon;
  final List<Color> colors;

  const ProfileTitle(this.label, this.icon, this.colors);
}

const List<ProfileTitle> kTitles = <ProfileTitle>[
  ProfileTitle('زعيم الشلة', Icons.workspace_premium_rounded,
      [Color(0xFFB8860B), Color(0xFFFFC233)]),
  ProfileTitle('ملك الألاعيب', Icons.style_rounded,
      [Color(0xFF4A2E9E), Color(0xFF9B7EDE)]),
  ProfileTitle('الحكيم', Icons.lightbulb_rounded,
      [Color(0xFF1F5FBF), Color(0xFF4D8DFF)]),
  ProfileTitle('الجدع', Icons.shield_rounded,
      [Color(0xFF0E7C5A), Color(0xFF35C99E)]),
  ProfileTitle('نجم السهرة', Icons.star_rounded,
      [Color(0xFFD98200), Color(0xFFFFC233)]),
  ProfileTitle('محلل الخناقات', Icons.forum_rounded,
      [Color(0xFFB5451F), Color(0xFFFF8A5C)]),
  ProfileTitle('الفرفوش', Icons.auto_awesome_rounded,
      [Color(0xFFB0246B), Color(0xFFFF6FA5)]),
  ProfileTitle('أسطورة الحارة', Icons.local_fire_department_rounded,
      [Color(0xFF8E1B1B), Color(0xFFFF5A5A)]),
];

List<String> get kProfileTitles =>
    [for (final t in kTitles) t.label];

ProfileTitle titleByLabel(String? label) {
  for (final t in kTitles) {
    if (t.label == label) return t;
  }
  return kTitles.first;
}

/// حلقة الإطار: طبقات، مش دائرة ملونة.
///
/// الشريط نفسه له حافة غامقة (عمق)، ولمعة معدن (sweep)، ونقش محفور،
/// وجواهر على الجهات الأربع في الأسطوري، ولمعة داخلية، وقوس ضوء فوق.
/// النُدرة بتغيّر المادة: الأسطوري تقيل وبجواهر، النادر عليه تقسيمات،
/// والمميز شريط رفيع هادي. الفرق لازم يبان على ٦٠ بكسل.
class FrameRing extends StatelessWidget {
  final AvatarFrame frame;
  final double size;
  final Widget child;

  const FrameRing({
    super.key,
    required this.frame,
    required this.size,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final inner = size * _FramePainter.innerScaleFor(frame);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _FramePainter(frame),
          ),
          SizedBox(
            width: inner,
            height: inner,
            child: ClipOval(child: child),
          ),
        ],
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  final AvatarFrame frame;

  _FramePainter(this.frame);

  static bool _isLegend(String r) => r == 'أسطوري';
  static bool _isRare(String r) => r == 'نادر';

  static double _bandFraction(String rarity) =>
      _isLegend(rarity) ? 0.115 : (_isRare(rarity) ? 0.094 : 0.072);

  /// نسبة قطر الصورة جوه الإطار.
  static double innerScaleFor(AvatarFrame f) =>
      1 - _bandFraction(f.rarity) * 2.15;

  static Color _shift(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness + amount).clamp(0.0, 1.0)).toColor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final outer = s / 2;
    final legend = _isLegend(frame.rarity);
    final rare = _isRare(frame.rarity);
    final band = s * _bandFraction(frame.rarity);
    final ringR = outer - band * 0.62;
    final rect = Rect.fromCircle(center: c, radius: outer);

    // ١. ضوء ورا الإطار
    canvas.drawCircle(
      c,
      outer * 0.99,
      Paint()
        ..shader = RadialGradient(colors: [
          frame.glow.withValues(alpha: legend ? 0.50 : (rare ? 0.34 : 0.22)),
          frame.glow.withValues(alpha: 0.0),
        ]).createShader(rect)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.045),
    );

    // ٢. حافة خارجية غامقة = عمق
    canvas.drawCircle(
      c,
      ringR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = band * 1.34
        ..color = _shift(frame.stops.first, -0.12),
    );

    // ٣. الشريط: معدن بيلف
    canvas.drawCircle(
      c,
      ringR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = band
        ..shader = SweepGradient(
          colors: [...frame.stops, frame.stops.first],
          transform: const GradientRotation(-0.9),
        ).createShader(rect),
    );

    // ٤. النقش: محفور في الأسطوري، تقسيمات في النادر
    if (legend) {
      final tick = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = band * 0.10
        ..color = Colors.black.withValues(alpha: 0.13);
      for (var i = 0; i < 24; i++) {
        final a = i * (math.pi * 2 / 24);
        final d = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(
          c + d * (ringR - band * 0.50),
          c + d * (ringR + band * 0.50),
          tick,
        );
      }
    } else if (rare) {
      final seg = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = band * 0.42
        ..color = Colors.white.withValues(alpha: 0.26);
      for (var i = 0; i < 12; i += 2) {
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: ringR),
          i * (math.pi * 2 / 12),
          math.pi * 2 / 12,
          false,
          seg,
        );
      }
    }

    // ٥. جواهر على الجهات الأربع
    if (legend) {
      for (var i = 0; i < 4; i++) {
        final a = -math.pi / 2 + i * math.pi / 2;
        final p = c + Offset(math.cos(a), math.sin(a)) * ringR;
        final r = band * 0.80;
        final gem = Path()
          ..moveTo(p.dx, p.dy - r)
          ..lineTo(p.dx + r * 0.85, p.dy)
          ..lineTo(p.dx, p.dy + r)
          ..lineTo(p.dx - r * 0.85, p.dy)
          ..close();
        canvas.drawPath(
          gem,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white,
                _shift(frame.stops[1], 0.22),
                _shift(frame.stops.first, 0.02),
              ],
            ).createShader(Rect.fromCircle(center: p, radius: r)),
        );
        canvas.drawPath(
          gem,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = band * 0.11
            ..color = Colors.black.withValues(alpha: 0.38),
        );
        canvas.drawCircle(
          p + Offset(-r * 0.26, -r * 0.26),
          r * 0.20,
          Paint()..color = Colors.white.withValues(alpha: 0.9),
        );
      }
    }

    // ٦. لمعة داخلية قبل الفاصل
    canvas.drawCircle(
      c,
      outer - band * 1.06,
      Paint()
        ..shader = RadialGradient(
          colors: [
            frame.glow.withValues(alpha: 0.0),
            frame.glow.withValues(alpha: 0.0),
            frame.glow.withValues(alpha: legend ? 0.45 : 0.26),
            frame.glow.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.72, 0.88, 1.0],
        ).createShader(rect),
    );

    // ٧. الفاصل الكريمي
    canvas.drawCircle(
      c,
      outer - band * 1.06,
      Paint()..color = const Color(0xFFFFF6E9),
    );

    // ٨. قوس ضوء على أعلى الشريط
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: ringR - band * 0.16),
      math.pi * 1.12,
      math.pi * 0.58,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = band * 0.20
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(colors: [
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.8),
          Colors.white.withValues(alpha: 0.0),
        ]).createShader(rect),
    );

    // ٨ب. شعرة ضوء على الحد الخارجي، تفصل الإطار عن الخلفية الغامقة
    canvas.drawCircle(
      c,
      outer - band * 0.10,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, s * 0.006)
        ..color = _shift(frame.stops[1], 0.20).withValues(alpha: 0.55),
    );

    // ٩. نجوم على اللامع
    if (frame.sparkle) {
      _star(canvas, c + Offset(outer * 0.60, -outer * 0.74), s * 0.052, s);
      _star(canvas, c + Offset(-outer * 0.72, outer * 0.56), s * 0.038, s);
      _star(canvas, c + Offset(outer * 0.34, outer * 0.84), s * 0.028, s);
    }
  }

  void _star(Canvas canvas, Offset p, double r, double s) {
    final path = Path()
      ..moveTo(p.dx, p.dy - r)
      ..quadraticBezierTo(p.dx + r * 0.16, p.dy - r * 0.16, p.dx + r, p.dy)
      ..quadraticBezierTo(p.dx + r * 0.16, p.dy + r * 0.16, p.dx, p.dy + r)
      ..quadraticBezierTo(p.dx - r * 0.16, p.dy + r * 0.16, p.dx - r, p.dy)
      ..quadraticBezierTo(p.dx - r * 0.16, p.dy - r * 0.16, p.dx, p.dy - r)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.004),
    );
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.frame.id != frame.id;
}

/// شارة اللقب: شكل ولون مش شيب رمادي.
class TitleBadge extends StatelessWidget {
  final ProfileTitle title;
  final double scale;

  const TitleBadge({super.key, required this.title, this.scale = 1});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: 10 * scale, vertical: 5 * scale),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: title.colors,
        ),
        borderRadius: BorderRadius.circular(20 * scale),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: title.colors.last.withValues(alpha: 0.45),
            blurRadius: 10 * scale,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(title.icon, size: 13 * scale, color: Colors.white),
          SizedBox(width: 4 * scale),
          Text(
            title.label,
            style: TextStyle(
              fontSize: 12 * scale,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              fontFamily: 'Cairo',
              fontFamilyFallback: const ['Noto Color Emoji'],
            ),
          ),
        ],
      ),
    );
  }
}

Uint8List base64ToBytes(String data) => base64Decode(data);
