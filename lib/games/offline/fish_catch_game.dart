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

class FishCatchGame extends StatefulWidget {
  const FishCatchGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<FishCatchGame> createState() => _FishCatchGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

enum _FishKind { none, good, poison }

class _FishCatchGameState extends State<FishCatchGame> {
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
  static const int _matchSeconds = 45;
  static const int _toWin = 5;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<int> _scores = [0, 0, 0, 0];
  int _bestScore = 0;
  int _secondsLeft = _matchSeconds;
  bool _running = false;
  _FishKind _fish = _FishKind.none;
  int _fishId = 0;
  String _message = 'استنّوا السمكة..';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _clockTimer;
  Timer? _botTimer;

  void _addTimer(Timer t) => _timers.add(t);

  void _cancelTimers() {
    _clockTimer?.cancel();
    _clockTimer = null;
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
      _scores = List<int>.filled(4, 0);
      _bestScore = 0;
      _secondsLeft = _matchSeconds;
      _running = true;
      _fish = _FishKind.none;
      _message = 'استنّوا السمكة..';
      _winners = [];
      _phase = _Phase.playing;
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 5 && _secondsLeft > 0) ArcadeJuice.tick();
      if (_secondsLeft <= 0) _endByTime();
    });
    _scheduleSpawn();
    if (_botSeats.isNotEmpty) {
      _botTimer = Timer.periodic(const Duration(milliseconds: 150), (_) {
        if (!mounted || _phase != _Phase.playing || !_running) return;
        if (_fish == _FishKind.good) {
          for (final b in _botSeats) {
            if (_random.nextDouble() < 0.22) {
              _botCatch(b);
              break;
            }
          }
        } else if (_fish == _FishKind.poison) {
          for (final b in _botSeats) {
            if (_random.nextDouble() < 0.03) {
              _applyScore(b, -1);
              setState(
                () => _message = 'بوت ${_arNum(b + 1)} أكل السمكة السامة! ☠️',
              );
              break;
            }
          }
        }
      });
    }
  }

  void _scheduleSpawn() {
    final delay = 700 + _random.nextInt(1100);
    _addTimer(
      Timer(Duration(milliseconds: delay), () {
        if (!mounted || _phase != _Phase.playing || !_running) return;
        final id = ++_fishId;
        final poison = _random.nextDouble() < 0.25;
        setState(() {
          _fish = poison ? _FishKind.poison : _FishKind.good;
          _message = poison ? 'سمكة سودا! محدش يدوس!' : 'سمكة! دوس بسرعة!';
        });
        // Poison warning: fail() on purpose, not tick() — tick is the
        // countdown cue, and a warning that sounds like a countdown reads
        // as "hurry up and tap" instead of "don't tap".
        if (poison) ArcadeJuice.fail();
        _addTimer(
          Timer(const Duration(milliseconds: 950), () {
            if (!mounted || _phase != _Phase.playing || !_running) return;
            if (_fishId == id && _fish != _FishKind.none) {
              setState(() {
                _fish = _FishKind.none;
                _message = 'راحت.. استنّوا اللي بعدها';
              });
              _scheduleSpawn();
            }
          }),
        );
      }),
    );
  }

  void _applyScore(int player, int delta) {
    setState(() {
      _scores[player] = max(0, _scores[player] + delta);
      _bestScore = max(_bestScore, _scores[player]);
    });
  }

  void _botCatch(int bot) {
    if (_fish != _FishKind.good || _phase != _Phase.playing) return;
    _fish = _FishKind.none;
    ArcadeJuice.score();
    _applyScore(bot, 1);
    setState(() => _message = 'بوت ${_arNum(bot + 1)} صاد السمكة! 🐟');
    if (!_practice && _scores[bot] >= _toWin) {
      _finish([bot]);
      return;
    }
    _scheduleSpawn();
  }

  void _tap(int player) {
    if (_phase != _Phase.playing || !_running) return;
    if (_botSeats.contains(player)) return;
    if (_fish == _FishKind.good) {
      _fish = _FishKind.none;
      ArcadeJuice.score();
      _applyScore(player, 1);
      setState(() => _message = '${PlayerNames.name(player)} صاد السمكة! 🐟');
      if (!_practice && _scores[player] >= _toWin) {
        _finish([player]);
        return;
      }
      _scheduleSpawn();
    } else if (_fish == _FishKind.poison) {
      _fish = _FishKind.none;
      ArcadeJuice.fail();
      _applyScore(player, -1);
      setState(
        () => _message = '${PlayerNames.name(player)} أكل السمكة السامة! ☠️ −١',
      );
      _scheduleSpawn();
    } else {
      ArcadeJuice.fail();
      _applyScore(player, -1);
      setState(
        () => _message = '${PlayerNames.name(player)} داس قبل ما تطلع سمكة! −١',
      );
    }
  }

  void _endByTime() {
    _running = false;
    _clockTimer?.cancel();
    _clockTimer = null;
    _botTimer?.cancel();
    _botTimer = null;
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
              ? 'من غير بوتات هتتدرب لوحدك وتشوف أعلى عدد سمك'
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
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: onZone,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _arNum(_scores[player]),
            style: flatCairo(
              fontSize: 40,
              fontWeight: FontWeight.w900,
              color: onZone,
            ),
          ),
          Text(
            'دوس هنا تصطاد! 🎣',
            style: flatCairo(
              fontSize: 13,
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
            color: color.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color, width: 2),
          ),
          child: isTop ? Transform.rotate(angle: pi, child: content) : content,
        ),
      ),
    );
  }

  Widget _buildCentre() {
    final fishEmoji = _fish == _FishKind.good
        ? '🐟'
        : _fish == _FishKind.poison
        ? '☠️'
        : '🌊';
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: FlatDecor.card(radius: 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: _fish == _FishKind.none ? 70 : 110,
              height: _fish == _FishKind.none ? 70 : 110,
              decoration: BoxDecoration(
                color: _fish == _FishKind.poison
                    ? Colors.black87
                    : _fish == _FishKind.good
                    ? const Color(0xFF4D8DFF).withValues(alpha: 0.25)
                    : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: _fish == _FishKind.none
                      ? FlatColors.border
                      : _playerColors[0],
                  width: 3,
                ),
              ),
              child: Center(
                child: Text(
                  fishEmoji,
                  style: const TextStyle(
                    fontSize: 52,
                  ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(_message, style: _t(16), textAlign: TextAlign.center),
          ],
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
              ? 'اصطاد أكتر سمك تقدر عليه!'
              : 'أول واحد يوصل ${_arNum(_toWin)} سمكات يكسب',
          style: _t(20),
        ),
        const SizedBox(height: 2),
        Text(
          'باقي ${_arNum(_secondsLeft)} ثانية',
          style: _t(16, w: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _seats == 1
              ? Column(
                  children: [
                    Expanded(child: _buildCentre()),
                    zones[0],
                  ],
                )
              : _seats == 2
              ? Column(
                  children: [
                    zones[1],
                    Expanded(child: _buildCentre()),
                    zones[0],
                  ],
                )
              : Column(
                  children: [
                    Expanded(child: Row(children: [zones[1], zones[0]])),
                    Expanded(child: _buildCentre()),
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
              Text('خلص الوقت!', style: _t(26)),
              const SizedBox(height: 8),
              Text('اصطدت ${_arNum(_bestScore)} سمكة 🐟', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! محدش صاد سمك', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'صيد السمك',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'صيد السمك',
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
        title: 'صيد السمك',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'صيد السمك',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'سمكة بتطلع في النص فجأة.. أول واحد يدوس على ركنه بعد ما تطلع السمكة الحلوة ياخد نقطة! بس خد بالك: السمكة السودا سامة، واللي يدوس عليها أو يدوس قبل ما تطلع سمكة بيخسر نقطة. أول واحد يوصل ٥ سمكات يكسب، ولو خلصت الـ٤٥ ثانية الأعلى نقاط يكسب!',
          icon: '🐟',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'صيد السمك',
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
