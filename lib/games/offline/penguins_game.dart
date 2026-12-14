import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import '../../services/player_names.dart';
import '../../services/results_service.dart';
import '../../services/arcade_juice.dart';
import 'penguins_logic.dart';

/// حرب البطاريق: snowball duel for 1-2 seats on one phone. Lob snowballs
/// over the iceberg; first direct hit wins. Practice mode vs a dummy.
class PenguinsGameScreen extends StatefulWidget {
  const PenguinsGameScreen({super.key});

  @override
  State<PenguinsGameScreen> createState() => _PenguinsGameScreenState();
}

enum _PengPhase { pickPlayers, pickBots, play, over }

class _PenguinsGameScreenState extends State<PenguinsGameScreen>
    with SingleTickerProviderStateMixin {
  static const _emojiFallback = ['Noto Color Emoji'];
  static const _water = Color(0xFFB9E4FF);
  static Color get _ice => FlatColors.tileWhite;
  static const _iceShade = Color(0xFFDCEFF7);

  bool _showIntro = true;
  _PengPhase _phase = _PengPhase.pickPlayers;
  final PenguinDuel _duel = PenguinDuel();
  late Ticker _ticker;
  Duration _lastTick = Duration.zero;
  Timer? _botTimer;

  int _humans = 2;
  String _roundId = '';
  bool _practice = false; // 1P vs dummy (never shoots)
  bool _vsBot = false;
  String _lastOutcome = '';
  Offset? _aim;
  Offset? _dragStart;
  double _scale = 1;

  static const List<Color> _colors = [Color(0xFFFF8A5C), Color(0xFF4D8DFF)];

  // Debug-only accessor for widget tests.
  bool get debugFlying => _duel.flying;

  bool get _botTurn => _vsBot && _duel.turn == 1 && !_practice;

  String _seatLabel(int seat) => (_vsBot && seat == 1)
      ? (_practice ? 'الدمية 🎯' : 'بوت 2')
      : PlayerNames.name(seat);

  @override
  void initState() {
    super.initState();
    // Penguin War plays in landscape: wider duel view.
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _ticker = createTicker(_onTick);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    _ticker.dispose();
    _botTimer?.cancel();
    super.dispose();
  }

  void _juiceEnd() {
    final w = _duel.winner;
    if (w == null) return;
    final humanWinner = !(_vsBot && w == 1) || _practice;
    humanWinner ? ArcadeJuice.win() : ArcadeJuice.lose();
  }

  void _startMatch(int humans, bool withBots) {
    ArcadeJuice.tap();
    _roundId = ResultsService.newRoundId();
    _humans = humans;
    _practice = humans == 1 && !withBots;
    _vsBot = humans == 1;
    _duel
      ..turn = 0
      ..winner = null
      ..flying = false;
    _lastOutcome = '';
    setState(() => _phase = _PengPhase.play);
  }

  void _onTick(Duration elapsed) {
    if (_phase != _PengPhase.play || !_duel.flying) return;
    final dt = _lastTick == Duration.zero
        ? 1 / 60
        : (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    final outcome = _duel.step(dt.clamp(0, 1 / 20).toDouble());
    setState(() {});
    if (outcome != null) {
      _ticker.stop();
      if (outcome == 'hit') ArcadeJuice.hit();
      _lastOutcome = switch (outcome) {
        'hit' => 'هدف مباشر! 🎯',
        'berg' => 'الجبل حجب الكرة 🧊',
        _ => 'وقعت في المية 💦',
      };
      if (_duel.winner != null) {
        setState(() => _phase = _PengPhase.over);
        _juiceEnd();
      } else {
        // Practice dummy never shoots: hand the turn straight back to
        // the human, otherwise the game soft-locks on the dummy's turn
        // (human input is blocked while turn == 1).
        if (_practice) _duel.turn = 0;
        _scheduleBot();
      }
    }
  }

  void _scheduleBot() {
    if (!_botTurn) return;
    _botTimer?.cancel();
    _botTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted || _phase != _PengPhase.play || _duel.winner != null) {
        return;
      }
      final err = Random().nextDouble() * 30 - 15;
      final (angle, power) = _duel.botAim(error: err);
      _duel.shoot(angle, power);
      _startTicker();
    });
  }

  void _startTicker() {
    _lastTick = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  Offset _paintOrigin = Offset.zero;

  Offset _toWorld(Offset p, Size paintSize) => Offset(
    (p.dx - _paintOrigin.dx) / _scale,
    (p.dy - _paintOrigin.dy) / _scale,
  );

  void _onPanStart(DragStartDetails d) {
    if (_botTurn || _duel.flying || _duel.winner != null) return;
    if (_practice && _duel.turn == 1) return;
    final w = _toWorld(d.localPosition, Size.zero);
    final p = _duel.penguinPos(_duel.turn);
    if ((Offset(p.$1, p.$2) - w).distance < 70) {
      _dragStart = w;
      setState(() => _aim = Offset.zero);
    }
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_dragStart == null) return;
    setState(() => _aim = _toWorld(d.localPosition, Size.zero) - _dragStart!);
  }

  void _onPanEnd(DragEndDetails d) {
    if (_dragStart == null) return;
    final aim = _aim ?? Offset.zero;
    _dragStart = null;
    setState(() => _aim = null);
    if (aim.distance < 12) return;
    // Slingshot: shoot opposite the drag, angle above horizontal.
    final dir = _duel.turn == 0 ? 1.0 : -1.0;
    final dx = -aim.dx * dir;
    final dy = -aim.dy;
    if (dx <= 0 || dy >= 0) return; // must pull back-down
    final angle = atan2(-dy, dx.abs()) * 180 / pi;
    final power = (aim.distance / 180).clamp(0.1, 1.0);
    _duel.shoot(angle, power);
    ArcadeJuice.tap();
    _startTicker();
  }

  TextStyle _t(
    double size, {
    Color? color,
    FontWeight w = FontWeight.w800,
    double? h,
  }) => flatCairo(
    fontSize: size,
    fontWeight: w,
    color: color ?? FlatColors.ink,
  ).copyWith(fontFamilyFallback: _emojiFallback, height: h);

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'حرب البطاريق',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          icon: '🐧',
          title: 'حرب البطاريق',
          playersLabel: '١-٢ لاعب',
          showBotsChip: true,
          description:
              'بطريقان على الجليد وكرات تلج بتطير فوق الجبل! اسحب من البطريق عشان تصوّب.. أول واحد يصيب التاني يكسب 🐧',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    return OfflineGameScaffold(
      title: 'حرب البطاريق',
      backgroundColor: FlatColors.bg,
      body: switch (_phase) {
        _PengPhase.pickPlayers => _pickPlayers(),
        _PengPhase.pickBots => _pickBots(),
        _PengPhase.play => _arena(),
        _PengPhase.over => _over(),
      },
    );
  }

  Widget _pickPlayers() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('كام لاعب؟ 🐧', style: _t(22, w: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(
            'مبارزة واحد لواحد على نفس الموبايل',
            style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
          ),
          const SizedBox(height: 20),
          _bigChoice('لاعب واحد', () {
            setState(() {
              _humans = 1;
              _phase = _PengPhase.pickBots;
            });
          }),
          _bigChoice('2 لاعبين', () => _startMatch(2, false)),
        ],
      ),
    );
  }

  Widget _pickBots() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('تتحدى مين؟ 🤖', style: _t(20, w: FontWeight.w900)),
          const SizedBox(height: 20),
          _bigChoice('بوت يرمي كمان 🤖', () => _startMatch(1, true)),
          _bigChoice('دمية تمرين 🎯', () => _startMatch(1, false)),
        ],
      ),
    );
  }

  Widget _bigChoice(String label, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: SizedBox(
      width: 240,
      child: FilledButton(
        onPressed: onTap,
        child: Text(label, style: _t(17, color: Colors.white)),
      ),
    ),
  );

  Widget _arena() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _colors[_duel.turn].withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _colors[_duel.turn], width: 1.5),
                ),
                child: Text(
                  'دور ${_seatLabel(_duel.turn)}',
                  style: _t(14, w: FontWeight.w900, color: _colors[_duel.turn]),
                  textDirection: TextDirection.rtl,
                ),
              ),
              if (_lastOutcome.isNotEmpty)
                Text(
                  _lastOutcome,
                  style: _t(13, color: FlatColors.ink.withValues(alpha: 0.55)),
                  textDirection: TextDirection.rtl,
                ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Full-bleed scene: the world fits the width and centers
              // vertically; the painter fills the whole area with the
              // arctic scene so no dead bands remain.
              _scale = min(
                constraints.maxWidth / _duel.worldWidth,
                constraints.maxHeight / _duel.worldHeight,
              );
              _paintOrigin = Offset(
                (constraints.maxWidth - _duel.worldWidth * _scale) / 2,
                (constraints.maxHeight - _duel.worldHeight * _scale) / 2,
              );
              return GestureDetector(
                onPanStart: _onPanStart,
                onPanUpdate: _onPanUpdate,
                onPanEnd: _onPanEnd,
                child: CustomPaint(
                  size: Size(constraints.maxWidth, constraints.maxHeight),
                  painter: PenguinPainter(
                    duel: _duel,
                    water: _water,
                    ice: _ice,
                    iceShade: _iceShade,
                    colors: _colors,
                    aim: _aim,
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(
            _botTurn
                ? 'البوت بيصوّب…'
                : (_practice && _duel.turn == 1
                      ? 'الدمية مستنية تتصاب 😅'
                      : 'اسحب من البطريق ورمي كرة التلج! 🧊'),
            style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
            textDirection: TextDirection.rtl,
          ),
        ),
      ],
    );
  }

  Widget _over() {
    final w = _duel.winner ?? 0;
    final humanWinner = !(_vsBot && w == 1) || _practice;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_practice) ...[
            Text(
              'أصبت الدمية! 🎯',
              style: _t(26, w: FontWeight.w900),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 8),
            Text(
              'تصويبك بقى جاهز للتحدي الحقيقي',
              style: _t(14, color: FlatColors.ink.withValues(alpha: 0.6)),
              textDirection: TextDirection.rtl,
            ),
          ] else if (humanWinner)
            VictoryFriends(
              gameTitle: 'حرب البطاريق',
              winnerName: _seatLabel(w),
              winnerSeats: [w],
              playerCount: 2,
              roundId: _roundId,
              players: [for (var i = 0; i < _humans; i++) PlayerNames.name(i)],
            )
          else ...[
            BotsWinLabel(
              gameTitle: 'حرب البطاريق',
              style: _t(24, w: FontWeight.w900),
              roundId: _roundId,
              players: [for (var i = 0; i < _humans; i++) PlayerNames.name(i)],
            ),
            const SizedBox(height: 8),
            Text(
              'كرة التلج بتاعته كانت أدق',
              style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
              textDirection: TextDirection.rtl,
            ),
          ],
          const SizedBox(height: 20),
          _bigChoice(
            'العبوا تاني',
            () => setState(() => _phase = _PengPhase.pickPlayers),
          ),
        ],
      ),
    );
  }
}

