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

class _LaneItem {
  double x; // 0..1 across the band
  int lane; // 0 = upper, 1 = lower
  bool coin; // false = obstacle
  _LaneItem(this.x, this.lane, this.coin);
}

/// المسارين (Twin Lanes): each player owns a horizontal band split into
/// two sub-lanes; obstacles and coins scroll past. Tap the upper or lower
/// half of your band to switch lanes. 45s timer, most points wins; a
/// crash stuns you for 2s instead of eliminating you.
class TwinLanesGame extends StatefulWidget {
  const TwinLanesGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<TwinLanesGame> createState() => _TwinLanesGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _TwinLanesGameState extends State<TwinLanesGame> {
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
  static const int _matchSeconds = 45;
  static const double _tokenX = 0.16;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<int> _lane = [0, 0, 0, 0];
  List<double> _stun = [0, 0, 0, 0];
  List<List<_LaneItem>> _items = [[], [], [], []];
  List<double> _spawnIn = [0, 0, 0, 0];
  List<int> _scores = [0, 0, 0, 0];
  int _bestScore = 0;
  int _secondsLeft = _matchSeconds;
  bool _running = false;
  List<int> _winners = [];
  String _roundId = '';
  Timer? _tickTimer;
  Timer? _clockTimer;

  String _name(int seat) => _botSeats.contains(seat)
      ? 'بوت ${_arNum(seat + 1)}'
      : PlayerNames.name(seat);

  void _cancelTimers() {
    _tickTimer?.cancel();
    _tickTimer = null;
    _clockTimer?.cancel();
    _clockTimer = null;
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
      _lane = List<int>.filled(4, 0);
      _stun = List<double>.filled(4, 0);
      _items = [[], [], [], []];
      _spawnIn = [for (var i = 0; i < 4; i++) 0.5 + _random.nextDouble()];
      _scores = List<int>.filled(4, 0);
      _bestScore = 0;
      _secondsLeft = _matchSeconds;
      _running = true;
      _winners = [];
      _phase = _Phase.playing;
    });
    _tickTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _step(0.05));
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 5 && _secondsLeft > 0) ArcadeJuice.tick();
      if (_secondsLeft <= 0) _endByTime();
    });
  }

  void _step(double dt) {
    const speed = 0.30;
    for (var i = 0; i < _seats; i++) {
      _stun[i] = max(0, _stun[i] - dt);
      _spawnIn[i] -= dt;
      if (_spawnIn[i] <= 0) {
        _items[i].add(
          _LaneItem(
            1.0,
            _random.nextBool() ? 0 : 1,
            _random.nextDouble() < 0.6,
          ),
        );
        _spawnIn[i] = 0.7 + _random.nextDouble() * 0.6;
      }
      for (final it in _items[i]) {
        it.x -= speed * dt;
      }
      // Bots dodge obstacles and chase coins in their lane.
      if (_botSeats.contains(i) && _stun[i] <= 0) {
        for (final it in _items[i]) {
          if (it.x > _tokenX && it.x - _tokenX < 0.25) {
            if (!it.coin && it.lane == _lane[i] && _random.nextDouble() < 0.6) {
              _lane[i] = 1 - _lane[i];
            } else if (it.coin &&
                it.lane != _lane[i] &&
                _random.nextDouble() < 0.4) {
              _lane[i] = it.lane;
            }
            break;
          }
        }
      }
      final done = <_LaneItem>[];
      for (final it in _items[i]) {
        if ((it.x - _tokenX).abs() < 0.05 && it.lane == _lane[i]) {
          if (it.coin) {
            if (_stun[i] <= 0) {
              _scores[i]++;
              _bestScore = max(_bestScore, _scores[i]);
              ArcadeJuice.score();
            }
          } else if (_stun[i] <= 0) {
            _stun[i] = 2;
            ArcadeJuice.hit();
          }
          done.add(it);
        } else if (it.x < -0.05) {
          done.add(it);
        }
      }
      _items[i].removeWhere(done.contains);
    }
  }

  void _switchLane(int player, int lane) {
    if (_phase != _Phase.playing || !_running) return;
    if (_botSeats.contains(player) || _stun[player] > 0) return;
    if (_lane[player] == lane) return;
    ArcadeJuice.tap();
    setState(() => _lane[player] = lane);
  }

  void _endByTime() {
    _running = false;
    _cancelTimers();
    final best = [for (var i = 0; i < _seats; i++) _scores[i]].reduce(max);
    if (_practice || best == 0) {
      _finish([]);
      return;
    }
    _finish([
      for (var i = 0; i < _seats; i++)
        if (_scores[i] == best) i,
    ]);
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
              ? 'من غير بوتات هتتدرب لوحدك وتعدّ العملات'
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
    final stunned = _stun[player] > 0;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: stunned ? 0.12 : 0.28),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color, width: 2),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;
            return GestureDetector(
              key: ValueKey('band_$player'),
              onTapDown: (d) =>
                  _switchLane(player, d.localPosition.dy < h / 2 ? 0 : 1),
              behavior: HitTestBehavior.opaque,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: h / 2 - 1,
                    child: Container(height: 2, color: color),
                  ),
                  for (final it in _items[player])
                    Positioned(
                      left: it.x * w - 13,
                      top: it.lane == 0 ? h * 0.25 - 13 : h * 0.75 - 13,
                      child: Text(
                        it.coin ? '🪙' : '🚧',
                        style: const TextStyle(fontSize: 26).copyWith(
                          fontFamilyFallback: const ['Noto Color Emoji'],
                        ),
                      ),
                    ),
                  Positioned(
                    left: _tokenX * w - 14,
                    top: _lane[player] == 0 ? h * 0.25 - 14 : h * 0.75 - 14,
                    child: Text(
                      stunned ? '🌟' : '🏃',
                      style: const TextStyle(fontSize: 28).copyWith(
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
                        '${_name(player)} • ${_arNum(_scores[player])} 🪙',
                        style: _t(11, color: onColor),
                      ),
                    ),
                  ),
                  if (stunned)
                    Positioned(
                      right: 8,
                      top: h / 2 - 10,
                      child: Text(
                        'مصدوم! ${_stun[player].toStringAsFixed(0)}ث',
                        style: _t(12),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildArena() {
    return Column(
      children: [
        Text(
          _practice
              ? 'لمّ عملات أكتر عدد في ${_arNum(_matchSeconds)} ثانية!'
              : 'أكتر واحد يلمّ عملات في ${_arNum(_matchSeconds)} ثانية يكسب!',
          style: _t(18),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          'باقي ${_arNum(_secondsLeft)} ثانية — دوس فوق أو تحت في حارتك عشان تبدّل المسار',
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
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_practice) ...[
              Text('خلص الوقت!', style: _t(26)),
              const SizedBox(height: 8),
              Text('لمّيت ${_arNum(_bestScore)} عملة 🪙', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! محدش لمّ عملات 🤝', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'المسارين',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'المسارين',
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
        title: 'المسارين',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'المسارين',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'كل لاعب عنده حارة مقسومة مسارين: عملات وعوائق بتعدّي من اليمين للشمال! دوس على النص اللي فوق أو اللي تحت في حارتك عشان تبدّل المسار: لمّ العملات واهرب من العوائق. اللي يخبط بيتعطّل ثانيتين! بعد ٤٥ ثانية الأكتر عملات يكسب.',
          icon: '🛣️',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'المسارين',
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
