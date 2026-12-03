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

/// شوط وما توقعهاش (Keepy Kick): each player owns a corner zone with a
/// ball falling under gravity; tap your zone to kick it back up. Each drop
/// costs a life — 3 lives, last standing wins (most kicks if the 60s cap
/// hits first).
class KeepyKickGame extends StatefulWidget {
  const KeepyKickGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<KeepyKickGame> createState() => _KeepyKickGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _KeepyKickGameState extends State<KeepyKickGame> {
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
  static const int _lives = 3;
  static const int _matchSeconds = 60;
  static const double _gravity = 3.2;
  static const double _kickVy = -1.9;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<double> _y = [0.2, 0.2, 0.2, 0.2];
  List<double> _vy = [0, 0, 0, 0];
  List<double> _x = [0.5, 0.5, 0.5, 0.5];
  List<int> _kicks = [0, 0, 0, 0];
  List<int> _livesLeft = [_lives, _lives, _lives, _lives];
  List<bool> _alive = [true, true, true, true];
  int _bestKicks = 0;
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
      _y = List<double>.filled(4, 0.2);
      _vy = List<double>.filled(4, 0);
      _x = List<double>.filled(4, 0.5);
      _kicks = List<int>.filled(4, 0);
      _livesLeft = List<int>.filled(4, _lives);
      _alive = List<bool>.filled(4, true);
      _bestKicks = 0;
      _secondsLeft = _matchSeconds;
      _running = true;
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
    for (var i = 0; i < _seats; i++) {
      if (!_alive[i]) continue;
      // Bots kick when the ball gets low.
      if (_botSeats.contains(i) && _y[i] > 0.55 && _random.nextDouble() < 0.5) {
        _kick(i, silent: true);
      }
      _vy[i] += _gravity * dt;
      _y[i] += _vy[i] * dt;
      if (_y[i] >= 1.0) {
        // Dropped: lose a life, ball resets at the top.
        _livesLeft[i]--;
        ArcadeJuice.fail();
        if (_livesLeft[i] <= 0) {
          _alive[i] = false;
          _y[i] = 1.0;
        } else {
          _y[i] = 0.15;
          _vy[i] = 0;
          _x[i] = 0.3 + _random.nextDouble() * 0.4;
        }
      }
    }
  }

  void _kick(int player, {bool silent = false}) {
    if (_phase != _Phase.playing || !_running || !_alive[player]) return;
    if (!silent) ArcadeJuice.tap();
    _vy[player] = _kickVy;
    _kicks[player]++;
    _bestKicks = max(_bestKicks, _kicks[player]);
  }

  void _checkEnd() {
    if (_practice) return;
    final standing = [
      for (var i = 0; i < _seats; i++)
        if (_alive[i]) i,
    ];
    if (standing.length <= 1) {
      _finish(standing);
    }
  }

  void _endByTime() {
    _running = false;
    _cancelTimers();
    final best = [for (var i = 0; i < _seats; i++) _kicks[i]].reduce(max);
    if (_practice || best == 0) {
      _finish([]);
      return;
    }
    _finish([
      for (var i = 0; i < _seats; i++)
        if (_kicks[i] == best) i,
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
              ? 'من غير بوتات هتتدرب لوحدك وتعدّ شوطاتك'
              : 'البوتات بتكمّل لحد ٤ لاعبين',
          style: _t(14, w: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
        _bigChoice('لا', () => _startMatch(_humans, false)),
      ],
    ),
  );

  Widget _buildZone(int player) {
    final color = _playerColors[player];
    final onZone = FlatDecor.textOn(color);
    final lives =
        '❤️' * _livesLeft[player] + '💔' * (_lives - _livesLeft[player]);
    return Expanded(
      child: GestureDetector(
        key: ValueKey('zone_$player'),
        onTap: _botSeats.contains(player) || !_alive[player]
            ? null
            : () => setState(() => _kick(player)),
        behavior: HitTestBehavior.opaque,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Ball position is a fraction of the zone; render with a
            // fractionally-sized inner stack via FractionallySizedBox trick:
            // simplest is to scale the positioned offsets by the real size.
            return AnimatedContainer(
              duration: const Duration(milliseconds: 100),
              margin: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: _alive[player] ? 0.9 : 0.35),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color, width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 8,
                      child: Column(
                        children: [
                          Text(
                            _name(player),
                            style: flatCairo(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: onZone,
                            ),
                          ),
                          Text(
                            lives,
                            style: const TextStyle(fontSize: 14).copyWith(
                              fontFamilyFallback: const ['Noto Color Emoji'],
                            ),
                          ),
                          Text(
                            'شوطات: ${_arNum(_kicks[player])}',
                            style: flatCairo(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: onZone,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_alive[player])
                      Positioned(
                        left: _x[player] * constraints.maxWidth - 18,
                        top: _y[player] * constraints.maxHeight - 18,
                        child: Text(
                          '⚽',
                          style: TextStyle(fontSize: 36).copyWith(
                            fontFamilyFallback: const ['Noto Color Emoji'],
                          ),
                        ),
                      )
                    else
                      const Positioned.fill(
                        child: Center(
                          child: Text(
                            '💥 طلع برّه!',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    const Positioned(
                      left: 0,
                      right: 0,
                      bottom: 6,
                      child: Center(
                        child: Text(
                          'دوس هنا تشوط! 👆',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildArena() {
    final zones = List.generate(_seats, _buildZone);
    return Column(
      children: [
        Text(
          _practice
              ? 'شوط الكورة قبل ما تقع — ٣ قلوب بس!'
              : 'آخر واحد واقف يكسب — كل وقوع بيخسّرك قلب!',
          style: _t(18),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          'باقي ${_arNum(_secondsLeft)} ثانية',
          style: _t(16, w: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _seats == 1
              ? Column(children: [zones[0]])
              : _seats == 2
              ? Column(children: [zones[1], zones[0]])
              : Column(
                  children: [
                    Expanded(child: Row(children: [zones[1], zones[0]])),
                    Expanded(
                      child: Row(
                        children: _seats == 4
                            ? [zones[3], zones[2]]
                            : [const Expanded(child: SizedBox()), zones[2]],
                      ),
                    ),
                  ],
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
              Text('شطت ${_arNum(_bestKicks)} شوطة ⚽', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! محدش شاط ولا شوطة 🤝', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'شوط وما توقعهاش',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'شوط وما توقعهاش',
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
        title: 'شوط وما توقعهاش',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'شوط وما توقعهاش',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'كل لاعب عنده كورة بتقع بالجاذبية في ركنه.. دوس على ركنك عشان تشوطها لفوق قبل ما تلمس الأرض! كل وقوع بيخسّرك قلب من التلاتة، وآخر واحد واقف يكسب. ولو خلصت الدقيقة، اللي شاط أكتر يكسب!',
          icon: '⚽',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'شوط وما توقعهاش',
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
