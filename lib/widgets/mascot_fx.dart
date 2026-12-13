import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Emoji effects around the mascot.
///
/// Every particle is a small shaded object, not a glyph: a gradient sampled
/// from the mascot's own palette, one specular spot lit from the same side as
/// him, and a soft contact shadow so it sits in the scene instead of floating.
/// The overlay is a separate widget laid over the mascot, never part of the
/// body image.
enum MascotFx {
  hearts,
  stars,
  confetti,
  sweat,
  zzz,
  question,
  exclamation,
  anger,
  sparkles,
}

/// The mascot's own colours, sampled from the approved master.
class MascotPalette {
  static const blue = Color(0xFF1176FB);
  static const deepBlue = Color(0xFF0157D8);
  static const yellow = Color(0xFFFFE76D);
  static const red = Color(0xFFED2C29);
  static const pink = Color(0xFFFF9FA8);
  static const orange = Color(0xFFF27530);
  static const green = Color(0xFF7AD379);

  /// Lighter and deeper ends for the gradient on a particle.
  static List<Color> ramp(Color base, double alpha) {
    final hsl = HSLColor.fromColor(base);
    final light = hsl
        .withLightness((hsl.lightness + 0.22).clamp(0.0, 1.0))
        .withSaturation((hsl.saturation + 0.05).clamp(0.0, 1.0))
        .toColor();
    final dark = hsl
        .withLightness((hsl.lightness - 0.20).clamp(0.0, 1.0))
        .toColor();
    return [
      light.withValues(alpha: alpha),
      base.withValues(alpha: alpha),
      dark.withValues(alpha: alpha),
    ];
  }
}


/// The particle sprites: rendered objects, not drawn paths. Loaded once and
/// shared by the in-app effects and the sticker export.
class FxSprites {
  static const Map<String, String> files = {
    'heart': 'assets/fx/heart.webp',
    'heart_pink': 'assets/fx/heart_pink.webp',
    'star': 'assets/fx/star.webp',
    'star_blue': 'assets/fx/star_blue.webp',
    'sparkle': 'assets/fx/sparkle.webp',
    'confetti_a': 'assets/fx/confetti_a.webp',
    'confetti_b': 'assets/fx/confetti_b.webp',
    'confetti_c': 'assets/fx/confetti_c.webp',
    'question': 'assets/fx/question.webp',
    'drop': 'assets/fx/drop.webp',
    'zzz': 'assets/fx/zzz.webp',
    'anger': 'assets/fx/anger.webp',
  };

  static final Map<String, ui.Image> _images = {};

  /// Bumped when a sprite lands, so live painters switch over to it.
  static final ValueNotifier<int> loadedCount = ValueNotifier<int>(0);
  static bool _started = false;

  static ui.Image? get(String name) => _images[name];
  static bool get ready => _images.length == files.length;
  static int get loaded => _images.length;

  static Future<void> load() async {
    if (_started) return;
    _started = true;
    for (final e in files.entries) {
      try {
        final data = await rootBundle.load(e.value);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        final frame = await codec.getNextFrame();
        codec.dispose();
        _images[e.key] = frame.image;
        loadedCount.value = _images.length;
      } catch (_) {
        // A missing sprite only means that particle keeps its drawn shape.
      }
    }
  }
}

class MascotFxOverlay extends StatefulWidget {
  /// فرفوش's height, so every particle can be sized as a share of him.
  final double? mascotHeight;

  const MascotFxOverlay({
    super.key,
    required this.fx,
    this.duration = const Duration(milliseconds: 1300),
    this.onDone,
    this.spread = 1.0,
    this.mascotHeight,
    this.forceDrawn = false,
  });

  /// رسم الورق المرسوم بدل سبrites الصور.
  ///
  /// الكونفيتي في شاشة الفوز بيطلع فاضي على الويب لما بيستخدم الصور، والرسم
  /// المرسوم بيشتغل في نفس المكان — فشاشة الفوز بتطلب المرسوم صريح.
  final bool forceDrawn;

  final MascotFx fx;
  final Duration duration;
  final VoidCallback? onDone;

