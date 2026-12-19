import 'dart:math' as math;

import 'package:flutter/material.dart';

/// مشهد البيت المتحرك: فرفوش عايش في الصالة.
///
/// الأنيميشن كله دالة في الزمن (`t` بالثواني): نفس اللحظة بتطلع نفس الفريم،
/// عشان الهارنس يقدر يصوّر فيديو فريم-بفريم من غير أي تأخير حقيقي.
/// الجسم بيتحرك من فريمات كاملة (fr_idle*, fr_blink, fr_hi, fr_laugh,
/// fl_*) — مفيش قص لصورة واحدة، ومفيش طبقات بتتحرك لوحدها.
class FarfoushHouseScene extends StatelessWidget {
  const FarfoushHouseScene({super.key, required this.t});

  /// زمن المشهد بالثواني.
  final double t;

  static const String _frames = 'assets/mascot_rig/frames';

  /// طول المشهد الكامل.
  static const double duration = 8.0;

  /// جدول الحركة: كل مرحلة ليها بداية ونهاية، والانتقال بينهم بنعومة.
  static const List<_Beat> beats = <_Beat>[
    _Beat(0.0, 1.3, _Pose.idle),
    _Beat(1.3, 2.7, _Pose.walk, fromX: 0.30, toX: 0.62),
    _Beat(2.7, 3.5, _Pose.wave),
    _Beat(3.5, 5.1, _Pose.laugh),
    _Beat(5.1, 6.6, _Pose.walk, fromX: 0.62, toX: 0.38, flip: true),
    _Beat(6.6, 8.0, _Pose.idle),
  ];

  static _Beat beatAt(double t) {
    for (final b in beats) {
      if (t >= b.start && t < b.end) return b;
    }
    return beats.last;
  }

  /// فريم الجسم في لحظة معينة + تحويله.
  static String frameAt(double t, {required bool blink}) {
    final b = beatAt(t);
    final local = t - b.start;
    switch (b.pose) {
      case _Pose.walk:
        // دورة رفرفة/خطو ١٢ فريم في الثانية.
        const cycle = <String>['fl_down', 'fl_mid', 'fl_up', 'fl_mid'];
        return '${_frames}/${cycle[(local * 12).floor() % cycle.length]}.webp';
      case _Pose.wave:
        return '${_frames}/fr_hi.webp';
      case _Pose.laugh:
        return '${_frames}/fr_laugh.webp';
      case _Pose.idle:
        if (blink) return '${_frames}/fr_blink.webp';
        // تنفّس: ٥ فريمات على ٦ فريم/ثانية.
        return '${_frames}/fr_idle${(local * 6).floor() % 5 + 1}.webp';
    }
  }

  static bool blinking(double t) {
    // رمشة قصيرة كل ~٣ ثواني، على مرحلتين.
    final phase = t % 3.1;
    return phase > 2.86 && phase < 3.0;
  }

  static double xAt(double t) {
    final b = beatAt(t);
    if (b.fromX == null) {
      // ثبات في مكانه آخر نقطة وصلها.
      final prev = beats.where((e) => e.end <= b.start).toList();
      if (prev.isEmpty) return 0.46;
      return prev.last.toX ?? prev.last.fromX ?? 0.46;
    }
    final k = ((t - b.start) / (b.end - b.start)).clamp(0.0, 1.0);
    final eased = k * k * (3 - 2 * k);
    return b.fromX! + (b.toX! - b.fromX!) * eased;
  }

  @override
  Widget build(BuildContext context) {
    final blink = blinking(t);
    final b = beatAt(t);
    final frame = frameAt(t, blink: blink);
    final x = xAt(t);

    // تنفّس: تكبير/تصغير خفيف جدًا في الوقوف.
    final breath = b.pose == _Pose.idle
        ? 1.0 + 0.012 * math.sin(t * math.pi * 2 / 2.4)
        : 1.0;
    // قفزة صغيرة وقت الضحك، ورفرفة وقت المشي.
    final hop = b.pose == _Pose.laugh
        ? 0.035 * math.sin(((t - b.start) / 0.5) * math.pi).abs()
        : 0.0;
    final walkBob = b.pose == _Pose.walk
        ? 0.012 * math.sin(t * math.pi * 12).abs()
        : 0.0;

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final h = c.maxHeight;
        final floorY = h * 0.84;
        final size = w * 0.46;
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Image.asset(
              'assets/pet_house/room_living.webp',
              fit: BoxFit.cover,
            ),
            // ضوء الصبح بيدخل من الشباك وبيتنفّس ببطء.
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.55, -0.55),
                    radius: 1.1,
                    colors: <Color>[
                      const Color(0xFFFFE7B0).withValues(
                        alpha: 0.20 + 0.10 * math.sin(t * 0.9),
                      ),
                      const Color(0x00000000),
                    ],
                  ),
                ),
              ),
            ),
            // تراب في الهوا بيتحرك مع الوقت.
            IgnorePointer(child: CustomPaint(painter: _Motes(t))),
            Positioned(
              left: w * x - size / 2,
              top: floorY - size * (0.92 - hop - walkBob),
              child: SizedBox(
                width: size,
                height: size,
                child: Opacity(
                  opacity: 1,
                  child: Image.asset(
                    frame,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
            ),
            // ظل على الأرض بيصغر ويكبر مع القفزة.
            Positioned(
              left: w * x - size * 0.22,
              top: floorY - size * 0.02,
              child: Container(
                width: size * 0.44,
                height: size * 0.07,
                decoration: BoxDecoration(
                  color: const Color(0x33000000).withValues(
                    alpha: 0.18 - hop * 2,
                  ),
                  borderRadius: BorderRadius.circular(size),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

enum _Pose { idle, walk, wave, laugh }

class _Beat {
  const _Beat(
    this.start,
    this.end,
    this.pose, {
    this.fromX,
    this.toX,
    this.flip = false,
  });
  final double start;
  final double end;
  final _Pose pose;
  final double? fromX;
  final double? toX;
  final bool flip;
}

/// ذرات تراب صغيرة بتطفو في ضوء الشباك.
class _Motes extends CustomPainter {
  _Motes(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x33FFE9B8);
    for (var i = 0; i < 26; i++) {
      final seed = i * 37.0;
      final speed = 0.02 + (i % 5) * 0.006;
      final y = (size.height * ((seed / 97 + t * speed) % 1.0));
      final x = size.width *
          (0.15 + 0.7 * ((math.sin(seed) + 1) / 2)) +
          math.sin(t * 0.6 + seed) * 12;
      paint.color = const Color(0x33FFE9B8).withValues(
        alpha: 0.10 + 0.06 * math.sin(t * 1.3 + seed),
      );
      canvas.drawCircle(Offset(x, y), 1.6 + (i % 3) * 0.7, paint);
    }
  }

  @override
  bool shouldRepaint(_Motes old) => old.t != t;
}
