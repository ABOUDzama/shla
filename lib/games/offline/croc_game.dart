import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import '../../services/player_names.dart';
import '../../services/results_service.dart';
import '../../services/arcade_juice.dart';
import 'croc_logic.dart';

/// تمساح الشلة: crocodile-dentist elimination for 1-4 seats on one phone.
/// Original flat art drawn in the app's style; bots fill the empty seats.
class CrocGameScreen extends StatefulWidget {
  const CrocGameScreen({super.key, this.randomSeed});

  /// Fixed RNG seed for deterministic tests; null uses a live random source.
  final int? randomSeed;

  @override
  State<CrocGameScreen> createState() => _CrocGameScreenState();
}

enum _CrocPhase { pickPlayers, pickBots, playing, over }

class _CrocGameScreenState extends State<CrocGameScreen> {
  static const _emojiFallback = ['Noto Color Emoji'];

  bool _showIntro = true;
  _CrocPhase _phase = _CrocPhase.pickPlayers;
  late CrocGame _game;
  Timer? _botTimer;
  int _humans = 2;
  String _roundId = '';
  bool _practice = false;

  /// True while the jaws-close chomp animation plays; input is blocked.
  bool _chomping = false;

  static const List<Color> _colors = [
    Color(0xFFFF8A5C),
    Color(0xFF4D8DFF),
    Color(0xFF35C99E),
    Color(0xFFFF6FA5),
  ];

  String _seatLabel(int seat) =>
      _game.isBot(seat) ? 'بوت ${seat + 1}' : PlayerNames.name(seat);

  @visibleForTesting
  CrocGame get debugGame => _game;

  @override
  void dispose() {
    _botTimer?.cancel();
    super.dispose();
  }

  void _juiceEnd() {
    final w = _game.winner;
    if (w == null) return;
    (w < _humans) ? ArcadeJuice.win() : ArcadeJuice.lose();
  }

  void _startGame(int humans, bool withBots) {
    ArcadeJuice.tap();
    _roundId = ResultsService.newRoundId();
    _botTimer?.cancel();
    _humans = humans;
    _practice = humans == 1 && !withBots;
    final seats = _practice ? 1 : (withBots ? 4 : humans);
    final bots = <int>{
      for (var i = humans; i < seats && (withBots || _practice); i++) i,
    };
    setState(() {
      _game = CrocGame(
        playerCount: seats,
        botSeats: bots,
        random: widget.randomSeed != null ? Random(widget.randomSeed!) : null,
      );
      _chomping = false;
      _phase = _CrocPhase.playing;
    });
    _maybeBotTurn();
  }

  bool get _currentIsBot =>
      _phase == _CrocPhase.playing && _game.isBot(_game.currentPlayer);

  void _maybeBotTurn() {
    _botTimer?.cancel();
    if (_phase != _CrocPhase.playing || !_currentIsBot || _game.isOver) return;
    _botTimer = Timer(const Duration(milliseconds: 750), _botStep);
  }

  void _botStep() {
    if (!mounted || _phase != _CrocPhase.playing || _chomping) return;
    _pull(_game.chooseBotPull());
  }

  void _humanPull(int tooth) {
    if (_currentIsBot || _game.isOver || _chomping) return;
    if (!_game.standing.contains(tooth)) return;
    _pull(tooth);
  }

