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

class _Obstacle {
  double x; // 0..1 across the band, 1 = right edge
  int side; // 0 = top, 1 = bottom
  _Obstacle(this.x, this.side);
}

/// العدّاء المقلوب (Flip Runner): gravity-flip runner in your own lane
/// band — tap your band to flip floor/ceiling and dodge the blocks. Not
/// endless: 3 rounds (max 5), last survivor or furthest scores the round,
/// first to 2 round-wins takes the match.
class FlipRunnerGame extends StatefulWidget {
  const FlipRunnerGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<FlipRunnerGame> createState() => _FlipRunnerGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _FlipRunnerGameState extends State<FlipRunnerGame> {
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
  static const double _roundSeconds = 25;
  static const double _runnerX = 0.18;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<int> _side = [0, 0, 0, 0];
  List<bool> _alive = [true, true, true, true];
  List<double> _dist = [0, 0, 0, 0];
  List<double> _totalDist = [0, 0, 0, 0];
  List<List<_Obstacle>> _obstacles = [[], [], [], []];
  List<double> _spawnIn = [0, 0, 0, 0];
  List<int> _roundWins = [0, 0, 0, 0];
  int _round = 1;
  double _roundLeft = _roundSeconds;
  bool _running = false;
  bool _betweenRounds = false;
  String _message = 'دوس على حارتك عشان تقلب!';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _tickTimer;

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
    _seats = _practice ? 1 : (withBots ? 4 : humans);
    _botSeats
      ..clear()
      ..addAll([for (var i = humans; i < _seats && withBots; i++) i]);
    setState(() {
      _roundWins = List<int>.filled(4, 0);
      _totalDist = List<double>.filled(4, 0);
      _round = 1;
      _winners = [];
      _phase = _Phase.playing;
    });
    _startRound();
  }

