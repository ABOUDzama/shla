import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/pet_sfx.dart';
import 'frame_align.dart';

/// مشهد البيت المتحرك: فرفوش وأصحابه في الصالة.
///
/// الأنيميشن كله دالة في الزمن (`t` بالثواني): نفس اللحظة بتطلع نفس الفريم،
/// عشان الهارنس يقدر يصوّر فيديو فريم-بفريم من غير أي تأخير حقيقي.
/// الجسم بيتحرك من فريمات كاملة (fr_idle*, fr_blink, fr_hi, fr_laugh,
/// fl_*) — مفيش قص لصورة واحدة، ومفيش طبقات بتتحرك لوحدها. الحركة الناعمة
/// بتيجي من تبديل الفريمات بسرعة كفاية + تحويل الجسم (مشي، نطة، ميل).
class FarfoushHouseScene extends StatefulWidget {
  const FarfoushHouseScene({super.key, required this.t, this.friends = 3});

  /// زمن المشهد بالثواني.
  final double t;

  /// كام صاحب يظهر: ٠ فرفوش لوحده، ١ بطة، ٢ +بومة، ٣ +بطريق.
  final int friends;

  /// طول المشهد الكامل. النهاية زي البداية (فرفوش لوحده في النص) عشان
  /// الـloop يقفل من غير قطع.
  static const double duration = 16.0;

  /// مكان الشباك: منه بييجي النور، وعلى أساسه بيقع الظل.
  static const double lightX = 0.82;

  static const List<_Actor> cast = <_Actor>[
    // ── فرفوش ───────────────────────────────────────────────────────────
    _Actor(
      skin: '',
      size: 0.46,
      floorY: 0.90,
      beats: <_Beat>[
        _Beat(0.0, 1.4, _Pose.idle, atX: 0.50),
        _Beat(1.4, 2.7, _Pose.walk, fromX: 0.50, toX: 0.40),
        _Beat(2.7, 3.4, _Pose.wave, atX: 0.40),
        _Beat(3.4, 4.6, _Pose.laugh, atX: 0.40),
        _Beat(4.6, 8.4, _Pose.idle, atX: 0.40),
        _Beat(8.4, 9.6, _Pose.wave, atX: 0.40),
        _Beat(9.6, 11.4, _Pose.idle, atX: 0.40),
        _Beat(11.4, 12.6, _Pose.laugh, atX: 0.40),
        _Beat(12.6, 14.2, _Pose.idle, atX: 0.40),
        _Beat(14.2, 15.4, _Pose.walk, fromX: 0.40, toX: 0.50),
        _Beat(15.4, 16.0, _Pose.idle, atX: 0.50),
      ],
      blinks: <double>[0.8, 5.5, 6.3, 10.2, 10.9, 13.0, 13.7, 15.6],
    ),
    // ── البطة: بتدخل من الشمال ──────────────────────────────────────────
    _Actor(
      skin: 'duck',
      size: 0.29,
      floorY: 0.845,
      beats: <_Beat>[
        _Beat(1.8, 3.4, _Pose.walk, fromX: -0.10, toX: 0.16),
        _Beat(3.4, 11.4, _Pose.idle, atX: 0.16),
        _Beat(11.4, 12.6, _Pose.laugh, atX: 0.16),
        _Beat(12.6, 13.9, _Pose.idle, atX: 0.16),
        _Beat(13.9, 14.9, _Pose.walk, fromX: 0.16, toX: -0.14),
      ],
      blinks: <double>[4.2, 5.1, 6.6, 8.0, 9.4, 10.5, 13.2],
    ),
    // ── البومة: بتطير وتقف على ضهر الكنبة ───────────────────────────────
    _Actor(
      skin: 'owl',
      size: 0.27,
      floorY: 0.545,
      beats: <_Beat>[
        _Beat(
          4.6,
          6.2,
          _Pose.fly,
          fromX: 1.15,
          toX: 0.44,
          fromY: 0.12,
          toY: 0.545,
        ),
        _Beat(6.2, 11.4, _Pose.idle, atX: 0.44),
        _Beat(11.4, 12.6, _Pose.laugh, atX: 0.44),
        _Beat(12.6, 13.6, _Pose.idle, atX: 0.44),
        _Beat(
          13.6,
          14.8,
          _Pose.fly,
          fromX: 0.44,
          toX: 1.18,
          fromY: 0.545,
          toY: 0.08,
        ),
      ],
      blinks: <double>[6.8, 7.6, 9.2, 10.4, 13.2],
    ),
    // ── البطريق: بيدخل من اليمين بخطوة متمايلة ──────────────────────────
    _Actor(
      skin: 'penguin',
      size: 0.31,
      floorY: 0.845,
      beats: <_Beat>[
        _Beat(6.4, 8.4, _Pose.waddle, fromX: 1.14, toX: 0.84),
        _Beat(8.4, 11.4, _Pose.idle, atX: 0.84),
        _Beat(11.4, 12.6, _Pose.laugh, atX: 0.84),
        _Beat(12.6, 13.8, _Pose.idle, atX: 0.84),
        _Beat(13.8, 14.9, _Pose.waddle, fromX: 0.84, toX: 1.16),
      ],
      blinks: <double>[9.0, 9.8, 10.9, 13.1],
    ),
  ];

