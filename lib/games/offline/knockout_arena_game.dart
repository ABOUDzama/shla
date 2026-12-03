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

/// حلبة الإقصاء (Knock-Out Arena): our own take on the "fling everyone
/// off the arena" idea — circular arena, each player a ball; drag back
/// slingshot-style and release to launch into opponents. Knocked off the
/// edge = out; last standing wins the round; best of 3 rounds wins.
class KnockoutArenaGame extends StatefulWidget {
  const KnockoutArenaGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<KnockoutArenaGame> createState() => _KnockoutArenaGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _KnockoutArenaGameState extends State<KnockoutArenaGame> {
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
  static const int _roundsToWin = 2;
  static const int _maxRounds = 5;
  static const double _roundSeconds = 45;
  static const double _arenaR = 0.42;
  static const double _ballR = 0.045;

  static const List<Offset> _starts = [
    Offset(0.5, 0.78),
    Offset(0.5, 0.22),
    Offset(0.22, 0.5),
    Offset(0.78, 0.5),
  ];

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<Offset> _pos = [];
  List<Offset> _vel = [];
  List<bool> _alive = [true, true, true, true];
  List<int> _roundWins = [0, 0, 0, 0];
  List<double> _survived = [0, 0, 0, 0];
  int _round = 1;
  double _roundLeft = _roundSeconds;
  bool _running = false;
  bool _betweenRounds = false;
  String _message = 'اسحب كورتك ورا وسيبها تتفلّك!';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _tickTimer;
  Size _arenaSize = Size.zero;
  int _dragBall = -1;
  Offset _dragStart = Offset.zero;
  Offset _dragNow = Offset.zero;
  List<double> _botCooldown = [0, 0, 0, 0];

  String _name(int seat) => _botSeats.contains(seat)
      ? 'بوت ${_arNum(seat + 1)}'
      : PlayerNames.name(seat);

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
    // Practice still needs opponents to knock off: solo practice plays
    // 1 human vs 3 bots.
    _seats = (_practice || withBots) ? 4 : humans;
    _botSeats
      ..clear()
      ..addAll([for (var i = humans; i < _seats; i++) i]);
    setState(() {
      _roundWins = List<int>.filled(4, 0);
      _survived = List<double>.filled(4, 0);
      _round = 1;
      _winners = [];
      _phase = _Phase.playing;
    });
    _startRound();
  }

