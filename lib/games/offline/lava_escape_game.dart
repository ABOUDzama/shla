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

/// اهرب من الحمم (Lava Escape): 4 vertical lanes, platforms scrolling
/// down, lava rising from below. Tap your lane to jump to the next
/// platform up; miss and you slip toward the lava. Last survivor wins;
/// 60s cap, highest climber wins on tie.
class LavaEscapeGame extends StatefulWidget {
  const LavaEscapeGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<LavaEscapeGame> createState() => _LavaEscapeGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _LavaEscapeGameState extends State<LavaEscapeGame> {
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
  static const int _matchSeconds = 60;
  static const double _scrollSpeed = 0.05;
  static const double _lavaRise = 0.006;
  static const double _jumpReach = 0.24;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  // Platforms per player: y positions 0..1 scrolling down.
  List<List<double>> _platforms = [[], [], [], []];
  // Index of the platform each player stands on (-1 = none).
  List<int> _onPlatform = [-1, -1, -1, -1];
  List<double> _spawnIn = [0, 0, 0, 0];
  List<double> _height = [0, 0, 0, 0];
  List<bool> _alive = [true, true, true, true];
  double _lavaY = 1.0;
  int _secondsLeft = _matchSeconds;
  bool _running = false;
  String _message = 'دوس على حارتك عشان تنط للطوبة اللي فوق!';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _tickTimer;
  Timer? _clockTimer;

  String _name(int seat) => _botSeats.contains(seat)
      ? 'بوت ${_arNum(seat + 1)}'
      : PlayerNames.name(seat);

  double _playerY(int i) {
    if (_onPlatform[i] < 0 || _onPlatform[i] >= _platforms[i].length) {
      return 0.9;
    }
    return _platforms[i][_onPlatform[i]];
  }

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
      _platforms = [
        for (var i = 0; i < 4; i++) [0.85, 0.65, 0.45, 0.25, 0.08],
      ];
      _onPlatform = List<int>.filled(4, 0);
      _spawnIn = List<double>.filled(4, 1.2);
      _height = List<double>.filled(4, 0);
      _alive = List<bool>.filled(4, true);
      _lavaY = 1.0;
      _secondsLeft = _matchSeconds;
      _running = true;
      _message = 'دوس على حارتك عشان تنط للطوبة اللي فوق!';
      _winners = [];
      _phase = _Phase.playing;
    });
    _tickTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _step(0.05));
      _checkEnd();
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 5 && _secondsLeft > 0) ArcadeJuice.tick();
      if (_secondsLeft <= 0) _endByTime();
    });
  }

  void _step(double dt) {
    _lavaY = max(0.55, _lavaY - _lavaRise * dt);
    for (var i = 0; i < _seats; i++) {
      if (!_alive[i]) continue;
      // Platforms scroll down.
      for (var p = 0; p < _platforms[i].length; p++) {
        _platforms[i][p] += _scrollSpeed * dt;
      }
      _platforms[i].removeWhere((y) => y > 1.05);
      // Fix the standing index after removals (only trailing platforms
      // scroll off, so indices below the player are unaffected; if the
      // player's own platform scrolled off, they fall).
      if (_onPlatform[i] >= _platforms[i].length) {
        _alive[i] = false;
        ArcadeJuice.hit();
        _message = '${_name(i)} وقع في الحمم! 🌋';
        continue;
      }
      _spawnIn[i] -= dt;
      if (_spawnIn[i] <= 0) {
        _platforms[i].insert(0, 0.0);
        if (_onPlatform[i] >= 0) _onPlatform[i]++;
        _spawnIn[i] = 1.0 + _random.nextDouble() * 0.8;
      }
      // Bots jump when a platform is in reach above them.
      if (_botSeats.contains(i)) {
        final y = _playerY(i);
        final above = _platforms[i]
            .where((p) => p < y - 0.02 && y - p <= _jumpReach)
            .toList();
        if (above.isNotEmpty && _random.nextDouble() < 0.5) {
          _jump(i);
        }
      }
      // Lava catches the player.
      if (_playerY(i) > _lavaY) {
        _alive[i] = false;
        ArcadeJuice.hit();
        _message = 'الحمم لحقت ${_name(i)}! 🌋';
      }
    }
  }

  void _jump(int player) {
    if (_phase != _Phase.playing || !_running || !_alive[player]) return;
    final y = _playerY(player);
    // Nearest platform above within reach.
    var bestIdx = -1;
    var bestGap = double.infinity;
    for (var p = 0; p < _platforms[player].length; p++) {
      final gap = y - _platforms[player][p];
      if (gap > 0.02 && gap <= _jumpReach && gap < bestGap) {
        bestGap = gap;
        bestIdx = p;
      }
    }
    if (bestIdx >= 0) {
      _onPlatform[player] = bestIdx;
      _height[player] += bestGap;
      ArcadeJuice.tap();
      if (_playerY(player) < 0.08) {
        // Escaped over the top: bonus height, respawn near the bottom.
        _height[player] += 0.5;
        _platforms[player] = [0.9, 0.7, 0.5, 0.3, 0.1];
        _onPlatform[player] = 0;
        _message = '${_name(player)} هرب لفوق! 🌋 +نص';
        ArcadeJuice.score();
      }
    } else {
      // No platform in reach: slip down toward the lava.
      ArcadeJuice.fail();
      _platforms[player][_onPlatform[player]] = (_playerY(player) + 0.06).clamp(
        0.0,
        1.0,
      );
    }
  }

  void _checkEnd() {
    if (_practice) return;
    final standing = [
      for (var i = 0; i < _seats; i++)
        if (_alive[i]) i,
    ];
    if (standing.length > 1) return;
    if (standing.length == 1) {
      _finish(standing);
      return;
    }
    // Everybody burned at once: highest climber wins (0 = draw).
    final best = [for (var i = 0; i < _seats; i++) _height[i]].reduce(max);
    if (best <= 0) {
      _finish([]);
      return;
    }
    _finish([
      for (var i = 0; i < _seats; i++)
        if ((_height[i] - best).abs() < 0.01) i,
    ]);
  }

  void _endByTime() {
    _running = false;
    _cancelTimers();
    final best = [for (var i = 0; i < _seats; i++) _height[i]].reduce(max);
    if (_practice || best <= 0) {
      _finish([]);
      return;
    }
    _finish([
      for (var i = 0; i < _seats; i++)
        if ((_height[i] - best).abs() < 0.01) i,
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
              ? 'من غير بوتات هتتدرب لوحدك وتشوف هتطلع قد إيه'
              : 'البوتات بتكمّل لحد ٤ لاعبين',
          style: _t(14, w: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
        _bigChoice('لا', () => _startMatch(_humans, false)),
      ],
    ),
  );

  Widget _buildLane(int player) {
    final color = _playerColors[player];
    final onColor = FlatDecor.textOn(color);
    final y = _playerY(player);
    return Expanded(
      child: GestureDetector(
        key: ValueKey('lane_$player'),
        onTap: _botSeats.contains(player) || !_alive[player]
            ? null
            : () => setState(() => _jump(player)),
        behavior: HitTestBehavior.opaque,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: _alive[player] ? 0.18 : 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color, width: 2),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              return Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  // Lava at the bottom.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: _lavaY * h,
                    bottom: 0,
                    child: Container(
                      color: const Color(0xFFE5484D),
                      child: Center(
                        child: Text(
                          '🌋',
                          style: TextStyle(fontSize: 22).copyWith(
                            fontFamilyFallback: const ['Noto Color Emoji'],
                          ),
                        ),
                      ),
                    ),
                  ),
                  for (final p in _platforms[player])
                    if (p >= 0 && p <= 1)
                      Positioned(
                        left: 6,
                        right: 6,
                        top: p * h - 5,
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(
                            color: FlatColors.tileWhite,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: FlatColors.ink,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                  if (_alive[player])
                    Positioned(
                      left: w / 2 - 15,
                      top: y * h - 34,
                      child: Text(
                        '🧍',
                        style: TextStyle(fontSize: 30).copyWith(
                          fontFamilyFallback: const ['Noto Color Emoji'],
                        ),
                      ),
                    )
                  else
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 8,
                      child: Center(
                        child: Text(
                          '💥',
                          style: TextStyle(fontSize: 24).copyWith(
                            fontFamilyFallback: const ['Noto Color Emoji'],
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 4,
                    child: Center(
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
                          '${_name(player)} • ${_height[player].toStringAsFixed(1)}',
                          style: _t(11, color: onColor),
                        ),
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
              ? 'اطلع أعلى ما تقدر قبل ما الحمم تلحقك!'
              : 'آخر واحد عايش يكسب — الحمم بتطلع!',
          style: _t(18),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          'باقي ${_arNum(_secondsLeft)} ثانية',
          style: _t(16, w: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          _message,
          style: _t(14, w: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            children: [for (var i = 0; i < _seats; i++) _buildLane(i)],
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
              Text(
                'طلعت ${_height[0].toStringAsFixed(1)} متر 🌋',
                style: _t(20),
              ),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! الكل وقع في الحمم 🤝', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'اهرب من الحمم',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'اهرب من الحمم',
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
        title: 'اهرب من الحمم',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'اهرب من الحمم',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'كل لاعب ليه حارة عمودية والطوب نازل من فوق والحمم طالعة من تحت! دوس على حارتك عشان تنط للطوبة اللي فوقك قبل ما الطوبة اللي واقف عليها تنزل للحمم. اللي الحمم تلحقه بيطلع برّه، وآخر واحد عايش يكسب. ولو خلصت الدقيقة، الأعلى تسلّق يكسب!',
          icon: '🌋',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'اهرب من الحمم',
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