  /// 1.0 = the normal puff; larger pushes particles further out.
  final double spread;

  @override
  State<MascotFxOverlay> createState() => _MascotFxOverlayState();
}

class _MascotFxOverlayState extends State<MascotFxOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone?.call();
    });

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => ValueListenableBuilder<int>(
            valueListenable: FxSprites.loadedCount,
            builder: (context, _, __) => CustomPaint(
              painter: FxPainter(widget.fx, _c.value, widget.spread,
                  widget.mascotHeight, widget.forceDrawn),
              size: Size.infinite,
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws one frame of an effect. Public so the sticker renderer and the tests
/// use exactly the same particles as the app.
class FxPainter extends CustomPainter {
  FxPainter(this.fx, this.t,
      [this.spread = 1.0, this.mascotHeight, this.forceDrawn = false]);

  final bool forceDrawn;

  /// فرفوش's real height in this painter's units. Particles are sized against
  /// him, so this has to be his height, not the canvas.
  final double? mascotHeight;

  final MascotFx fx;
  final double t;
  final double spread;

  /// Particle sizes as a share of the mascot's height, and how much of the
  /// sprite's PNG frame the object fills (the frames carry padding).
  static const Map<String, double> _frac = {
    'heart': 0.27, 'heart_pink': 0.27, 'star': 0.20, 'star_blue': 0.20,
    'sparkle': 0.18, 'confetti_a': 0.13, 'confetti_b': 0.13,
    'confetti_c': 0.13, 'question': 0.30, 'drop': 0.22, 'zzz': 0.24,
    'anger': 0.20,
  };
  static const Map<String, double> _box = {
    'heart': 0.635, 'heart_pink': 0.635, 'star': 0.824, 'star_blue': 0.824,
    'sparkle': 0.887, 'confetti_a': 0.70, 'confetti_b': 0.70,
    'confetti_c': 0.70, 'question': 0.938, 'drop': 0.95, 'zzz': 0.75,
    'anger': 0.60,
  };

  // dx, dy in mascot heights from the head, delay, size multiplier, sprite
  static const List<List<Object>> _hearts = [
    [-46 / 300, -6 / 300, 0.00, 1.00, 'heart'],
    [44 / 300, 2 / 300, 0.10, 0.90, 'heart_pink'],
    [-20 / 300, -34 / 300, 0.05, 0.78, 'heart'],
    [26 / 300, -40 / 300, 0.18, 0.70, 'heart_pink'],
    [0 / 300, -56 / 300, 0.26, 0.85, 'heart'],
    [-58 / 300, -30 / 300, 0.34, 0.62, 'heart_pink'],
  ];
  static const List<List<Object>> _stars = [
    [-52 / 300, -16 / 300, 0.00, 1.00, 'star'],
    [46 / 300, -8 / 300, 0.08, 0.92, 'star_blue'],
    [-14 / 300, -52 / 300, 0.16, 0.90, 'sparkle'],
    [24 / 300, -58 / 300, 0.24, 0.85, 'star'],
    [-64 / 300, 22 / 300, 0.30, 0.70, 'sparkle'],
    [60 / 300, 26 / 300, 0.36, 0.80, 'star_blue'],
  ];
  // delay, x offset, drop start, fall speed, x drift, size, colour, all in
  // mascot heights; the same numbers the approved video was built from.
  static const List<List<double>> _confettiSpec = [
    [0.188, 119.2, 147.6, 103.5, -16.0, 1.112, 0],
    [0.002, 96.4, 149.7, 118.1, -15.8, 0.934, 1],
    [0.076, -16.5, 120.5, 123.2, 39.6, 1.088, 2],
    [0.187, 146.7, 91.5, 99.6, 9.0, 0.863, 0],
    [0.011, 4.5, 116.6, 145.0, 10.3, 1.004, 1],
    [0.149, -75.7, 71.2, 101.5, 15.4, 0.910, 2],
    [0.111, -148.9, 153.0, 99.3, -18.6, 1.114, 0],
    [0.153, 104.1, 134.0, 134.5, -32.7, 1.012, 1],
    [0.152, 111.4, 106.1, 125.9, -35.3, 0.966, 2],
    [0.097, -104.9, 151.6, 112.8, 38.3, 1.027, 0],
    [0.182, 41.4, 137.6, 99.0, -4.8, 0.922, 1],
    [0.121, -121.0, 166.8, 102.9, 13.7, 0.940, 2],
    [0.262, 48.7, 83.2, 140.7, 35.6, 1.121, 0],
    [0.171, -106.4, 89.2, 145.7, 4.2, 0.904, 1],
    [0.265, 42.5, 127.0, 112.6, -7.1, 0.922, 2],
    [0.011, 112.9, 116.8, 122.9, -14.2, 1.075, 0],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final mh = mascotHeight ?? size.height / 2.4;
    final mw = mh * (356 / 464);
    final mx = (size.width - mw) / 2;
    final my = (size.height - mh) / 2;
    final cx = mx + mw / 2;        // his centre line
    final cy = my + 0.18 * mh;     // his head
    if (!forceDrawn && FxSprites.loaded > 0) {
      _paintSprites(canvas, size, cx, cy, mh, mw, mx);
      return;
    }
    _paintDrawn(canvas, size);
  }

  void _place(Canvas canvas, String name, double x, double y, double side,
      double rot, double alpha, Rect limits) {
    final sprite = FxSprites.get(name);
    if (sprite == null || alpha <= 0.02) return;
    final reach = side / 2 * 1.45;   // a rotated square reaches further
    final px = x.clamp(limits.left + reach, limits.right - reach);
    final py = y.clamp(limits.top + reach, limits.bottom - reach);
    canvas.save();
    canvas.translate(px, py);
    canvas.rotate(rot);
    canvas.scale(1.0, 0.90);         // slight perspective squash
    final paint = Paint()
      ..filterQuality = FilterQuality.high
      ..color = Color.fromRGBO(255, 255, 255, alpha.clamp(0.0, 1.0));
    canvas.drawImageRect(
        sprite,
        Rect.fromLTWH(0, 0, sprite.width.toDouble(), sprite.height.toDouble()),
        Rect.fromCenter(center: Offset.zero, width: side, height: side),
        paint);
    canvas.restore();
  }

  double _sideFor(String name, double mh, double mult) =>
      mh * (_frac[name] ?? 0.20) / (_box[name] ?? 0.80) * mult;

  double _env(double u, double fin, double fout) {
    if (u <= 0 || u >= 1) return 0;
    final a = u < fin ? u / fin : 1.0;
    final b = u > 1 - fout ? (1 - u) / fout : 1.0;
    return (a < b ? a : b).clamp(0.0, 1.0);
  }

  double _back(double x, [double s = 1.7]) {
    final p = (x < 0 ? 0.0 : (x > 1 ? 1.0 : x));
    final q = p - 1;
    return 1 + (s + 1) * q * q * q + s * q * q;
  }

  void _paintSprites(Canvas canvas, Size size, double cx, double cy,
      double mh, double mw, double mx) {
    final all = Rect.fromLTWH(0, 0, size.width, size.height);
    // Confetti stays in his own column: never past his left side, where the
    // card's rounded corner leaves bare background.
    final card = Rect.fromLTRB(mx + mw * 0.02, 0, mx + mw * 1.02, size.height);
    final t = this.t;
    switch (fx) {
      case MascotFx.hearts:
        for (final p in _hearts) {
          final dx = p[0] as double, dy = p[1] as double;
          final delay = p[2] as double, mult = p[3] as double;
          final name = p[4] as String;
          final u = (t - delay) / (1 - delay);
          if (u <= 0 || u >= 1) continue;
          final side = _sideFor(name, mh, mult * (0.55 + 0.55 * _back(u * 2.4)));
          final x = cx + dx * mh * (0.6 + 0.4 * u);
          final y = cy + dy * mh - 46 / 300 * mh * u - 8 / 300 * mh * math.sin(u * 6);
          _place(canvas, name, x, y, side, 0.10 * math.sin(u * 5),
              _env(u, 0.10, 0.42), all);
        }
      case MascotFx.stars:
      case MascotFx.sparkles:
        for (final p in _stars) {
          final dx = p[0] as double, dy = p[1] as double;
          final delay = p[2] as double, mult = p[3] as double;
          final name = p[4] as String;
          final u = (t - delay) / (1 - delay);
          if (u <= 0 || u >= 1) continue;
          final side = _sideFor(name, mh, mult * (0.4 + 0.7 * _back(u * 3.0)));
          final spin = (name == 'sparkle' ? 0.35 : 0.55) * u * (dx > 0 ? 1 : -1);
          final x = cx + dx * mh * (0.7 + 0.3 * u);
          final y = cy + dy * mh - 22 / 300 * mh * u;
          _place(canvas, name, x, y, side, spin, _env(u, 0.08, 0.40), all);
        }
      case MascotFx.confetti:
        const names = ['confetti_a', 'confetti_b', 'confetti_c'];
        for (var i = 0; i < _confettiSpec.length; i++) {
          final c = _confettiSpec[i];
          final delay = c[0];
          final u = (t - delay) / (1 - delay);
          if (u <= 0 || u >= 1) continue;
          final name = names[c[6].toInt()];
          final x = cx + c[1] / 300 * mh + c[4] / 300 * mh * u +
              14 / 300 * mh * math.sin(u * 7 + i);
          final y = cy - c[2] / 300 * mh - 30 / 300 * mh +
              c[3] / 300 * mh * u + 210 / 300 * mh * u * u;
          final side = _sideFor(name, mh, c[5] * (0.5 + 0.6 * _back(u * 4, 1.2)));
          final spin = (i.isEven ? 1 : -1) * (1.8 + 0.4 * (i % 3)) * u;
          _place(canvas, name, x, y, side, spin, _env(u, 0.06, 0.30), card);
        }
      case MascotFx.question:
        final u = t;
        final side = _sideFor('question', mh, 0.4 + 0.7 * _back(u * 2.6));
        _place(canvas, 'question', cx + 4 / 300 * mh,
            cy - 120 / 300 * mh - 12 / 300 * mh * u, side,
            0.10 * math.sin(u * 9), _env(u, 0.08, 0.35), all);
      case MascotFx.zzz:
        for (var i = 0; i < 2; i++) {
          final u = ((t - i * 0.22) / 0.78).clamp(0.0, 1.0);
          if (u <= 0 || u >= 1) continue;
          final side = _sideFor('zzz', mh, 0.8 + 0.25 * i);
          _place(canvas, 'zzz', cx + (0.16 + 0.10 * i) * mh - 0.06 * mh * u,
              cy - (0.10 + 0.22 * u + 0.10 * i) * mh, side, 0.0,
              _env(u, 0.12, 0.35), all);
        }
      case MascotFx.sweat:
        final u = t;
        _place(canvas, 'drop', cx + 0.30 * mh, cy + (0.02 + 0.14 * u) * mh,
            _sideFor('drop', mh, 0.6 + 0.5 * _back(u * 2.4)), 0.0,
            _env(u, 0.10, 0.40), all);
      case MascotFx.anger:
        final u = t;
        _place(canvas, 'anger', cx + 0.26 * mh, cy - 0.10 * mh,
            _sideFor('anger', mh, 0.5 + 0.6 * _back(u * 2.6)), 0.15 * u,
            _env(u, 0.10, 0.40), all);
      case MascotFx.exclamation:
        final u = t;
        _place(canvas, 'star', cx, cy - 0.34 * mh,
            _sideFor('star', mh, 0.5 + 0.6 * _back(u * 2.6)), 0.0,
            _env(u, 0.10, 0.40), all);
    }
  }

  /// The drawn shapes, used only until the sprites finish decoding.
  void _paintDrawn(Canvas canvas, Size size) {
    final rnd = math.Random(fx.index * 7919 + 13);
    final n = switch (fx) {
      MascotFx.hearts => 6,
      MascotFx.stars => 7,
      MascotFx.confetti => 13,
      MascotFx.sweat => 1,
      MascotFx.zzz => 2,
      MascotFx.question => 1,
      MascotFx.exclamation => 1,
      MascotFx.anger => 1,
      MascotFx.sparkles => 6,
    };
    for (var i = 0; i < n; i++) {
      final phase = i / n;
      final local = ((t - phase * 0.16) / 0.84).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final fade = local < 0.12
          ? local / 0.12
          : local > 0.68
              ? (1 - local) / 0.32
              : 1.0;
      final alpha = fade.clamp(0.0, 1.0);
      if (alpha <= 0.02) continue;

      // The canvas is the mascot's layer, wider and taller than he is, and its
      // left band hangs off the screen. Anchor everything to his own box so the
      // burst sits above his head and never leaves the frame.
      final mh = mascotHeight ?? size.height / 2.4;
      final mw = mh * (356 / 464);
      final mx = (size.width - mw) / 2;      // his left edge, in canvas units
      final my = (size.height - mh) / 2;     // his top edge
      final side = rnd.nextBool() ? 1 : -1;
      final baseX = fx == MascotFx.confetti
          ? mx + mw * (0.12 + 0.76 * (i + rnd.nextDouble()) / n)
          : mx + mw * (0.5 + side * (0.10 + rnd.nextDouble() * 0.28));
      final baseY = fx == MascotFx.confetti
          ? my - mh * (0.05 + rnd.nextDouble() * 0.18)
          : my + mh * (0.02 + rnd.nextDouble() * 0.14);
      final driftX = side * mw * 0.10 * local;
      final rise = mh * (0.22 + rnd.nextDouble() * 0.20) * spread;

      double dx = baseX + driftX;
      double dy = baseY - rise * _out(local);
      if (fx == MascotFx.confetti) {
        // gravity: from above his head, falling past him while it spins
        dy = baseY + mh * 0.85 * local * local;
      }

      final grow = _pop(local);
      final rot = (rnd.nextDouble() - 0.5) * 0.5 +
          (fx == MascotFx.confetti ? local * 3.2 * (i.isEven ? 1 : -1) : 0.0);
      final unit = size.shortestSide * (0.0092 + rnd.nextDouble() * 0.0030) * grow;

      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(rot);
      canvas.scale(1.0, 0.90); // slight perspective squash
      switch (fx) {
        case MascotFx.hearts:
          _heart(canvas, unit, MascotPalette.red, alpha);
        case MascotFx.stars:
          _star(canvas, unit, MascotPalette.yellow, alpha);
        case MascotFx.confetti:
          _confetti(canvas, unit, i, alpha);
        case MascotFx.sweat:
          _drop(canvas, unit * 1.15, MascotPalette.blue, alpha);
        case MascotFx.zzz:
          _strokeShape(canvas, unit * (0.8 + i * 0.18), MascotPalette.deepBlue,
              alpha, _zPath);
        case MascotFx.question:
          _strokeShape(canvas, unit * (0.9 + i * 0.1), MascotPalette.orange,
              alpha, _questionPath);
        case MascotFx.exclamation:
          _strokeShape(canvas, unit * 1.1, MascotPalette.yellow, alpha,
              _exclamationPath);
        case MascotFx.anger:
          _strokeShape(canvas, unit * 1.05, MascotPalette.red, alpha,
              _angerPath);
        case MascotFx.sparkles:
          _sparkle(canvas, unit * (0.7 + 0.5 * (1 - local)), alpha);
      }
      canvas.restore();
    }
  }


  // scale in with a small overshoot, then settle
  double _pop(double x) {
    if (x >= 0.24) return 1.0;
    final p = x / 0.24;
    final back = 1.0 + 0.34 * math.sin(p * math.pi);
    return (0.35 + 0.65 * p) * back;
  }

  double _out(double x) => 1 - math.pow(1 - x, 2.4).toDouble();

  // ---------------------------------------------------------------- shapes
  Path _heartPath(double u) => Path()
    ..moveTo(0, 6.4 * u)
    ..cubicTo(-9.6 * u, -1.2 * u, -5.4 * u, -9.6 * u, 0, -4.2 * u)
    ..cubicTo(5.4 * u, -9.6 * u, 9.6 * u, -1.2 * u, 0, 6.4 * u)
    ..close();

  Path _starPath(double u) {
    final p = Path();
    for (var k = 0; k < 10; k++) {
      final r = k.isEven ? 7.4 * u : 3.2 * u;
      final a = -math.pi / 2 + k * math.pi / 5;
      final x = math.cos(a) * r, y = math.sin(a) * r;
      k == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    return p..close();
  }

  Path _dropPath(double u) => Path()
    ..moveTo(0, -7.6 * u)
    ..cubicTo(5.4 * u, -1.4 * u, 6.0 * u, 5.4 * u, 0, 6.0 * u)
    ..cubicTo(-6.0 * u, 5.4 * u, -5.4 * u, -1.4 * u, 0, -7.6 * u)
    ..close();

  Path _zPath(double u) => Path()
    ..moveTo(-4.4 * u, -5.4 * u)
    ..lineTo(4.4 * u, -5.4 * u)
    ..lineTo(-4.4 * u, 5.4 * u)
    ..lineTo(4.4 * u, 5.4 * u);

  Path _questionPath(double u) => Path()
    ..moveTo(-4.2 * u, -3.2 * u)
    ..cubicTo(-4.2 * u, -9.6 * u, 5.2 * u, -9.6 * u, 4.6 * u, -2.8 * u)
    ..cubicTo(4.2 * u, 1.2 * u, 0, 1.6 * u, 0, 5.0 * u);

  Path _exclamationPath(double u) => Path()
    ..moveTo(0, -8.4 * u)
    ..lineTo(0, 3.2 * u);

  Path _angerPath(double u) {
    // the classic cross: four curved strokes meeting at a point
    final p = Path();
    for (var k = 0; k < 4; k++) {
      final a = k * math.pi / 2;
      final x1 = math.cos(a) * 7.0 * u, y1 = math.sin(a) * 7.0 * u;
      final cx = math.cos(a + 0.55) * 3.6 * u, cy = math.sin(a + 0.55) * 3.6 * u;
      p.moveTo(x1, y1);
      p.quadraticBezierTo(cx, cy, 0, 0);
    }
    return p;
  }

  // ---------------------------------------------------------------- paint
  void _shadow(Canvas c, Path path, double alpha) {
    c.save();
    c.translate(2.4, 3.4);
    c.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF10203A).withValues(alpha: 0.20 * alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.4),
    );
    c.restore();
  }

  void _fill(Canvas c, Path path, Color base, double alpha) {
    final r = MascotPalette.ramp(base, alpha);
    c.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(-6, -8),
          Offset(6, 8),
          r,
          const [0.0, 0.55, 1.0],
        ),
    );
    // one soft specular spot, lit from the same upper-left as the mascot
    c.save();
    c.clipPath(path);
    final spot = Rect.fromCircle(center: const Offset(-2.2, -3.4), radius: 3.4);
    c.drawRect(
      path.getBounds(),
      Paint()
        ..shader = ui.Gradient.radial(
          spot.center,
          3.6,
          [
            Colors.white.withValues(alpha: 0.62 * alpha),
            Colors.white.withValues(alpha: 0.0),
          ],
        ),
    );
    c.restore();
  }

  void _heart(Canvas c, double u, Color base, double a) {
    final p = _heartPath(u);
    _shadow(c, p, a);
    _fill(c, p, base, a);
  }

  void _star(Canvas c, double u, Color base, double a) {
    final p = _starPath(u);
    _shadow(c, p, a);
    _fill(c, p, base, a);
  }

  void _drop(Canvas c, double u, Color base, double a) {
    final p = _dropPath(u);
    _shadow(c, p, a);
    _fill(c, p, base, a);
  }

  void _confetti(Canvas c, double u, int i, double a) {
    const cols = [
      MascotPalette.yellow,
      MascotPalette.red,
      MascotPalette.green,
      MascotPalette.pink,
      MascotPalette.blue,
      MascotPalette.orange,
    ];
    final base = cols[i % cols.length];
    final p = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 5.4 * u, height: 8.6 * u),
        Radius.circular(1.6 * u),
      ));
    _shadow(c, p, a);
    _fill(c, p, base, a);
  }

  void _sparkle(Canvas c, double u, double a) {
    final p = Path()
      ..moveTo(0, -8.6 * u)
      ..quadraticBezierTo(1.6 * u, -1.6 * u, 8.6 * u, 0)
      ..quadraticBezierTo(1.6 * u, 1.6 * u, 0, 8.6 * u)
      ..quadraticBezierTo(-1.6 * u, 1.6 * u, -8.6 * u, 0)
      ..quadraticBezierTo(-1.6 * u, -1.6 * u, 0, -8.6 * u)
      ..close();
    _shadow(c, p, a);
    _fill(c, p, MascotPalette.yellow, a);
  }

  /// Thick rounded strokes (zzz, question, exclamation, anger) filled with the
  /// same gradient and lit the same way, so they read as objects not hairlines.
  void _strokeShape(Canvas c, double u, Color base, double a,
      Path Function(double) build) {
    final path = build(u);
    final width = 2.9 * u;
    _shadow(c, path, a);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = ui.Gradient.linear(
        Offset(-6, -8),
        Offset(6, 8),
        MascotPalette.ramp(base, a),
        const [0.0, 0.55, 1.0],
      );
    c.drawPath(path, paint);
    // highlight riding the top of the stroke
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 0.34
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withValues(alpha: 0.34 * a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.9),
    );
  }

  @override
  bool shouldRepaint(FxPainter old) => old.t != t || old.fx != fx;
}