  void _startRound() {
    setState(() {
      _pos = [for (var i = 0; i < _seats; i++) _starts[i]];
      _vel = List<Offset>.filled(4, Offset.zero);
      _alive = List<bool>.filled(4, true);
      _botCooldown = List<double>.filled(4, 0);
      _roundLeft = _roundSeconds;
      _running = true;
      _betweenRounds = false;
      _message = 'الجولة ${_arNum(_round)} — اسحب وسيب!';
    });
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _step(0.05));
      _checkRoundEnd();
    });
  }

  void _step(double dt) {
    _roundLeft -= dt;
    const centre = Offset(0.5, 0.5);
    for (var i = 0; i < _seats; i++) {
      if (!_alive[i]) continue;
      _survived[i] += dt;
      // Bot brains: launch toward the nearest opponent now and then.
      if (_botSeats.contains(i)) {
        _botCooldown[i] -= dt;
        if (_botCooldown[i] <= 0) {
          var nearest = -1;
          var best = double.infinity;
          for (var j = 0; j < _seats; j++) {
            if (j == i || !_alive[j]) continue;
            final d = (_pos[j] - _pos[i]).distance;
            if (d < best) {
              best = d;
              nearest = j;
            }
          }
          if (nearest >= 0) {
            final dir = _pos[nearest] - _pos[i];
            final len = dir.distance;
            if (len > 0.01) {
              _vel[i] = dir / len * (0.5 + _random.nextDouble() * 0.4);
            }
          }
          _botCooldown[i] = 1.2 + _random.nextDouble() * 1.2;
        }
      }
      _pos[i] += _vel[i] * dt;
      _vel[i] *= 0.965;
      if (_vel[i].distance < 0.005) _vel[i] = Offset.zero;
    }
    // Ball-ball collisions (equal mass, simple elastic swap along normal).
    for (var i = 0; i < _seats; i++) {
      if (!_alive[i]) continue;
      for (var j = i + 1; j < _seats; j++) {
        if (!_alive[j]) continue;
        final delta = _pos[j] - _pos[i];
        final dist = delta.distance;
        if (dist < _ballR * 2 && dist > 0.0001) {
          final n = delta / dist;
          final overlap = _ballR * 2 - dist;
          _pos[i] -= n * (overlap / 2);
          _pos[j] += n * (overlap / 2);
          final vi = _vel[i].dx * n.dx + _vel[i].dy * n.dy;
          final vj = _vel[j].dx * n.dx + _vel[j].dy * n.dy;
          if (vj - vi > 0) {
            // Approaching: swap the normal components.
            _vel[i] += n * (vj - vi);
            _vel[j] += n * (vi - vj);
          }
        }
      }
    }
    // Knocked off the edge = out.
    for (var i = 0; i < _seats; i++) {
      if (!_alive[i]) continue;
      if ((_pos[i] - centre).distance > _arenaR + _ballR) {
        _alive[i] = false;
        _vel[i] = Offset.zero;
        ArcadeJuice.hit();
        _message = '${_name(i)} اتطرد برّه الحلبة! 🎾';
      }
    }
  }

  void _checkRoundEnd() {
    final standing = [
      for (var i = 0; i < _seats; i++)
        if (_alive[i]) i,
    ];
    if (standing.length > 1 && _roundLeft > 0) return;
    _running = false;
    _tickTimer?.cancel();
    _tickTimer = null;
    List<int> roundWinners;
    if (standing.length == 1) {
      roundWinners = standing;
    } else if (standing.isEmpty) {
      roundWinners = []; // everybody flew off together: no round win
    } else {
      // Time cap: nearest to the centre wins the round.
      const centre = Offset(0.5, 0.5);
      final best = [
        for (final i in standing) (_pos[i] - centre).distance,
      ].reduce(min);
      roundWinners = [
        for (final i in standing)
          if (((_pos[i] - centre).distance - best).abs() < 0.01) i,
      ];
    }
    setState(() {
      for (final w in roundWinners) {
        _roundWins[w]++;
      }
      _betweenRounds = true;
      _message = roundWinners.isEmpty
          ? 'الجولة خلصت وكلهم طاروا برّه! 😅'
          : 'كسب الجولة: ${roundWinners.map(_name).join(' و ')} 🎉';
    });
    ArcadeJuice.score();
    if (!_practice) {
      final best = [for (var i = 0; i < _seats; i++) _roundWins[i]].reduce(max);
      if (best >= _roundsToWin) {
        _finish([
          for (var i = 0; i < _seats; i++)
            if (_roundWins[i] == best) i,
        ]);
        return;
      }
    }
    if (_round >= _maxRounds || (_practice && _round >= 3)) {
      if (_practice) {
        _finish([]);
        return;
      }
      final best = [for (var i = 0; i < _seats; i++) _roundWins[i]].reduce(max);
      if (best == 0) {
        _finish([]);
        return;
      }
      final tied = [
        for (var i = 0; i < _seats; i++)
          if (_roundWins[i] == best) i,
      ];
      if (tied.length == 1) {
        _finish(tied);
        return;
      }
      final bestSurv = [for (final i in tied) _survived[i]].reduce(max);
      _finish([
        for (final i in tied)
          if ((_survived[i] - bestSurv).abs() < 0.01) i,
      ]);
      return;
    }
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted || _phase != _Phase.playing || !_betweenRounds) return;
      setState(() => _round++);
      _startRound();
    });
  }

  void _finish(List<int> winners) {
    if (_phase == _Phase.over) return;
    _cancelTimers();
    setState(() {
      _winners = winners;
      _running = false;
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

  Offset _toNorm(Offset local) => Offset(
    (local.dx / _arenaSize.width).clamp(0.0, 1.0),
    (local.dy / _arenaSize.height).clamp(0.0, 1.0),
  );

  void _onPanStart(DragStartDetails d) {
    if (_phase != _Phase.playing || !_running) return;
    final p = _toNorm(d.localPosition);
    var nearest = -1;
    var best = double.infinity;
    for (var i = 0; i < _seats; i++) {
      if (_botSeats.contains(i) || !_alive[i]) continue;
      final dist = (_pos[i] - p).distance;
      if (dist < best) {
        best = dist;
        nearest = i;
      }
    }
    if (nearest >= 0 && best < 0.2) {
      _dragBall = nearest;
      _dragStart = p;
      _dragNow = p;
    }
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_dragBall < 0) return;
    setState(() => _dragNow = _toNorm(d.localPosition));
  }

  void _onPanEnd(DragEndDetails d) {
    if (_dragBall < 0) return;
    final pull = _dragStart - _dragNow;
    if (pull.distance > 0.03) {
      setState(() {
        _vel[_dragBall] = pull * 6;
        ArcadeJuice.tap();
      });
    }
    _dragBall = -1;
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
              ? 'من غير بوتات هتتدرب لوحدك ضد ٣ بوتات في الحلبة'
              : 'البوتات بتكمّل لحد ٤ لاعبين',
          style: _t(14, w: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
        _bigChoice('لا', () => _startMatch(_humans, false)),
      ],
    ),
  );

  Alignment _cornerAlignment(int player) {
    if (_seats == 1) return Alignment.topRight;
    if (_seats == 2) {
      return player == 1 ? Alignment.topLeft : Alignment.bottomRight;
    }
    if (player == 0) return Alignment.bottomRight;
    if (player == 1) return Alignment.topLeft;
    return player == 2 ? Alignment.bottomLeft : Alignment.topRight;
  }

  Widget _cornerChip(int player) {
    final color = _playerColors[player];
    return Align(
      alignment: _cornerAlignment(player),
      child: IgnorePointer(
        child: Container(
          margin: const EdgeInsets.all(8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: FlatColors.ink, width: 1.5),
          ),
          child: Text(
            '${_name(player)} • ${_arNum(_roundWins[player])} 🏆',
            style: _t(12, color: FlatDecor.textOn(color)),
          ),
        ),
      ),
    );
  }

  Widget _buildArena() {
    return Column(
      children: [
        Text(
          _practice
              ? 'الجولة ${_arNum(_round)} من ٣ — اطرد البوتات برّه!'
              : 'الجولة ${_arNum(_round)} — أول واحد يكسب جولتين ياخد الماتش',
          style: _t(18),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          _betweenRounds
              ? _message
              : 'باقي ${_arNum(_roundLeft.ceil())} ثانية — ${_message}',
          style: _t(14, w: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              _arenaSize = Size(constraints.maxWidth, constraints.maxHeight);
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              final cx = w / 2;
              final cy = h / 2;
              final r = min(w, h) * _arenaR;
              return GestureDetector(
                onPanStart: _onPanStart,
                onPanUpdate: _onPanUpdate,
                onPanEnd: _onPanEnd,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  decoration: FlatDecor.card(radius: 24),
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      // Arena circle.
                      Positioned(
                        left: cx - r,
                        top: cy - r,
                        child: Container(
                          width: r * 2,
                          height: r * 2,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFFE8F5E9),
                            border: Border.all(color: FlatColors.ink, width: 3),
                          ),
                        ),
                      ),
                      // Slingshot pull line.
                      if (_dragBall >= 0)
                        CustomPaint(
                          size: Size(w, h),
                          painter: _PullPainter(
                            from: Offset(
                              _pos[_dragBall].dx * w,
                              _pos[_dragBall].dy * h,
                            ),
                            to: Offset(_dragNow.dx * w, _dragNow.dy * h),
                            color: _playerColors[_dragBall],
                          ),
                        ),
                      for (var i = 0; i < _seats; i++)
                        if (_alive[i])
                          Positioned(
                            left: _pos[i].dx * w - 22,
                            top: _pos[i].dy * h - 22,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: _playerColors[i],
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: FlatColors.ink,
                                  width: 2,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  '${i + 1}',
                                  style: _t(
                                    18,
                                    color: FlatDecor.textOn(_playerColors[i]),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      for (var i = 0; i < _seats; i++) _cornerChip(i),
                    ],
                  ),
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
              Text('خلصت الجولات!', style: _t(26)),
              const SizedBox(height: 8),
              Text(
                'كسبت ${_arNum(_roundWins[0])} من ٣ جولات 🎾',
                style: _t(20),
              ),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! محدش كسب جولتين 🤝', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'حلبة الإقصاء',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'حلبة الإقصاء',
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
        title: 'حلبة الإقصاء',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'حلبة الإقصاء',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'حلبة دائرية وكل لاعب كورة! اسحب كورتك ورا وسيبها تتفلّك في اللي قدامك عشان تطرده برّه الحلبة. اللي يطير برّه بيطلع من الجولة، وآخر كورة واقفة بتكسب الجولة. أول واحد يكسب جولتين ياخد الماتش!',
          icon: '🎾',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'حلبة الإقصاء',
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

class _PullPainter extends CustomPainter {
  final Offset from;
  final Offset to;
  final Color color;

  const _PullPainter({
    required this.from,
    required this.to,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(from, to, paint);
    canvas.drawCircle(to, 6, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PullPainter old) =>
      old.from != from || old.to != to;
}
