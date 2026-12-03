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

class ColourMatchGame extends StatefulWidget {
  const ColourMatchGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<ColourMatchGame> createState() => _ColourMatchGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _ColourMatchGameState extends State<ColourMatchGame> {
  bool _showIntro = true;
  bool _entranceFaded = false;
  _Phase _phase = _Phase.pickPlayers;
  late final Random _random = widget.randomSeed != null
      ? Random(widget.randomSeed!)
      : Random();
  final List<Timer> _timers = [];

  static const List<String> _words = ['أحمر', 'أزرق', 'أخضر', 'أصفر', 'وردي'];
  static const List<Color> _inks = [
    Color(0xFFE5483B),
    Color(0xFF2B5CD6),
    Color(0xFF17795A),
    Color(0xFFE0A800),
    Color(0xFFE5488A),
  ];

  static const List<Color> _playerColors = [
    Color(0xFFFF8A5C),
    Color(0xFF4D8DFF),
    Color(0xFF35C99E),
    Color(0xFFFF6FA5),
  ];

  static const int _totalSeconds = 45;
  static const int _maxLives = 3;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<int> _scores = [0, 0, 0, 0];
  List<int> _lives = [_maxLives, _maxLives, _maxLives, _maxLives];
  int _current = 0;
  int _secondsLeft = _totalSeconds;
  int _wordIndex = 0;
  int _inkIndex = 0;
  String _feedback = '';
  List<int> _winners = [];
  String _roundId = '';

  void _addTimer(Timer t) => _timers.add(t);

  void _cancelTimers() {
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

  bool get _isBotTurn => _botSeats.contains(_current);

  bool _isAlive(int p) => _practice || _lives[p] > 0;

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
      _lives = List<int>.filled(4, _maxLives);
      _current = 0;
      _secondsLeft = _totalSeconds;
      _feedback = '';
      _winners = [];
      _phase = _Phase.playing;
    });
    _newPrompt();
    _addTimer(
      Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _phase != _Phase.playing) return;
        setState(() {
          _secondsLeft--;
        });
        if (_secondsLeft <= 5 && _secondsLeft > 0) ArcadeJuice.tick();
        if (_secondsLeft <= 0) _finishByTime();
      }),
    );
    _maybeBotTurn();
  }

  void _newPrompt() {
    setState(() {
      _wordIndex = _random.nextInt(_words.length);
      if (_random.nextDouble() < 0.7) {
        var ink = _random.nextInt(_inks.length);
        while (ink == _wordIndex) {
          ink = _random.nextInt(_inks.length);
        }
        _inkIndex = ink;
      } else {
        _inkIndex = _wordIndex;
      }
    });
  }

  void _maybeBotTurn() {
    if (!_isBotTurn || _phase != _Phase.playing) return;
    _addTimer(
      Timer(Duration(milliseconds: 900 + _random.nextInt(1200)), () {
        if (!mounted || _phase != _Phase.playing || !_isBotTurn) return;
        if (_random.nextDouble() < 0.75) {
          _answer(_inkIndex);
        } else {
          var wrong = _random.nextInt(_inks.length);
          while (wrong == _inkIndex) {
            wrong = _random.nextInt(_inks.length);
          }
          _answer(wrong);
        }
      }),
    );
  }

  void _answer(int choice) {
    if (_phase != _Phase.playing) return;
    final correct = choice == _inkIndex;
    if (correct) {
      ArcadeJuice.score();
      setState(() {
        _scores[_current]++;
        _feedback = 'صح! 🎉';
      });
    } else {
      ArcadeJuice.fail();
      setState(() {
        _lives[_current]--;
        _feedback = 'غلط! لون الحبر كان ${_words[_inkIndex]}';
      });
    }
    if (_practice) {
      if (_lives[_current] <= 0) {
        _finishByTime();
        return;
      }
      _newPrompt();
      return;
    }
    final aliveCount = [
      for (var i = 0; i < _seats; i++) i,
    ].where((i) => _lives[i] > 0).length;
    if (aliveCount == 0) {
      _finishByTime();
      return;
    }
    var next = _current;
    do {
      next = (next + 1) % _seats;
    } while (_lives[next] <= 0);
    _current = next;
    _newPrompt();
    _maybeBotTurn();
  }

  void _finishByTime() {
    if (_phase == _Phase.over) return;
    if (_phase != _Phase.playing) return;
    _cancelTimers();
    final best = [for (var i = 0; i < _seats; i++) _scores[i]].reduce(max);
    // A 0-0 finish is a draw: nobody is crowned, no win is recorded.
    if (!_practice && best == 0) {
      setState(() {
        _winners = [];
        _phase = _Phase.over;
      });
      return;
    }
    final winners = [
      for (var i = 0; i < _seats; i++)
        if (_scores[i] == best) i,
    ];
    setState(() {
      _winners = winners;
      _phase = _Phase.over;
    });
    if (_practice || winners.any((w) => !_botSeats.contains(w))) {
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
              ? 'من غير بوتات هتتدرب لوحدك وتشوف أعلى نتيجة'
              : 'البوتات بتكمّل لحد ٤ لاعبين',
          style: _t(14, w: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
        _bigChoice('لا', () => _startMatch(_humans, false)),
      ],
    ),
  );

  Widget _buildArena() {
    final label = _botSeats.contains(_current)
        ? 'بوت ${_arNum(_current + 1)}'
        : PlayerNames.name(_current);
    return Column(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < _seats; i++)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _isAlive(i)
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: _playerColors[i],
                    width: _current == i ? 3 : 2,
                  ),
                ),
                child: Text(
                  '${_botSeats.contains(i) ? 'بوت ${_arNum(i + 1)}' : PlayerNames.name(i)}: ${_arNum(_scores[i])} ✅  ${'❤' * _lives[i]}',
                  style: _t(14),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'الوقت: ${_arNum(_secondsLeft)} ثانية',
          style: _t(
            22,
            color: _secondsLeft <= 5 ? const Color(0xFFC63730) : null,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _practice
              ? 'دوس على لون الحبر مش الكلمة!'
              : 'دور $label — دوس على لون الحبر مش الكلمة!',
          style: _t(16),
          textAlign: TextAlign.center,
        ),
        Expanded(
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
              decoration: FlatDecor.card(radius: 24),
              child: Text(
                _words[_wordIndex],
                style: flatCairo(
                  fontSize: 72,
                  fontWeight: FontWeight.w900,
                  color: _inks[_inkIndex],
                ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
              ),
            ),
          ),
        ),
        if (_feedback.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_feedback, style: _t(18)),
          ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < _inks.length; i++)
              GestureDetector(
                onTap: _isBotTurn ? null : () => _answer(i),
                child: Container(
                  width: 100,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: _inks[i],
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: FlatColors.ink, width: 2),
                  ),
                  child: Center(
                    child: Text(
                      _words[i],
                      style:
                          flatCairo(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: FlatDecor.textOn(_inks[i]),
                          ).copyWith(
                            fontFamilyFallback: const ['Noto Color Emoji'],
                          ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  /// Winners who are humans: a mixed human+bot tie crowns and
  /// records only the humans (the over screen notes the tie
  /// with the bot instead of also recording a bot win).
  List<int> get _humanWinners =>
      _winners.where((w) => !_botSeats.contains(w)).toList();

  Widget _buildOver() {
    final best = _scores.reduce(max);
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_practice) ...[
              Text('انتهت الجولة!', style: _t(26)),
              const SizedBox(height: 8),
              Text('نتيجتك: ${_arNum(_scores[0])} إجابة صح', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              // 0-0 draw: nobody won, no win recorded.
              Text('تعادل! محدش كسب 🤝', style: _t(26)),
              const SizedBox(height: 8),
              Text('محدش جاب ولا نقطة', style: _t(18)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'طابِق اللون',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text('أعلى نتيجة: ${_arNum(best)}', style: _t(18)),
            ] else ...[
              VictoryFriends(
                gameTitle: 'طابِق اللون',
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
        title: 'طابِق اللون',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'طابِق اللون',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'الكلمة مكتوبة بلون حبر مختلف عن معناها.. مثلاً كلمة «أحمر» مكتوبة بالأزرق! دوس على الزرار اللي لونه هو لون الحبر مش معنى الكلمة. إجابة صح بنقطة، وإجابة غلط بتضيّع قلب. معاك ٤٥ ثانية و٣ قلوب، وأكتر واحد يجاوب صح يكسب!',
          icon: '🎨',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'طابِق اللون',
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