  @override
  State<FarfoushHouseScene> createState() => _FarfoushHouseSceneState();
}

/// حالة المشهد: بتحفظ لحظة الدوس على كل شخصية عشان تطلع ردة فعل
/// (نطة + ضحك + قلوب طالعة). الدوسة بترجع لوحدها بعد ١.٢ ثانية.
class _FarfoushHouseSceneState extends State<FarfoushHouseScene> {
  static const double _reactDur = 1.2;

  /// ترتيب الشخصية في المشهد ← لحظة المشهد اللي اتلعب فيها.
  final Map<int, double> _reactAt = <int, double>{};

  /// مكان كل شخصية على الشاشة من آخر رسم — بيه بنعرف مين اللي اتلعب عليه.
  final List<Rect> _hits = <Rect>[];

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final shown = <_Actor>[
      FarfoushHouseScene.cast.first,
      ...FarfoushHouseScene.cast.skip(1).take(widget.friends.clamp(0, 3)),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final h = c.maxHeight;
        _hits
          ..clear()
          ..addAll(List<Rect>.filled(shown.length, Rect.zero));
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _tapAt(d.localPosition),
          child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Image.asset(
              'assets/pet_house/room_living.webp',
              fit: BoxFit.cover,
            ),
            // ضوء الشباك بيدخل وبيتنفّس ببطء.
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.62, -0.62),
                    radius: 1.15,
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
            // الأبعد الأول، عشان اللي قدام يغطي اللي ورا.
            ...shown.asMap().entries.map(
              (e) => _actorWidget(e.value, w, h, e.key, t),
            ),
          ],
          ),
        );
      },
    );
  }

  /// دوسة على الشاشة: لو وقعت على شخصية، بنسجّل لحظة ردة فعلها.
  void _tapAt(Offset p) {
    for (var i = _hits.length - 1; i >= 0; i--) {
      if (_hits[i].contains(p)) {
        setState(() => _reactAt[i] = widget.t);
        _reactSound(i);
        return;
      }
    }
  }

  /// صوت كل شخصية لما تدوس عليها — كل واحد صوته مختلف.
  void _reactSound(int i) {
    final shown = <_Actor>[
      FarfoushHouseScene.cast.first,
      ...FarfoushHouseScene.cast.skip(1).take(widget.friends.clamp(0, 3)),
    ];
    if (i < 0 || i >= shown.length) return;
    switch (shown[i].skin) {
      case 'duck':
        PetSfx.chirp();
        break;
      case 'owl':
        PetSfx.dryWhoosh();
        break;
      case 'penguin':
        PetSfx.gulp();
        break;
      default:
        PetSfx.laugh();
    }
  }

  Widget _actorWidget(_Actor a, double w, double h, int i, double t) {
    var s = a.resolve(t);

    // ردة الفعل: نطة صغيرة + فريم الضحك + قلوب، وبتخف مع الوقت.
    final rs = _reactAt[i];
    double? rk;
    if (rs != null) {
      final d = t - rs;
      if (d >= 0 && d < _reactDur) rk = d / _reactDur;
    }
    if (rk != null) {
      final hop = math.sin(rk * math.pi);
      s = _PoseState(
        frame: '${a.root}/fr_laugh.webp',
        frameName: 'fr_laugh',
        x: s.x,
        y: s.y,
        lift: s.lift + 0.05 * hop,
        scale: 1.0 + 0.05 * hop,
        tilt: s.tilt + 0.06 * math.sin(rk * math.pi * 2),
        airHeight: s.airHeight + 0.05 * hop,
      );
    }
    final size = w * a.size;
    final cx = w * s.x;
    // محاذاة الفريم: فريمات الريج مش كلها بنفس المقاس بالظبط، فمن غير
    // التصحيح الوقوف بيرفّ (الطير بيكبر ويصغر فريم ورا فريم).
    final (alignScale, alignDy) = FrameAlign.forFrame(a.skin, s.frameName);
    final feetY = h * (s.y ?? a.floorY) - h * s.lift - alignDy * size;

    if (i < _hits.length) {
      _hits[i] = Rect.fromLTWH(
        cx - size / 2,
        feetY - size * 0.94,
        size,
        size,
      );
    }

    // الظل: بيتبع الجسم على الأرض بالمسافة (بيزح معاه وبيميل بعيد عن
    // الشباك كل ما بعد عنها)، وبيخف ويصغر لما ينط أو يطير.
    final away = (s.x - FarfoushHouseScene.lightX);
    final air = s.airHeight;
    final shadowCx = cx + w * away * 0.26;
    final shadowW = size * (0.60 + 0.55 * away.abs() + 1.2 * air);
    final shadowH = size * (0.085 + 0.10 * air);
    final shadowAlpha = (0.40 - 0.18 * air).clamp(0.08, 0.44);

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Positioned(
          left: shadowCx - shadowW / 2,
          top: h * a.floorY - shadowH / 2,
          width: shadowW,
          height: shadowH,
          child: _SoftOval(
            color: const Color(0xFF000000).withValues(alpha: shadowAlpha),
            blur: shadowH * 0.55,
          ),
        ),
        Positioned(
          left: cx - size / 2,
          // الفريم فيه حوالي ٦٪ فراغ تحت الرجل، فبننزّل الصورة شوية عشان
          // الرجل تلمس خط الأرض بالظبط.
          top: feetY - size * 0.94,
          width: size,
          height: size,
          child: Transform.rotate(
            angle: s.tilt,
            alignment: Alignment.bottomCenter,
            child: Transform.scale(
              scale: s.scale * alignScale,
              alignment: Alignment.bottomCenter,
              child: Image.asset(
                s.frame,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
        if (rk != null)
          Positioned(
            left: cx - size / 2,
            top: feetY - size * 1.04 - size * 0.30 * math.sin(rk * math.pi),
            width: size,
            height: size * 0.45,
            child: IgnorePointer(child: CustomPaint(painter: _Hearts(rk))),
          ),
      ],
    );
  }
}

/// قلوب صغيرة طالعة فوق الشخصية لما تدوس عليها.
class _Hearts extends CustomPainter {
  _Hearts(this.k);

  /// ٠ أول الدوسة ← ١ آخرها.
  final double k;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = (1 - k).clamp(0.0, 1.0);
    if (fade <= 0.02) return;
    final paint = Paint()
      ..color = const Color(0xFFFF5C7A).withValues(alpha: 0.9 * fade);
    const spots = <List<double>>[
      <double>[0.30, 0.62, 0.85],
      <double>[0.52, 0.34, 1.0],
      <double>[0.72, 0.66, 0.72],
    ];
    for (final sp in spots) {
      final r = size.shortestSide * 0.11 * sp[2];
      final dy = -size.height * 0.45 * k * sp[2];
      _heart(
        canvas,
        Offset(size.width * sp[0], size.height * sp[1] + dy),
        r,
        paint,
      );
    }
  }

  void _heart(Canvas canvas, Offset c, double r, Paint p) {
    final path = Path()
      ..moveTo(c.dx, c.dy + r * 0.8)
      ..cubicTo(
        c.dx - r * 1.7,
        c.dy - r * 0.35,
        c.dx - r * 0.45,
        c.dy - r * 1.3,
        c.dx,
        c.dy - r * 0.30,
      )
      ..cubicTo(
        c.dx + r * 0.45,
        c.dy - r * 1.3,
        c.dx + r * 1.7,
        c.dy - r * 0.35,
        c.dx,
        c.dy + r * 0.8,
      )
      ..close();
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_Hearts old) => old.k != k;
}

