import 'package:flutter/material.dart';
import '../../services/raw_data_manager.dart';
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

class ReactorQuizGame extends StatefulWidget {
  const ReactorQuizGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<ReactorQuizGame> createState() => _ReactorQuizGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _ReactorQuizGameState extends State<ReactorQuizGame> {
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
  static const int _totalPrompts = 10;
  static const int _toWin = 7;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<int> _scores = [0, 0, 0, 0];
  int _bestScore = 0;
  int _promptIndex = 0;
  String _promptText = '';
  bool _promptTrue = true;
  bool _promptLocked = false;
  int? _lockedBy;
  String _message = 'استنّوا السؤال..';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _promptTimer;

  void _addTimer(Timer t) => _timers.add(t);

  void _cancelTimers() {
    _promptTimer?.cancel();
    _promptTimer = null;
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
      _promptIndex = 0;
      _message = 'استنّوا السؤال..';
      _winners = [];
      _phase = _Phase.playing;
    });
    _loadPackPrompts();
    _nextPrompt();
  }

  void _nextPrompt() {
    if (_phase != _Phase.playing) return;
    if (_promptIndex >= _totalPrompts) {
      _endByPrompts();
      return;
    }
    final gen = _generatePrompt();
    setState(() {
      _promptIndex++;
      _promptText = gen.$1;
      _promptTrue = gen.$2;
      _promptLocked = false;
      _lockedBy = null;
      _message = 'صح ولا غلط؟ دوس بسرعة لو صح!';
    });
    ArcadeJuice.tick();
    for (final b in _botSeats) {
      final delay = 600 + _random.nextInt(1200);
      _addTimer(
        Timer(Duration(milliseconds: delay), () {
          if (!mounted || _phase != _Phase.playing) return;
          if (_promptLocked) return;
          final shouldTap = _promptTrue
              ? _random.nextDouble() < 0.8
              : _random.nextDouble() < 0.2;
          if (shouldTap) _answer(b);
        }),
      );
    }
    _promptTimer?.cancel();
    _promptTimer = Timer(const Duration(milliseconds: 3500), () {
      if (!mounted || _phase != _Phase.playing) return;
      if (!_promptLocked) {
        setState(
          () => _message =
              'محدش داس! السؤال كان ${_promptTrue ? 'صح ✅' : 'غلط ❌'}',
        );
      }
      _addTimer(
        Timer(const Duration(milliseconds: 1100), () {
          if (mounted && _phase == _Phase.playing) _nextPrompt();
        }),
      );
    });
  }

  /// أسئلة الباك المختار (لو المستخدم عمل باك صح/غلط)، مرتّبة عشوائي مرة واحدة.
  List<(String, bool)>? _packPrompts;

  void _loadPackPrompts() {
    final chosen = RawDataManager.chosenPackItems('reactor_quiz');
    if (chosen == null) {
      _packPrompts = null;
      return;
    }
    final out = <(String, bool)>[];
    for (final it in chosen) {
      final t = (it['statement'] ?? it['text'] ?? it['question'])
          ?.toString()
          .trim();
      if (t == null || t.isEmpty) continue;
      final raw = it['is_true'] ?? it['true'] ?? it['answer'];
      final isTrue = raw is bool
          ? raw
          : (raw?.toString().trim() == 'صح' || raw?.toString().trim() == 'true');
      out.add((t, isTrue));
    }
    out.shuffle(_random);
    _packPrompts = out.isEmpty ? null : out;
  }

  (String, bool) _generatePrompt() {
    final pack = _packPrompts;
    if (pack != null && pack.isNotEmpty) {
      final next = pack.removeLast();
      return next;
    }
    final kind = _random.nextInt(4);
    int a, b, correct;
    String op;
    if (kind == 0) {
      a = 2 + _random.nextInt(8);
      b = 2 + _random.nextInt(8);
      correct = a + b;
      op = '+';
    } else if (kind == 1) {
      a = 4 + _random.nextInt(9);
      b = 1 + _random.nextInt(a - 1);
      correct = a - b;
      op = '−';
    } else if (kind == 2) {
      a = 2 + _random.nextInt(6);
      b = 2 + _random.nextInt(6);
      correct = a * b;
      op = '×';
    } else {
      b = 2 + _random.nextInt(5);
      correct = 2 + _random.nextInt(6);
      a = b * correct;
      op = '÷';
    }
    final showTrue = _random.nextDouble() < 0.6;
    final shown = showTrue ? correct : correct + (_random.nextBool() ? 1 : 2);
    return ('${_arNum(a)} $op ${_arNum(b)} = ${_arNum(shown)}؟', showTrue);
  }

  void _answer(int player) {
    if (_phase != _Phase.playing || _promptLocked) return;
    _promptLocked = true;
    _lockedBy = player;
    final name = _botSeats.contains(player)
        ? 'بوت ${_arNum(player + 1)}'
        : PlayerNames.name(player);
    if (_promptTrue) {
      ArcadeJuice.score();
      setState(() {
        _scores[player]++;
        _bestScore = max(_bestScore, _scores[player]);
        _message = '$name داس صح! ✅ +١';
      });
      if (!_practice && _scores[player] >= _toWin) {
        _promptTimer?.cancel();
        _promptTimer = null;
        _finish([player]);
      }
    } else {
      ArcadeJuice.fail();
      setState(() {
        _scores[player] = max(0, _scores[player] - 1);
        _message = '$name داس غلط! ❌ السؤال كان غلط −١';
      });
    }
  }

  void _tap(int player) {
    if (_phase != _Phase.playing || _promptLocked) return;
    if (_botSeats.contains(player)) return;
    _answer(player);
  }

  void _endByPrompts() {
    _promptTimer?.cancel();
    _promptTimer = null;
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
              ? 'من غير بوتات هتتدرب لوحدك وتشوف أعلى عدد إجابات صح'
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
    final locked = _promptLocked && _lockedBy == player;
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
            locked ? 'داس! ✋' : 'دوس لو صح! ✅',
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
            color: color.withValues(alpha: locked ? 1.0 : 0.9),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: locked ? Colors.white : color,
              width: locked ? 4 : 2,
            ),
          ),
          child: isTop ? Transform.rotate(angle: pi, child: content) : content,
        ),
      ),
    );
  }

  Widget _buildCentre() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: FlatDecor.card(radius: 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '🧠',
              style: TextStyle(
                fontSize: 44,
              ).copyWith(fontFamilyFallback: ['Noto Color Emoji']),
            ),
            const SizedBox(height: 8),
            Text(_promptText, style: _t(34), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              _message,
              style: _t(16, w: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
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
              ? 'السؤال ${_arNum(_promptIndex)} من ${_arNum(_totalPrompts)}'
              : 'السؤال ${_arNum(_promptIndex)} من ${_arNum(_totalPrompts)} — أول واحد يوصل ${_arNum(_toWin)}',
          style: _t(20),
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
              Text('خلصت الأسئلة!', style: _t(26)),
              const SizedBox(height: 8),
              Text(
                'جبت ${_arNum(_bestScore)} إجابة صح من ${_arNum(_totalPrompts)} 🧠',
                style: _t(20),
              ),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! محدش جاب نقاط', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'صح ولا غلط؟',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'صح ولا غلط؟',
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
                Text('تعادل مع البوت!', style: _t(16, w: FontWeight.w700)),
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
        title: 'صح ولا غلط؟',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'صح ولا غلط؟',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'مسألة حساب بتطلع في النص؛ دوس على ركنك بسرعة قبل غيرك.\nأول واحد يدوس بس هو اللي بيتحسب، ولو الجواب غلط بتخسر نقطة.\n١٠ أسئلة، وأول واحد يوصل ٧ نقاط (أو الأعلى في الآخر) يكسب.',
          icon: '🧠',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'صح ولا غلط؟',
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
