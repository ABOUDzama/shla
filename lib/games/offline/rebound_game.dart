import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter_animate/flutter_animate.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import '../../services/player_names.dart';
import '../../services/results_service.dart';
import '../../services/arcade_juice.dart';
import '../../widgets/game_intro_widget.dart';
import '../../theme/flat_theme.dart';

String _arNum(int n) {
  const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return n
      .toString()
      .split('')
      .map((c) => int.tryParse(c) != null ? d[int.parse(c)] : c)
      .join();
}

/// الارتداد (Rebound / Battle Pong): one ball bounces around a shared
/// arena and every player guards one edge with a paddle they drag along
/// it. If the ball slips past you, the player on the opposite edge
/// scores the round. First to 5 rounds takes the match.
class ReboundGame extends StatefulWidget {
  const ReboundGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<ReboundGame> createState() => _ReboundGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _ReboundGameState extends State<ReboundGame> {
  bool _showIntro = true;
  bool _entranceFaded = false;
  _Phase _phase = _Phase.pickPlayers;
  late final Random _random = widget.randomSeed != null
      ? Random(widget.randomSeed!)
      : Random();

  static const List<Color> _playerColors = [
    Color(0xFFFF8A5C),
    Color(0xFF4D8DFF),
    Color(0xFF35C99E),
    Color(0xFFFF6FA5),
  ];
  static const int _roundsToWin = 5;
  static const double _matchCap = 150;
  static const double _practiceSeconds = 45;
  static const int _practiceLives = 3;
  static const double _paddleHalf = 0.12;
  static const double _paddleCatch = 0.13;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<double> _paddles = [0.5, 0.5, 0.5, 0.5];
  List<double> _botNoise = [0, 0, 0, 0];
  Offset _ball = const Offset(0.5, 0.5);
  Offset _vel = const Offset(0.35, 0.3);
  double _speed = 0.5;
  double _serveFreeze = 0;
  int _lastHit = -1;
  List<int> _points = [0, 0, 0, 0];
  int _saves = 0;
  int _livesLeft = _practiceLives;
  double _elapsed = 0;
  String _message = 'الكورة في النص.. جهّز مضربك!';
  List<int> _winners = [];
  String _roundId = '';
  Size _arenaSize = Size.zero;
  Timer? _tickTimer;

  String _name(int seat) => _botSeats.contains(seat)
      ? 'بوت ${_arNum(seat + 1)}'
      : PlayerNames.name(seat);

  int get _secondsLeft =>
      (_practiceSeconds - _elapsed).ceil().clamp(0, _practiceSeconds.toInt());
  int get _capLeft => (_matchCap - _elapsed).ceil().clamp(0, _matchCap.toInt());

  /// The seat opposite [seat] across the arena, or -1 when that edge has
  /// no player (3-player games: the right edge is a wall).
  int _opposite(int seat) {
    const opp = [1, 0, 3, 2];
    final o = opp[seat];
    return o < _seats ? o : -1;
  }

  /// True when [seat] owns an edge in this match (2 seats: bottom+top,
  /// 3 seats: bottom+top+left, 4 seats: all edges).
  bool _hasEdge(int seat) => seat < _seats;

  void _cancelTimers() {
    _tickTimer?.cancel();
    _tickTimer = null;
  }

  @override
  void dispose() {
    _cancelTimers();
    super.dispose();
  }

  void _startMatch(int humans, bool withBots) {
    ArcadeJuice.tap();
    _roundId = ResultsService.newRoundId();
    _cancelTimers();
    _humans = humans;
    _practice = humans == 1 && !withBots;
    _seats = _practice ? 1 : (withBots ? 4 : humans);
    _botSeats
      ..clear()
      ..addAll([for (var i = humans; i < _seats && withBots; i++) i]);
    setState(() {
      _paddles = [0.5, 0.5, 0.5, 0.5];
      _botNoise = [
        for (var i = 0; i < 4; i++) (_random.nextDouble() - 0.5) * 0.1,
      ];
      _points = [0, 0, 0, 0];
      _saves = 0;
      _livesLeft = _practiceLives;
      _elapsed = 0;
      _lastHit = -1;
      _message = 'الكورة في النص.. جهّز مضربك!';
      _winners = [];
      _phase = _Phase.playing;
      _serve();
    });
    _tickTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _phase != _Phase.playing) return;
      setState(() => _step(0.05));
      _checkEnd();
    });
  }

  void _serve() {
    final a = _random.nextDouble() * 2 * pi;
    _ball = const Offset(0.5, 0.5);
    _speed = 0.5;
    _vel = Offset(cos(a), sin(a)) * _speed;
    _serveFreeze = 0.7;
    _lastHit = -1;
  }

  void _step(double dt) {
    _elapsed += dt;
    if (_serveFreeze > 0) {
      _serveFreeze -= dt;
      return;
    }
    // Bots slide their paddle toward the ball with a fixed aiming error.
    for (var i = 0; i < _seats; i++) {
      if (!_botSeats.contains(i)) continue;
      final target = (i < 2 ? _ball.dx : _ball.dy) + _botNoise[i];
      final diff = target - _paddles[i];
      final move = diff.clamp(-0.9 * dt, 0.9 * dt);
      _paddles[i] = (_paddles[i] + move).clamp(0.12, 0.88);
    }
    final prev = _ball;
    var next = _ball + _vel * dt;
    var vx = _vel.dx;
    var vy = _vel.dy;

    // Walls for edges with no player (2 seats: left+right walls;
    // 3 seats: right wall; practice: top+left+right walls).
    if (next.dx < 0.03 && !_hasEdge(2)) vx = vx.abs();
    if (next.dx > 0.97 && !_hasEdge(3)) vx = -vx.abs();
    if (next.dy < 0.03 && !_hasEdge(1)) vy = vy.abs();
    if (next.dy > 0.97 && !_hasEdge(0)) vy = -vy.abs();

    // Paddle bounces, checked as crossings of the paddle line so a fast
    // ball cannot tunnel past a paddle between ticks. Bottom/top paddles
    // slide horizontally, left/right paddles slide vertically; the bounce
    // angle follows where the ball hits the paddle.
    if (_hasEdge(0) &&
        vy > 0 &&
        prev.dy < 0.93 &&
        next.dy >= 0.93 &&
        (next.dx - _paddles[0]).abs() < _paddleCatch) {
      vy = -vy.abs();
      vx += (next.dx - _paddles[0]) * 1.4;
      next = Offset(next.dx, 0.92);
      _bounce(0);
    } else if (_hasEdge(1) &&
        vy < 0 &&
        prev.dy > 0.07 &&
        next.dy <= 0.07 &&
        (next.dx - _paddles[1]).abs() < _paddleCatch) {
      vy = vy.abs();
      vx += (next.dx - _paddles[1]) * 1.4;
      next = Offset(next.dx, 0.08);
      _bounce(1);
    } else if (_hasEdge(2) &&
        vx < 0 &&
        prev.dx > 0.07 &&
        next.dx <= 0.07 &&
        (next.dy - _paddles[2]).abs() < _paddleCatch) {
      vx = vx.abs();
      vy += (next.dy - _paddles[2]) * 1.4;
      next = Offset(0.08, next.dy);
      _bounce(2);
    } else if (_hasEdge(3) &&
        vx > 0 &&
        prev.dx < 0.93 &&
        next.dx >= 0.93 &&
        (next.dy - _paddles[3]).abs() < _paddleCatch) {
      vx = -vx.abs();
      vy += (next.dy - _paddles[3]) * 1.4;
      next = Offset(0.92, next.dy);
      _bounce(3);
    }

    // Renormalize to the current speed after any bounce.
    final len = sqrt(vx * vx + vy * vy);
    if (len > 0.01) {
      vx = vx / len * _speed;
      vy = vy / len * _speed;
    }
    _vel = Offset(vx, vy);
    _ball = Offset(next.dx.clamp(0.0, 1.0), next.dy.clamp(0.0, 1.0));

    // Goals: the ball slipped past an edge (checked on the unclamped
    // position so the line can actually be crossed).
    if (_hasEdge(0) && next.dy >= 0.99) {
      _goal(0);
    } else if (_hasEdge(1) && next.dy <= 0.01) {
      _goal(1);
    } else if (_hasEdge(2) && next.dx <= 0.01) {
      _goal(2);
    } else if (_hasEdge(3) && next.dx >= 0.99) {
      _goal(3);
    }
  }

  void _bounce(int seat) {
    _lastHit = seat;
    _speed = min(1.1, _speed * 1.03);
    ArcadeJuice.tap();
    if (_practice) {
      _saves++;
      _message = 'صدّة حلوة! 🎾 ${_arNum(_saves)}';
    }
  }

  void _goal(int conceder) {
    if (_practice) {
      _livesLeft--;
      ArcadeJuice.fail();
      _message = _livesLeft > 0
          ? 'عدّت منك! باقي ${_arNum(_livesLeft)} محاولات'
          : 'عدّت منك! 💔';
      _serve();
      return;
    }
    var scorer = _opposite(conceder);
    if (scorer < 0 && _lastHit >= 0 && _lastHit != conceder) {
      scorer = _lastHit;
    }
    if (scorer < 0) {
      _message = 'الكورة ضاعت من غير ما حد يسجّل!';
      _serve();
      return;
    }
    _points[scorer]++;
    if (_botSeats.contains(scorer)) {
      ArcadeJuice.hit();
    } else {
      ArcadeJuice.score();
    }
    _message =
        '${_name(scorer)} سجّل جولة! 🎾 ${_arNum(_points[scorer])} / ${_arNum(_roundsToWin)}';
    _serve();
  }

  void _checkEnd() {
    if (_phase != _Phase.playing) return;
    if (_practice) {
      if (_livesLeft <= 0 || _elapsed >= _practiceSeconds) _finish([]);
      return;
    }
    for (var i = 0; i < _seats; i++) {
      if (_points[i] >= _roundsToWin) {
        _finish([i]);
        return;
      }
    }
    if (_elapsed >= _matchCap) {
      final best = [for (var i = 0; i < _seats; i++) _points[i]].reduce(max);
      if (best == 0) {
        _finish([]);
        return;
      }
      final tied = [
        for (var i = 0; i < _seats; i++)
          if (_points[i] == best) i,
      ];
      // A mixed human+bot tie crowns the humans only.
      final humans = tied.where((t) => !_botSeats.contains(t)).toList();
      _finish(humans.isNotEmpty ? humans : tied);
    }
  }

  void _finish(List<int> winners) {
    if (_phase == _Phase.over) return;
    _cancelTimers();
    setState(() {
      _winners = winners;
      _phase = _Phase.over;
    });
    if (_practice) {
      ArcadeJuice.win();
    } else if (winners.isEmpty) {
      ArcadeJuice.lose();
    } else if (winners.any((w) => !_botSeats.contains(w))) {
      ArcadeJuice.win();
    } else {
      ArcadeJuice.lose();
    }
  }

  TextStyle _t(double size, {Color? color, FontWeight w = FontWeight.w800}) =>
      flatCairo(
        fontSize: size,
        fontWeight: w,
        color: color ?? FlatColors.ink,
      ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']);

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

  Widget _buildPicker() => Center(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('كام لاعب؟', style: _t(26)),
          const SizedBox(height: 20),
          _bigChoice('لاعب واحد', () {
            _humans = 1;
            setState(() => _phase = _Phase.pickBots);
          }),
          for (final n in [2, 3, 4])
            _bigChoice('${_arNum(n)} لاعبين', () {
              _humans = n;
              if (n == 4) {
                _startMatch(4, false);
              } else {
                setState(() => _phase = _Phase.pickBots);
              }
            }),
        ],
      ),
    ),
  );

  Widget _buildBots() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('نضيف بوتات؟', style: _t(26)),
        const SizedBox(height: 8),
        Text(
          _humans == 1
              ? 'من غير بوتات هتتدرب لوحدك على صدّ الكورة'
              : 'البوتات بتكمّل لحد ٤ لاعبين',
          style: _t(14, w: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
        _bigChoice('لا', () => _startMatch(_humans, false)),
      ],
    ),
  );

  Widget _paddle(int seat, Size arena) {
    final horizontal = seat < 2;
    final color = _playerColors[seat];
    final isBot = _botSeats.contains(seat);
    final pos = _paddles[seat];
    final paddle = Container(
      width: horizontal ? 64 : 14,
      height: horizontal ? 14 : 64,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: FlatColors.ink, width: 2),
      ),
    );
    // Dragging moves the paddle along its own edge only.
    final drag = GestureDetector(
      key: ValueKey('paddle_$seat'),
      onPanUpdate: isBot
          ? null
          : (details) {
              if (_arenaSize.width <= 0) return;
              setState(() {
                final delta = horizontal
                    ? details.delta.dx / _arenaSize.width
                    : details.delta.dy / _arenaSize.height;
                _paddles[seat] = (_paddles[seat] + delta).clamp(0.12, 0.88);
              });
            },
      child: paddle,
    );
    final w = arena.width;
    final h = arena.height;
    double left, top;
    if (seat == 0) {
      left = pos * w - 32;
      top = h * 0.93 - 7;
    } else if (seat == 1) {
      left = pos * w - 32;
      top = h * 0.07 - 7;
    } else if (seat == 2) {
      left = w * 0.07 - 7;
      top = pos * h - 32;
    } else {
      left = w * 0.93 - 7;
      top = pos * h - 32;
    }
    return Positioned(left: left, top: top, child: drag);
  }

  Widget _scoreChip(int seat) {
    final color = _playerColors[seat];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Text('${_name(seat)}: ${_arNum(_points[seat])}', style: _t(13)),
    );
  }

  Widget _buildArena() {
    return Column(
      children: [
        Text(
          _practice
              ? 'صدّ الكورة بمضربك — معاك ${_arNum(_livesLeft)} محاولات وباقي ${_arNum(_secondsLeft)} ثانية!'
              : 'أول واحد يكسب ${_arNum(_roundsToWin)} جولات ياخد الماتش — باقي ${_arNum(_capLeft)} ثانية!',
          style: _t(16),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          _message,
          style: _t(14, w: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [for (var i = 0; i < _seats; i++) _scoreChip(i)],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(constraints.maxWidth, constraints.maxHeight);
              _arenaSize = size;
              return Container(
                decoration: FlatDecor.card(radius: 24),
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    // Center line.
                    Positioned(
                      left: 0,
                      right: 0,
                      top: size.height * 0.5 - 1,
                      child: Container(
                        height: 2,
                        color: FlatColors.ink.withValues(alpha: 0.15),
                      ),
                    ),
                    Positioned(
                      left: _ball.dx * size.width - 9,
                      top: _ball.dy * size.height - 9,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFC53D),
                          shape: BoxShape.circle,
                          border: Border.all(color: FlatColors.ink, width: 2),
                        ),
                      ),
                    ),
                    for (var i = 0; i < _seats; i++) _paddle(i, size),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  List<int> get _humanWinners =>
      _winners.where((w) => !_botSeats.contains(w)).toList();

  Widget _buildOver() {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_practice) ...[
              Text('خلص الوقت!', style: _t(26)),
              const SizedBox(height: 8),
              Text('صدّيت الكورة ${_arNum(_saves)} مرة 🎾', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! 🤝', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'الارتداد',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'الارتداد',
                winnerName: _humanWinners
                    .map((w) => PlayerNames.name(w))
                    .join(' و '),
                winnerSeats: _humanWinners,
                playerCount: _seats,
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
              ),
              if (_humanWinners.length < _winners.length) ...[
                const SizedBox(height: 8),
                Text('تعادل مع البوت! 🤖', style: _t(16, w: FontWeight.w700)),
              ],
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => setState(() => _phase = _Phase.pickPlayers),
              child: Text('العب تاني', style: _t(18, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'الارتداد',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'الارتداد',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'كورة بتتنطط في الملعب وكل لاعب حارس ضلع! اسحب مضربك على ضلعك عشان تردّ الكورة، ولو عدّت منك الناحية اللي قصادك بتسجّل جولة. اللي يكسب ٥ جولات الأول ياخد الماتش!',
          icon: '🎾',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'الارتداد',
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: switch (_phase) {
            _Phase.pickPlayers => _buildPicker(),
            _Phase.pickBots => _buildBots(),
            _Phase.playing => _buildArena(),
            _Phase.over => _buildOver(),
          },
        ),
      ),
    );
    if (_entranceFaded) return scaffold;
    _entranceFaded = true;
    return scaffold.animate().fadeIn(duration: 300.ms);
  }
}