/// One place the app fires effects from. Anything that already talks to the
/// mascot controller can ask for a burst without knowing where it is drawn.
final StreamController<MascotFx> _fxBus =
    StreamController<MascotFx>.broadcast();

void fireMascotFx(MascotFx fx) {
  if (!_fxBus.isClosed) _fxBus.add(fx);
}

Stream<MascotFx> get mascotFxStream => _fxBus.stream;

/// Which effect an app event plays, kept in one place.
MascotFx? fxForEvent(String event) => switch (event) {
      'correct' || 'win' => MascotFx.confetti,
      'tap' || 'greet' => MascotFx.sparkles,
      'wrong' => MascotFx.sweat,
      'idle' || 'sleepy' => MascotFx.zzz,
      'thinking' => MascotFx.question,
      'love' => MascotFx.hearts,
      'surprised' => MascotFx.exclamation,
      'angry' => MascotFx.anger,
      _ => null,
    };

/// Sits over the mascot and plays whatever the bus asks for, in place, so the
/// burst follows the mascot when it is dragged.
class MascotFxHost extends StatefulWidget {
  const MascotFxHost({super.key, required this.size});

  final double size;

  @override
  State<MascotFxHost> createState() => _MascotFxHostState();
}

class _MascotFxHostState extends State<MascotFxHost> {
  StreamSubscription<MascotFx>? _sub;
  MascotFx? _fx;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _sub = mascotFxStream.listen((fx) {
      if (!mounted) return;
      setState(() {
        _fx = fx;
        _gen++;
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fx = _fx;
    if (fx == null) return const SizedBox.shrink();
    return IgnorePointer(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: MascotFxOverlay(
            key: ValueKey(_gen), fx: fx, mascotHeight: widget.size / 2.4),
      ),
    );
  }
}

/// Convenience for tests and screenshots: paint one effect at a fixed progress.
class MascotFxStill extends StatelessWidget {
  const MascotFxStill({super.key, required this.fx, this.progress = 0.45});

  final MascotFx fx;
  final double progress;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: FxPainter(fx, progress, 1.0),
        size: Size.infinite,
      );
}

/// Small helper so a screen can draw one effect over a box without boilerplate.
class MascotFxBurst extends StatefulWidget {
  const MascotFxBurst({super.key, required this.fx, this.size = 220});

  final MascotFx fx;
  final double size;

  @override
  State<MascotFxBurst> createState() => _MascotFxBurstState();
}

class _MascotFxBurstState extends State<MascotFxBurst> {
  int _gen = 0;

  void play() => setState(() => _gen++);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: MascotFxOverlay(key: ValueKey(_gen), fx: widget.fx),
    );
  }
}