/// لقطة الجسم في لحظة: فريم كامل + مكانه وتحويله.
class _PoseState {
  const _PoseState({
    required this.frame,
    required this.frameName,
    required this.x,
    required this.y,
    required this.lift,
    required this.scale,
    required this.tilt,
    required this.airHeight,
  });

  final String frame;

  /// اسم الفريم من غير المسار (لمحاذاة الوقوف).
  final String frameName;
  final double x;

  /// خط الأرض اللي الجسم واقف عليه (ممكن يتغير في الطيران).
  final double? y;

  /// ارتفاع الجسم عن خط أرضه، بنسبة من طول الشاشة.
  final double lift;
  final double scale;
  final double tilt;

  /// ارتفاع حقيقي عن الأرض (للظل)، نسبة من طول الشاشة.
  final double airHeight;
}

enum _Pose { idle, walk, waddle, fly, wave, laugh }

class _Beat {
  const _Beat(
    this.start,
    this.end,
    this.pose, {
    this.atX,
    this.fromX,
    this.toX,
    this.fromY,
    this.toY,
  });

  final double start;
  final double end;
  final _Pose pose;
  final double? atX;
  final double? fromX;
  final double? toX;
  final double? fromY;
  final double? toY;

  double get x0 => fromX ?? atX ?? 0.5;
  double get x1 => toX ?? atX ?? 0.5;
}