  void _pull(int tooth) {
    // Last safe tooth of the round: surviving the whole row earns a
    // score cue (a plain tick would undersell it).
    final standingBefore = _game.standing.length;
    final chomped = _game.pull(tooth);
    if (!chomped) {
      if (standingBefore == 2) {
        ArcadeJuice.score();
      } else {
        ArcadeJuice.tick();
      }
      setState(() {});
      _maybeBotTurn();
      return;
    }
    // Chomp: close the jaws, hold a beat, then reset the round or finish.
    ArcadeJuice.hit();
    setState(() => _chomping = true);
    _botTimer?.cancel();
    Timer(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      setState(() {
        _chomping = false;
        if (_game.isOver) {
          _phase = _CrocPhase.over;
          _juiceEnd();
        }
      });
      _maybeBotTurn();
    });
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
        title: 'تمساح الشلة',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          icon: '🐊',
          title: 'تمساح الشلة',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'التمساح جعان وعنده ضرسة موجوعة! كل واحد في دوره يدوس على ضرسة من العشرة. اللي يدوس على الموجوعة التمساح يقفل بقه عليه ويخرج من الجولة. آخر واحد عايش ياخد الكأس 🐊',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    switch (_phase) {
      case _CrocPhase.pickPlayers:
        return OfflineGameScaffold(
          title: 'تمساح الشلة',
          backgroundColor: FlatColors.bg,
          body: _pickPlayers(),
        );
      case _CrocPhase.pickBots:
        return OfflineGameScaffold(
          title: 'تمساح الشلة',
          backgroundColor: FlatColors.bg,
          body: _pickBots(),
        );
      case _CrocPhase.playing:
        return OfflineGameScaffold(
          title: 'تمساح الشلة',
          backgroundColor: FlatColors.bg,
          body: _playing(),
        );
      case _CrocPhase.over:
        return OfflineGameScaffold(
          title: 'تمساح الشلة',
          backgroundColor: FlatColors.bg,
          body: _over(),
        );
    }
  }

  Widget _pickPlayers() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('كام لاعب؟ 🐊', style: _t(22, w: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(
            'كل دور ضرسة.. والموجوعة بتقضم!',
            style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
          ),
          const SizedBox(height: 20),
          for (final n in [1, 2, 3, 4])
            _bigChoice(n == 1 ? 'لاعب واحد' : '$n لاعبين', () {
              if (n == 4) {
                _startGame(4, false);
              } else {
                setState(() {
                  _humans = n;
                  _phase = _CrocPhase.pickBots;
                });
              }
            }),
        ],
      ),
    );
  }

  Widget _pickBots() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('البوتات تكمل المقاعد؟ 🤖', style: _t(20, w: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(
            _humans == 1
                ? 'لوحدك: تمرين، عّد الضروس اللي بتنجو بيها'
                : 'الأماكن الفاضية تتملى بوتات',
            style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          _bigChoice('اه 🤖', () => _startGame(_humans, true)),
          _bigChoice('لا', () => _startGame(_humans, false)),
        ],
      ),
    );
  }

  Widget _bigChoice(String label, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: SizedBox(
      width: 220,
      child: FilledButton(
        onPressed: onTap,
        child: Text(label, style: _t(18, color: Colors.white)),
      ),
    ),
  );

  // ---------------------------------------------------------------- game ---

  Widget _playing() {
    final current = _game.currentPlayer;
    return Column(
      children: [
        _turnBar(current),
        const SizedBox(height: 4),
        Text(
          _chomping
              ? 'قضم!! 😱'
              : _currentIsBot
              ? 'البوت بيلعب…'
              : 'دوس على ضرسة 🦷',
          style: _t(
            14,
            w: FontWeight.w900,
            color: _chomping ? FlatColors.mafia : _colors[current],
          ),
          textDirection: TextDirection.rtl,
        ),
        Expanded(child: Center(child: _crocHead())),
        Text(
          'الواقفين: ${_game.alive.length} من ${_game.playerCount}',
          style: _t(12, color: FlatColors.ink.withValues(alpha: 0.55)),
          textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _turnBar(int current) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _colors[current].withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _colors[current], width: 2),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, color: _colors[current], size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'دور ${_seatLabel(current)}${_game.isBot(current) ? ' 🤖' : ''}',
              style: _t(14, w: FontWeight.w900, color: _colors[current]),
              textDirection: TextDirection.rtl,
            ),
          ),
          for (var p = 0; p < _game.playerCount; p++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Opacity(
                opacity: _game.eliminated.contains(p) ? 0.35 : 1,
                child: Text(
                  _game.eliminated.contains(p) ? '❌' : '🐊',
                  style: TextStyle(
                    fontSize: 13,
                    color: _colors[p],
                    fontFamilyFallback: _emojiFallback,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Crocodile head drawn in code (free, original): domed head with brow
  /// bumps, googly eyes and scales on top, red mouth with tongue and gum,
  /// the tappable teeth standing on the lower jaw. The upper jaw slams down
  /// over the teeth on a chomp.
  static const double _crocW = 360;
  static const double _crocH = 390;
  static const double _jawOpen = 150;

  /// How far the lower jaw rises to close the mouth.
  static const double _jawRise = 146;

  /// All teeth in ONE row, squeezed to fit (18 teeth = about 17px slots on
  /// the 360px-wide mouth). Rides up with the lower jaw on a chomp.
  List<Widget> _teethRows() {
    final n = _game.toothCount;
    final rise = _chomping ? _jawRise : 0.0;
    return [
      AnimatedPositioned(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeIn,
        left: 22,
        right: 22,
        top: 300 - rise - 64,
        height: 64,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [for (var t = 0; t < n; t++) _tooth(t)],
        ),
      ),
    ];
  }

  Widget _crocHead() {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: _crocW,
        height: _crocH,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: ClipRect(
                clipper: const _TopClip(140),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Lower jaw (mouth interior, gum, chin) + teeth rise together
                    // to meet the upper jaw on a chomp.
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeIn,
                      left: 0,
                      right: 0,
                      top: _chomping ? 120 - _jawRise : 120,
                      height: _crocH - 120,
                      child: CustomPaint(
                        key: const ValueKey('croc_lower_jaw'),
                        painter: _CrocLowerPainter(),
                      ),
                    ),
                    ..._teethRows(),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: _jawOpen,
              child: CustomPaint(
                key: const ValueKey('croc_upper_jaw'),
                painter: _CrocUpperPainter(chomping: _chomping),
              ),
            ),
          ],
        ),
      ),
    ).animate(target: _chomping ? 1 : 0).shake(duration: 500.ms, hz: 5);
  }

  Widget _tooth(int t) {
    final pulled = !_game.standing.contains(t);
    final sore = pulled && t == _game.soreTooth && _game.lastChomped != null;
    final tappable = !_currentIsBot && !_game.isOver && !_chomping && !pulled;
    return Expanded(
      child: GestureDetector(
        key: ValueKey('tooth_$t'),
        behavior: HitTestBehavior.opaque,
        onTap: tappable ? () => _humanPull(t) : null,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: pulled ? 12 : 50,
            margin: EdgeInsets.symmetric(
              horizontal: _game.toothCount > 14 ? 0.75 : 1.5,
            ),
            decoration: BoxDecoration(
              gradient: sore || pulled
                  ? null
                  : const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.white, Color(0xFFE9E4D6)],
                    ),
              color: sore
                  ? FlatColors.mafia
                  : pulled
                  ? const Color(0xFFD9768A)
                  : null,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(pulled ? 6 : 14),
                bottom: const Radius.circular(3),
              ),
              border: Border.all(
                color: sore
                    ? FlatColors.mafia
                    : pulled
                    ? const Color(0xFF8E2A40)
                    : const Color(0xFF6B5B4B),
                width: 2,
              ),
            ),
            child: sore
                ? const Center(
                    child: Icon(
                      Icons.warning_rounded,
                      color: Colors.white,
                      size: 14,
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------- over -----

  Widget _over() {
    if (_practice) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'اتقضمت! 🐊',
              style: _t(26, w: FontWeight.w900),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 8),
            Text(
              'نجوت من ${_game.practiceStreak} ${_game.practiceStreak == 1 ? 'ضرسة' : 'ضروس'} قبل القضمة',
              style: _t(15, color: FlatColors.ink.withValues(alpha: 0.7)),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 20),
            _bigChoice(
              'العب تاني 🔁',
              () => setState(() {
                _phase = _CrocPhase.pickPlayers;
              }),
            ),
          ],
        ),
      );
    }
    final w = _game.winner;
    // Defensive: _over() is only reached after isOver, but never crash on
    // a null winner — show a draw instead of force-unwrapping.
    if (w == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'تعادل! 🤝',
              style: _t(26, w: FontWeight.w900),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 20),
            _bigChoice(
              'العبوا تاني 🔁',
              () => setState(() {
                _phase = _CrocPhase.pickPlayers;
              }),
            ),
          ],
        ),
      );
    }
    final humanWin = w < _humans;
    if (!humanWin) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            BotsWinLabel(
              gameTitle: 'تمساح الشلة',
              style: _t(24, w: FontWeight.w900),
              roundId: _roundId,
              players: [for (var i = 0; i < _humans; i++) PlayerNames.name(i)],
            ),
            const SizedBox(height: 8),
            Text(
              'بوت ${w + 1} هو آخر تمساح واقف',
              style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 20),
            _bigChoice(
              'العبوا تاني 🔁',
              () => setState(() {
                _phase = _CrocPhase.pickPlayers;
              }),
            ),
          ],
        ),
      );
    }
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          VictoryFriends(
            gameTitle: 'تمساح الشلة',
            winnerName: PlayerNames.name(w),
            winnerSeats: [w],
            playerCount: _game.playerCount,
            roundId: _roundId,
            players: [for (var i = 0; i < _humans; i++) PlayerNames.name(i)],
          ),
          const SizedBox(height: 20),
          _bigChoice(
            'العبوا تاني 🔁',
            () => setState(() {
              _phase = _CrocPhase.pickPlayers;
            }),
          ),
        ],
      ),
    );
  }
}