class PenguinPainter extends CustomPainter {
  PenguinPainter({
    required this.duel,
    required this.water,
    required this.ice,
    required this.iceShade,
    required this.colors,
    required this.aim,
  });

  final PenguinDuel duel;
  final Color water, ice, iceShade;
  final List<Color> colors;
  final Offset? aim;

  @override
  void paint(Canvas canvas, Size size) {
    // Fit the whole world inside the canvas (works in portrait and
    // landscape) and center it; the scene background stays full-bleed.
    final s = min(size.width / duel.worldWidth, size.height / duel.worldHeight);
    final dx = (size.width - duel.worldWidth * s) / 2;
    final dy = (size.height - duel.worldHeight * s) / 2;
    final horizonY = PenguinDuel.floeY * s + dy;

    // Sky: soft gradient over the whole canvas (full-bleed scene).
    final sky = Rect.fromLTWH(0, 0, size.width, horizonY + 4 * s);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7EC8F5), Color(0xFFB9E4FF), Color(0xFFEAF7FF)],
        ).createShader(sky),
    );

    // Clouds (soft overlapping white blobs).
    final cloudPaint = Paint()..color = Colors.white.withValues(alpha: 0.85);
    void cloud(double cx, double cy, double r) {
      canvas.drawCircle(Offset(cx, cy), r, cloudPaint);
      canvas.drawCircle(
        Offset(cx + r * 0.9, cy + r * 0.15),
        r * 0.75,
        cloudPaint,
      );
      canvas.drawCircle(
        Offset(cx - r * 0.9, cy + r * 0.2),
        r * 0.7,
        cloudPaint,
      );
    }

    cloud(size.width * 0.22, dy + 26 * s, 16 * s);
    cloud(size.width * 0.68, dy + 12 * s, 12 * s);
    cloud(size.width * 0.88, dy + 44 * s, 10 * s);

    // Distant iceberg silhouettes.
    final far = Paint()..color = Colors.white.withValues(alpha: 0.5);
    final far1 = Path()
      ..moveTo(size.width * 0.10, horizonY)
      ..lineTo(size.width * 0.18, horizonY - 34 * s)
      ..lineTo(size.width * 0.27, horizonY)
      ..close();
    canvas.drawPath(far1, far);
    final far2 = Path()
      ..moveTo(size.width * 0.74, horizonY)
      ..lineTo(size.width * 0.80, horizonY - 26 * s)
      ..lineTo(size.width * 0.88, horizonY)
      ..close();
    canvas.drawPath(far2, far);

    // Water: from just under the floes to the bottom of the canvas.
    final waterTop = horizonY + 10 * s;
    canvas.drawRect(
      Rect.fromLTWH(0, waterTop, size.width, size.height - waterTop),
      Paint()..color = const Color(0xFF6FB9E8),
    );
    // Wave highlights.
    final wave = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * s
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 5; i++) {
      final wy = waterTop + 14 * s + i * 16 * s;
      for (var j = 0; j < 3; j++) {
        final wx = (j * 0.33 + (i.isEven ? 0.05 : 0.18)) * size.width;
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(wx, wy),
            width: 34 * s,
            height: 10 * s,
          ),
          0.15 * pi,
          0.7 * pi,
          false,
          wave,
        );
      }
    }

    // ---- world-space drawing (translated) ----
    canvas.save();
    canvas.translate(dx, dy);

    // Center iceberg: shaded body + snow cap.
    final berg = Path()
      ..moveTo(
        (duel.centerX - PenguinDuel.peakHalfWidth) * s,
        PenguinDuel.floeY * s,
      )
      ..lineTo(duel.centerX * s, PenguinDuel.peakY * s)
      ..lineTo(
        (duel.centerX + PenguinDuel.peakHalfWidth) * s,
        PenguinDuel.floeY * s,
      )
      ..close();
    canvas.drawPath(berg, Paint()..color = ice);
    final bergShade = Path()
      ..moveTo(duel.centerX * s, PenguinDuel.peakY * s)
      ..lineTo(
        (duel.centerX + PenguinDuel.peakHalfWidth) * s,
        PenguinDuel.floeY * s,
      )
      ..lineTo(duel.centerX * s, PenguinDuel.floeY * s)
      ..close();
    canvas.drawPath(bergShade, Paint()..color = iceShade);
    canvas.drawPath(
      berg,
      Paint()
        ..color = const Color(0xFF9CCFE8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * s,
    );

    // Floes + penguins.
    for (final seat in [0, 1]) {
      final p = duel.penguinPos(seat);
      final floe = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(p.$1 * s, PenguinDuel.floeY * s + 8 * s),
          width: 110 * s,
          height: 22 * s,
        ),
        Radius.circular(11 * s),
      );
      canvas.drawRRect(floe, Paint()..color = ice);
      canvas.drawRRect(
        floe,
        Paint()
          ..color = const Color(0xFF9CCFE8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 * s,
      );
      // Penguin emoji, flipped for seat 1.
      final tp = TextPainter(
        text: TextSpan(
          text: '🐧',
          style: TextStyle(
            fontSize: PenguinDuel.penguinR * 2.2 * s,
            fontFamilyFallback: const ['Noto Color Emoji'],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(p.$1 * s, (p.$2) * s);
      if (seat == 1) canvas.scale(-1, 1);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
      // Seat color ring under penguin.
      canvas.drawCircle(
        Offset(p.$1 * s, (p.$2 + PenguinDuel.penguinR) * s),
        4 * s,
        Paint()..color = colors[seat],
      );
    }

    // Active-turn marker: bouncing-look triangle above the active penguin.
    if (duel.winner == null) {
      final p = duel.penguinPos(duel.turn);
      final tri = Path()
        ..moveTo(p.$1 * s - 7 * s, (p.$2 - PenguinDuel.penguinR - 16) * s)
        ..lineTo(p.$1 * s + 7 * s, (p.$2 - PenguinDuel.penguinR - 16) * s)
        ..lineTo(p.$1 * s, (p.$2 - PenguinDuel.penguinR - 6) * s)
        ..close();
      canvas.drawPath(tri, Paint()..color = colors[duel.turn]);
    }

    // Aim: dotted trajectory preview of the actual shot.
    if (aim != null && aim!.distance > 8 && !duel.flying) {
      final p = duel.penguinPos(duel.turn);
      final dir = duel.turn == 0 ? 1.0 : -1.0;
      final dxw = -aim!.dx * dir;
      final dyw = -aim!.dy;
      if (dxw > 0 && dyw < 0) {
        final angle = atan2(-dyw, dxw.abs());
        final power = (aim!.distance / 180).clamp(0.1, 1.0);
        final speed = power * PenguinDuel.maxPower;
        var x = p.$1, y = p.$2;
        var vx = dir * speed * cos(angle);
        var vy = -speed * sin(angle);
        const dt = 1 / 28;
        final dot = Paint()..color = colors[duel.turn].withValues(alpha: 0.75);
        for (var i = 0; i < 26; i++) {
          vy += PenguinDuel.gravity * dt;
          x += vx * dt;
          y += vy * dt;
          if (y > PenguinDuel.floeY + 4) break;
          if (i % 2 == 0) {
            canvas.drawCircle(Offset(x * s, y * s), 3.2 * s, dot);
          }
        }
      }
    }

    // Flying snowball with soft shadow ring.
    if (duel.flying) {
      canvas.drawCircle(
        Offset(duel.ballX * s, duel.ballY * s),
        8 * s,
        Paint()..color = ice,
      );
      canvas.drawCircle(
        Offset(duel.ballX * s, duel.ballY * s),
        8 * s,
        Paint()
          ..color = Colors.black26
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PenguinPainter old) => true;
}