class _Actor {
  const _Actor({
    required this.skin,
    required this.size,
    required this.floorY,
    required this.beats,
    required this.blinks,
  });

  final String skin;
  final double size;
  final double floorY;
  final List<_Beat> beats;

  /// لحظات الرمشة (ثانية من بداية المشهد). الرمشة بتظهر بس وهو واقف،
  /// عشان مايتحولش لوضع تاني في نص المشي.
  final List<double> blinks;

  /// فرفوش بيرسم من نسخة نضيفة من فريماته: الأصلية فيها بقعة فاتحة مرسومة
  /// تحت رجله (من توليد الأرت)، وعلى أرضية خشب بتبان كأنها بقعة نور.
  /// النسخة دي نفس الفريمات بالحرف، بس من غير البقعة.
  String get root => skin.isEmpty
      ? 'assets/pet_house/farfoush_clean'
      : 'assets/mascot_skins/$skin/rig/frames';

  /// فريمات الخطو/الرفرفة بالترتيب — عشرة مش تلاتة: ده اللي بيمنع المشي
  /// إنه يبان سلايد شو.
  static const List<String> stepCycle = <String>[
    'fl_up',
    'fl_up45',
    'fl_mid',
    'fl_dn45',
    'fl_down',
    'fl_dnback',
    'fl_recback',
    'fl_reclow',
    'fl_rec45',
    'fl_rechi',
  ];

  /// التنفّس: خمس فريمات، ٤٠٠ مللي للفريم = دورة كاملة في ثانيتين.
  static const double breathHold = 0.40;

  /// الرمشة بتقعد حوالي ١٥٠ مللي.
  static const double blinkHold = 0.15;

  /// نبضة الخطوة: أبطأ من رفرفة الجناح، عشان الرجل تبان بترفع وتنزل.
  static const double _stepHold = 0.34;
  static const double _flapHold = 0.08;
  static const double _waddleHold = 0.46;

  _Beat beatAt(double t) {
    for (final b in beats) {
      if (t >= b.start && t < b.end) return b;
    }
    return t < beats.first.start ? beats.first : beats.last;
  }