/// Clips everything above [top] (the lower jaw never shows above the head).
class _TopClip extends CustomClipper<Rect> {
  const _TopClip(this.top);
  final double top;
  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-40, top, size.width + 40, size.height + 60);
  @override
  bool shouldReclip(covariant _TopClip old) => old.top != top;
}

const Color _crocLight = Color(0xFF7BE495);
const Color _crocMid = Color(0xFF3DBB6E);
const Color _crocShade = Color(0xFF248A52);
const Color _crocLine = Color(0xFF14573A);

/// Upper jaw + head: the painter fills the whole box, the lip is the bottom
/// edge, so growing the box closes the mouth. Eyes/nose stay put near the top.
class _CrocUpperPainter extends CustomPainter {
  _CrocUpperPainter({required this.chomping});

  final bool chomping;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final line = Paint()
      ..color = _crocLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeJoin = StrokeJoin.round;

    // body
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(6, 24, w - 12, h - 24),
      topLeft: const Radius.circular(120),
      topRight: const Radius.circular(120),
      bottomLeft: const Radius.circular(26),
      bottomRight: const Radius.circular(26),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_crocLight, _crocMid, _crocShade],
          stops: [0, 0.55, 1],
        ).createShader(body.outerRect),
    );
    // scale patches on the forehead
    final scale = Paint()..color = _crocShade.withValues(alpha: 0.35);
    for (var i = 0; i < 5; i++) {
      final cx = w * (0.30 + i * 0.10);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, 46 + (i.isEven ? 0 : 10)),
          width: 22,
          height: 12,
        ),
        scale,
      );
    }
    for (final dx in [0.14, 0.86]) {
      for (var j = 0; j < 3; j++) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(w * dx, 90 + j * 18.0),
            width: 14,
            height: 9,
          ),
          scale,
        );
      }
    }
    canvas.drawRRect(body, line);

    // brow bumps + eyes
    for (final dx in [0.27, 0.73]) {
      final c = Offset(w * dx, 52);
      canvas.drawCircle(c, 38, Paint()..color = const Color(0xFF58D17F));
      canvas.drawCircle(c, 38, line);
      canvas.drawCircle(c, 26, Paint()..color = Colors.white);
      canvas.drawCircle(
        c,
        26,
        Paint()
          ..color = _crocLine
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      final pupil = c + Offset(chomping ? 0 : 3, chomping ? 6 : 2);
      canvas.drawOval(
        Rect.fromCenter(
          center: pupil,
          width: chomping ? 22 : 15,
          height: chomping ? 18 : 24,
        ),
        Paint()..color = FlatColors.ink,
      );
      canvas.drawCircle(
        pupil + const Offset(-4, -5),
        4.5,
        Paint()..color = Colors.white,
      );
      if (chomping) {
        // squeezed eyelid: green lid over the top half of the eye
        final lid = Path()
          ..moveTo(c.dx - 26, c.dy - 6)
          ..arcTo(Rect.fromCircle(center: c, radius: 26), pi, pi, false)
          ..close();
        canvas.save();
        canvas.clipPath(
          Path()..addOval(Rect.fromCircle(center: c, radius: 26)),
        );
        canvas.drawPath(lid, Paint()..color = const Color(0xFF58D17F));
        canvas.drawLine(
          Offset(c.dx - 26, c.dy - 6),
          Offset(c.dx + 26, c.dy - 6),
          Paint()
            ..color = _crocLine
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round,
        );
        canvas.restore();
      }
    }

    // nostrils
    for (final dx in [0.43, 0.57]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(w * dx, 108), width: 12, height: 8),
        Paint()..color = _crocLine,
      );
    }
    // lip highlight just above the edge
    canvas.drawLine(
      Offset(40, h - 12),
      Offset(w - 40, h - 12),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    // upper fangs hanging below the lip
    final fang = Paint()..color = Colors.white;
    final fangLine = Paint()
      ..color = const Color(0xFF6B5B4B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final dx in [0.10, 0.30, 0.50, 0.70, 0.90]) {
      final x = w * dx;
      final path = Path()
        ..moveTo(x - 11, h - 2)
        ..lineTo(x + 11, h - 2)
        ..lineTo(x, h + 20)
        ..close();
      canvas.drawPath(path, fang);
      canvas.drawPath(path, fangLine);
    }
  }

  @override
  bool shouldRepaint(covariant _CrocUpperPainter old) =>
      old.chomping != chomping;
}