  void _startRound() {
    setState(() {
      _side = List<int>.filled(4, 0);
      _alive = List<bool>.filled(4, true);
      _dist = List<double>.filled(4, 0);
      _obstacles = [[], [], [], []];
      _spawnIn = [for (var i = 0; i < 4; i++) 0.6 + _random.nextDouble()];
      _roundLeft = _roundSeconds;
      _running = true;
      _betweenRounds = false;
      _message = 'الجولة ${_arNum(_round)} — دوس تقلب فوق/تحت!';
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
    final speed =
        0.22 + (_round - 1) * 0.03 + (1 - _roundLeft / _roundSeconds) * 0.08;
    for (var i = 0; i < _seats; i++) {
      if (!_alive[i]) continue;
      _dist[i] += dt;
      _totalDist[i] += dt;
      _spawnIn[i] -= dt;
      if (_spawnIn[i] <= 0) {
        _obstacles[i].add(_Obstacle(1.0, _random.nextBool() ? 0 : 1));
        _spawnIn[i] = 0.7 + _random.nextDouble() * 0.7;
      }
      for (final o in _obstacles[i]) {
        o.x -= speed * dt;
      }
      _obstacles[i].removeWhere((o) => o.x < -0.05);
      // Bots flip when a block on their side is closing in.
      if (_botSeats.contains(i)) {
        for (final o in _obstacles[i]) {
          if (o.side == _side[i] &&
              o.x > _runnerX &&
              o.x - _runnerX < 0.22 &&
              _random.nextDouble() < 0.6) {
            _side[i] = 1 - _side[i];
            break;
          }
        }
      }
      // Collision: a block on the runner's side reaching the runner.
      for (final o in _obstacles[i]) {
        if (o.side == _side[i] && (o.x - _runnerX).abs() < 0.05) {
          _alive[i] = false;
          ArcadeJuice.hit();
          _message = '${_name(i)} خبط في الطوبة! 🧱';
          break;
        }
      }
    }
  }

  void _flip(int player) {
    if (_phase != _Phase.playing || !_running || !_alive[player]) return;
    if (_botSeats.contains(player)) return;
    ArcadeJuice.tap();
    setState(() => _side[player] = 1 - _side[player]);
  }

  void _checkRoundEnd() {
    final aliveCount = [
      for (var i = 0; i < _seats; i++)
        if (_alive[i]) i,
    ].length;
    if (aliveCount > 0 && _roundLeft > 0) return;
    _running = false;
    _tickTimer?.cancel();
    _tickTimer = null;
    List<int> roundWinners;
    if (_roundLeft <= 0) {
      // Time up: every survivor shares the round.
      roundWinners = [
        for (var i = 0; i < _seats; i++)
          if (_alive[i]) i,
      ];
    } else {
      // Everyone out: furthest in this round wins it alone (ties share).
      final best = [for (var i = 0; i < _seats; i++) _dist[i]].reduce(max);
      roundWinners = [
        for (var i = 0; i < _seats; i++)
          if ((_dist[i] - best).abs() < 0.01) i,
      ];
    }
    setState(() {
      for (final w in roundWinners) {
        _roundWins[w]++;
      }
      _betweenRounds = true;
      _message = roundWinners.isEmpty
          ? 'الجولة خلصت من غير فائز!'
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
      // Tie on round wins: furthest total distance decides.
      final tied = [
        for (var i = 0; i < _seats; i++)
          if (_roundWins[i] == best) i,
      ];
      if (tied.length == 1) {
        _finish(tied);
        return;
      }
      final bestDist = [for (final i in tied) _totalDist[i]].reduce(max);
      _finish([
        for (final i in tied)
          if ((_totalDist[i] - bestDist).abs() < 0.01) i,
      ]);
      return;
    }
    // Next round after a short breather.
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
              ? 'من غير بوتات هتتدرب لوحدك ٣ جولات'
              : 'البوتات بتكمّل لحد ٤ لاعبين',
          style: _t(14, w: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
        _bigChoice('لا', () => _startMatch(_humans, false)),
      ],
    ),
  );

  Widget _buildBand(int player) {
    final color = _playerColors[player];
    final onColor = FlatDecor.textOn(color);
    return Expanded(
      child: GestureDetector(
        key: ValueKey('band_$player'),
        onTap: () => _flip(player),
        behavior: HitTestBehavior.opaque,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: _alive[player] ? 0.28 : 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color, width: 2),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              return Stack(
                children: [
                  // Lane divider.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: h / 2 - 1,
                    child: Container(height: 2, color: color),
                  ),
                  for (final o in _obstacles[player])
                    Positioned(
                      left: o.x * w - 12,
                      top: o.side == 0 ? 4 : h - 28,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: const Color(0xFF8D6E63),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: FlatColors.ink, width: 1.5),
                        ),
                        child: Center(
                          child: Text(
                            '🧱',
                            style: TextStyle(fontSize: 14).copyWith(
                              fontFamilyFallback: const ['Noto Color Emoji'],
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: _runnerX * w - 14,
                    top: _side[player] == 0 ? 2 : h - 30,
                    child: Text(
                      _alive[player] ? '🏃' : '💥',
                      style: const TextStyle(fontSize: 26).copyWith(
                        fontFamilyFallback: const ['Noto Color Emoji'],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 6,
                    top: h / 2 - 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${_name(player)} • ${_arNum(_roundWins[player])} 🏆',
                        style: _t(11, color: onColor),
                      ),
                    ),
                  ),
                ],
              );
            },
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
              ? 'الجولة ${_arNum(_round)} من ٣ — اقعد أطول وقت!'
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
          child: Column(
            children: [for (var i = 0; i < _seats; i++) _buildBand(i)],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  List<int> get _humanWinners =>
      _winners.where((w) => !_botSeats.contains(w)).toList();

  Widget _buildOver() {
    final bestDist = [
      for (var i = 0; i < _seats; i++) _totalDist[i],
    ].reduce(max);
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_practice) ...[
              Text('خلصت الجولات!', style: _t(26)),
              const SizedBox(height: 8),
              Text(
                'أطول مسافة: ${bestDist.toStringAsFixed(0)} ثانية 🏃',
                style: _t(20),
              ),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! محدش كسب جولتين 🤝', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'العدّاء المقلوب',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'العدّاء المقلوب',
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
        title: 'العدّاء المقلوب',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'العدّاء المقلوب',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'كل لاعب عنده حارة والعدّاء بيجري لوحده.. دوس على حارتك عشان تقلب الجاذبية بين السقف والأرض وتعدّي من الطوب! اللي يخبط بيطلع من الجولة، وآخر واحد واقف (أو الأبعد لو وقعوا كلهم) بيكسب الجولة. أول واحد يكسب جولتين ياخد الماتش!',
          icon: '🏃',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'العدّاء المقلوب',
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