  _PoseState resolve(double t) {
    final b = beatAt(t);
    final local = t - b.start;
    final span = b.end - b.start;

    // المكان: الحركة بين نقطتين بنعومة (ease in-out).
    double x;
    double y;
    if (b.pose == _Pose.fly) {
      final k = ((local / span).clamp(0.0, 1.0));
      final e = k * k * (3 - 2 * k);
      x = b.x0 + (b.x1 - b.x0) * e;
      y = (b.fromY ?? floorY) + ((b.toY ?? floorY) - (b.fromY ?? floorY)) * e;
    } else {
      final k = ((local / span).clamp(0.0, 1.0));
      final e = k * k * (3 - 2 * k);
      x = b.x0 + (b.x1 - b.x0) * e;
      y = floorY;
    }

    String frame;
    late String frameName;
    double scale = 1.0;
    double tilt = 0.0;
    double lift = 0.0;
    double air = 0.0;

    switch (b.pose) {
      case _Pose.idle:
        final blink = blinks.any((bt) => t >= bt && t < bt + blinkHold);
        if (blink) {
          frameName = 'fr_blink';
        } else {
          final i = (local / breathHold).floor() % 5 + 1;
          frameName = 'fr_idle$i';
        }
        frame = '$root/$frameName.webp';
        // تنفّس: الجسم بيكبر ويصغر ١.٥٪ مع دورة الفريمات، مش ثابت.
        scale = 1.0 + 0.015 * math.sin(local / 2.0 * math.pi * 2 / 1.0);
        break;
      case _Pose.wave:
        frameName = 'fr_hi';
        frame = '$root/fr_hi.webp';
        // الإيد بتترفع وتنزل مع ثبات الجسم.
        tilt = 0.02 * math.sin(local * 2 * math.pi / 0.7);
        lift = 0.004 * math.sin(local * 2 * math.pi / 0.35).abs();
        break;
      case _Pose.laugh:
        frameName = 'fr_laugh';
        frame = '$root/fr_laugh.webp';
        // نطتين صغيرين على الضحك.
        final hop = math.sin(local * 2 * math.pi / 0.6).abs();
        lift = 0.030 * hop;
        air = 0.030 * hop;
        tilt = 0.03 * math.sin(local * 2 * math.pi / 0.6);
        break;
      case _Pose.walk:
      case _Pose.waddle:
        // المشي على الأرض بجسم واقف (الجناح مش مفتوح): فريمات الوقوف +
        // خطوة كاملة لكل نبضة — الجسم بيطلع في قوس وينزل، وبيتمايل مع
        // اتجاه الحركة. كل ده في الكود، مش قص صورة.
        final waddle = b.pose == _Pose.waddle;
        final step = waddle ? _waddleHold : _stepHold;
        final stepIndex = (local / step).floor();
        final k = (local / step) - stepIndex;
        frameName = stepIndex.isEven ? 'fr_idle1' : 'fr_idle3';
        frame = '$root/$frameName.webp';
        final dir = (b.x1 - b.x0).sign;
        // قوس الخطوة: نص الفريم طالع ونصه نازل، والجسم مايل شوية في
        // اتجاه المشي — ده اللي بيتشاف كخطوة مش كإنزلاق.
        lift = (waddle ? 0.014 : 0.022) * math.sin(k * math.pi);
        tilt = dir * (0.05 + 0.05 * math.sin(k * math.pi));
        scale = 1.0 - 0.016 * math.sin(k * math.pi);
        if (waddle) {
          // البطريق بيتمايل شمال ويمين مع كل خطوة.
          tilt += 0.09 * math.sin(stepIndex * math.pi);
          lift += 0.003 * math.sin(k * math.pi * 2).abs();
        }
        break;
      case _Pose.fly:
        final i = (local / _flapHold).floor() % stepCycle.length;
        frameName = stepCycle[i];
        frame = '$root/$frameName.webp';
        final k = ((local / span).clamp(0.0, 1.0));
        // قوس: بيطلع فوق الأول وبعدين ينزل على المكان.
        lift = 0.10 * math.sin(k * math.pi);
        air = 0.10 * math.sin(k * math.pi) + 0.05;
        tilt = -0.06 * math.sin(k * math.pi);
        break;
    }

    return _PoseState(
      frame: frame,
      frameName: frameName,
      x: x,
      y: y,
      lift: lift,
      scale: scale,
      tilt: tilt,
      airHeight: air,
    );
  }
}

/// بيضاوي ناعم (ظل) — التدرّج في BoxDecoration بيرسم دايرة على أقصر ضلع،
/// فبيدّي نقطة صغيرة بدل بيضاوي. الرسم هنا بياخد شكل المستطيل كله.
class _SoftOval extends StatelessWidget {
  const _SoftOval({required this.color, required this.blur});
  final Color color;
  final double blur;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _SoftOvalPainter(color, blur));
}

class _SoftOvalPainter extends CustomPainter {
  _SoftOvalPainter(this.color, this.blur);
  final Color color;
  final double blur;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    canvas.drawOval(
      Rect.fromLTWH(0, 0, size.width, size.height),
      paint,
    );
  }

  @override
  bool shouldRepaint(_SoftOvalPainter old) =>
      old.color != color || old.blur != blur;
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
      final x = size.width * (0.15 + 0.7 * ((math.sin(seed) + 1) / 2)) +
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