/// Mouth interior, gum line, tongue and chin.
class _CrocLowerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final line = Paint()
      ..color = _crocLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeJoin = StrokeJoin.round;
    // mouth interior (visible between the jaws)
    final inner = RRect.fromRectAndCorners(
      Rect.fromLTWH(14, 0, w - 28, h - 80),
      bottomLeft: const Radius.circular(30),
      bottomRight: const Radius.circular(30),
    );
    canvas.drawRRect(
      inner,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF6E1228), Color(0xFFB3263F)],
        ).createShader(inner.outerRect),
    );
    // tongue
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w / 2, h - 105),
        width: w * 0.62,
        height: 46,
      ),
      Paint()..color = const Color(0xFFE8627A),
    );
    canvas.drawLine(
      Offset(w / 2, h - 122),
      Offset(w / 2, h - 90),
      Paint()
        ..color = const Color(0xFFB3263F)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    // gum strip the teeth stand on
    final gum = RRect.fromRectAndRadius(
      Rect.fromLTWH(22, h - 96, w - 44, 24),
      const Radius.circular(12),
    );
    canvas.drawRRect(gum, Paint()..color = const Color(0xFFFF8FA3));
    canvas.drawRRect(
      gum,
      Paint()
        ..color = const Color(0xFF8E2A40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    // chin / lower jaw
    final chin = RRect.fromRectAndCorners(
      Rect.fromLTWH(6, h - 84, w - 12, 84),
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
      bottomLeft: const Radius.circular(70),
      bottomRight: const Radius.circular(70),
    );
    canvas.drawRRect(
      chin,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_crocMid, _crocLight],
        ).createShader(chin.outerRect),
    );
    // belly stripes
    final stripe = Paint()
      ..color = Colors.white.withValues(alpha: 0.3)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final y = h - 52 + i * 11.0;
      final inset = 70.0 + i * 20;
      canvas.drawLine(Offset(inset, y), Offset(w - inset, y), stripe);
    }
    canvas.drawRRect(chin, line);
  }

  @override
  bool shouldRepaint(covariant _CrocLowerPainter old) => false;
}
