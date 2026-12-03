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

class TapRaceGame extends StatefulWidget {
  const TapRaceGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<TapRaceGame> createState() => _TapRaceGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _TapRaceGameState extends State<TapRaceGame> {
  bool _showIntro = true;
  bool _entranceFaded = false;
  _Phase _phase = _Phase.pickPlayers;
  late final Random _random = widget.randomSeed != null
      ? Random(widget.randomSeed!)
      : Random();
  final List<Timer> _timers = [];

  static const List<Color> _playerColors = [
    Color(0xFFFF8A5C),
    Color(0xFF4D8DFF),
    Color(0xFF35C99E),
    Color(0xFFFF6FA5),
  ];
  static const int _raceSeconds = 10;
  static const int _racesToWin = 2;
  // A match of only tied races could run forever: cap the total races and
  // decide on cumulative taps instead.
  static const int _maxRaces = 5;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<int> _taps = [0, 0, 0, 0];
  List<int> _raceWins = [0, 0, 0, 0];
  // Cumulative taps per player across all races: tiebreak when the race cap
  // is hit without anyone winning two races.
  List<int> _totalTaps = [0, 0, 0, 0];
  int _bestTaps = 0;
  int _race = 1;
  int _secondsLeft = _raceSeconds;
  bool _racing = false;
  int? _lastRaceWinner;
  List<int> _winners = [];
  String _roundId = '';
  Timer? _raceTimer;
  Timer? _botTimer;

  void _addTimer(Timer t) => _timers.add(t);

  void _cancelTimers() {
    _raceTimer?.cancel();
    _raceTimer = null;
    _botTimer?.cancel();
    _botTimer = null;
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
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
      _taps = List<int>.filled(4, 0);
      _raceWins = List<int>.filled(4, 0);
      _totalTaps = List<int>.filled(4, 0);
      _bestTaps = 0;
      _race = 1;
      _racing = false;
      _lastRaceWinner = null;
      _winners = [];
      _phase = _Phase.playing;
    });
  }

  void _startRace() {
    ArcadeJuice.tap();
    _cancelTimers();
    setState(() {
      _taps = List<int>.filled(4, 0);
      _secondsLeft = _raceSeconds;
      _racing = true;
      _lastRaceWinner = null;
    });
    _raceTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase != _Phase.playing || !_racing) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 3 && _secondsLeft > 0) ArcadeJuice.tick();
      if (_secondsLeft <= 0) _endRace();
    });
    if (_botSeats.isNotEmpty) {
      _botTimer = Timer.periodic(const Duration(milliseconds: 120), (_) {
        if (!mounted || _phase != _Phase.playing || !_racing) return;
        setState(() {
          for (final b in _botSeats) {
            if (_random.nextDouble() < 0.55) _taps[b]++;
          }
        });
      });
    }
  }

  void _tap(int player) {
    if (_phase != _Phase.playing || !_racing) return;
    if (_botSeats.contains(player)) return;
    setState(() => _taps[player]++);
  }

  void _endRace() {
    _racing = false;
    _raceTimer?.cancel();
    _raceTimer = null;
    _botTimer?.cancel();
    _botTimer = null;
    final best = [for (var i = 0; i < _seats; i++) _taps[i]].reduce(max);
    final raceWinners = [
      for (var i = 0; i < _seats; i++)
        if (_taps[i] == best) i,
    ];
    for (var i = 0; i < _seats; i++) {
      _totalTaps[i] += _taps[i];
    }
    setState(() {
      _bestTaps = max(_bestTaps, best);
      if (raceWinners.length == 1) {
        _lastRaceWinner = raceWinners.first;
        _raceWins[raceWinners.first]++;
      } else {
        _lastRaceWinner = null;
      }
    });
    if (!_practice &&
        _lastRaceWinner != null &&
        _raceWins[_lastRaceWinner!] >= _racesToWin) {
      _finish([_lastRaceWinner!]);
      return;
    }
    if (_practice && _race >= 3) {
      _finish([]);
      return;
    }
    if (!_practice && _race >= _maxRaces) {
      // Nobody won two races: most total taps across all races wins;
      // a shared best total is a shared win.
      final bestTotal = [
        for (var i = 0; i < _seats; i++) _totalTaps[i],
      ].reduce(max);
      // A 0-0 finish is a draw: nobody is crowned, no win is recorded.
      if (bestTotal == 0) {
        _finish([]);
        return;
      }
      final winners = [
        for (var i = 0; i < _seats; i++)
          if (_totalTaps[i] == bestTotal) i,
      ];
      _finish(winners);
      return;
    }
    setState(() => _race++);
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
              ? 'من غير بوتات هتتدرب لوحدك وتشوف أعلى عدد نقرات'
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
    final isTop = _seats == 2 ? player == 1 : _seats > 2 && player < 2;
    final label = _botSeats.contains(player)
        ? 'بوت ${_arNum(player + 1)}'
        : PlayerNames.name(player);
    final color = _playerColors[player];
    final onZone = FlatDecor.textOn(color);
    final content = Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: flatCairo(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: onZone,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _arNum(_taps[player]),
            style: flatCairo(
              fontSize: 44,
              fontWeight: FontWeight.w900,
              color: onZone,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'فوز بالسباقات: ${_arNum(_raceWins[player])}',
            style: flatCairo(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: onZone,
            ),
          ),
        ],
      ),
    );
    return Expanded(
      child: GestureDetector(
        key: ValueKey('zone_$player'),
        onTap: _botSeats.contains(player) ? null : () => _tap(player),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          margin: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: _racing ? 0.95 : 0.55),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color, width: 2),
          ),
          child: isTop ? Transform.rotate(angle: pi, child: content) : content,
        ),
      ),
    );
  }

  Widget _buildArena() {
    final zones = List.generate(_seats, _buildZone);
    final raceLabel = _racing
        ? 'باقي ${_arNum(_secondsLeft)} ثواني.. دوس بسرعة!'
        : _lastRaceWinner == null && _race > 1
        ? 'السباق اللي فات كان تعادل!'
        : _lastRaceWinner != null
        ? 'كسب السباق: ${_botSeats.contains(_lastRaceWinner!) ? 'بوت ${_arNum(_lastRaceWinner! + 1)}' : PlayerNames.name(_lastRaceWinner!)}'
        : 'جهّز صباعك..';
    return Column(
      children: [
        Text(
          _practice
              ? 'السباق ${_arNum(_race)} من ٣'
              : 'السباق ${_arNum(_race)} من ${_arNum(_maxRaces)} — أول واحد يكسب سباقين',
          style: _t(20),
        ),
        const SizedBox(height: 4),
        Text(raceLabel, style: _t(16, w: FontWeight.w700)),
        const SizedBox(height: 8),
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
        const SizedBox(height: 8),
        if (!_racing)
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _startRace,
              child: Text(
                'ابدأ السباق! 👆',
                style: _t(20, color: Colors.white),
              ),
            ),
          ),
        const SizedBox(height: 12),
      ],
    );
  }

  /// Winners who are humans: a mixed human+bot tie crowns and
  /// records only the humans (the over screen notes the tie
  /// with the bot instead of also recording a bot win).
  List<int> get _humanWinners =>
      _winners.where((w) => !_botSeats.contains(w)).toList();

  Widget _buildOver() {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_practice) ...[
              Text('خلصت السباقات!', style: _t(26)),
              const SizedBox(height: 8),
              Text(
                'أعلى عدد نقرات في سباق: ${_arNum(_bestTaps)}',
                style: _t(20),
              ),
            ] else if (_winners.isEmpty) ...[
              // 0-0 draw: nobody won, no win recorded.
              Text('تعادل! محدش كسب 🤝', style: _t(26)),
              const SizedBox(height: 8),
              Text('محدش جاب ولا نقطة', style: _t(18)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'سباق النقر',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'سباق النقر',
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
        title: 'سباق النقر',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'سباق النقر',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'كل واحد ليه ركن في الشاشة.. دوس على ركنك بأسرع ما تقدر لمدة ١٠ ثواني! اللي يدوس أكتر يكسب السباق، وأول واحد يكسب سباقين ياخد الماتش!',
          icon: '👆',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'سباق النقر',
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
