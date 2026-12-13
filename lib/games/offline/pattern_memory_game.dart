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

class PatternMemoryGame extends StatefulWidget {
  const PatternMemoryGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<PatternMemoryGame> createState() => _PatternMemoryGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _PatternMemoryGameState extends State<PatternMemoryGame> {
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
  static const Color _gold = Color(0xFFFFC233);
  // A run cannot grow forever: at 12 cells the run ends with the maximum
  // best instead of adding another cell.
  static const int _maxSequenceLength = 12;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<int> _best = [0, 0, 0, 0];
  int _current = 0;
  List<int> _sequence = [];
  bool _showing = false;
  bool _input = false;
  int? _litCell;
  int _inputIndex = 0;
  int _botTargetLength = 0;
  String _status = '';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _botTimer;

  void _addTimer(Timer t) {
    // Prune timers that already fired or were cancelled so the list does
    // not grow with a dead entry per sequence step.
    _timers.removeWhere((timer) => !timer.isActive);
    _timers.add(t);
  }

  void _cancelTimers() {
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

  bool get _isBotTurn => _botSeats.contains(_current);

  int _nextCell() {
    var cell = _random.nextInt(9);
    while (_sequence.isNotEmpty && cell == _sequence.last) {
      cell = _random.nextInt(9);
    }
    return cell;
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
      _best = List<int>.filled(4, 0);
      _current = 0;
      _winners = [];
      _phase = _Phase.playing;
    });
    _startRun();
  }

  void _startRun() {
    final seq = <int>[];
    for (var i = 0; i < 3; i++) {
      var cell = _random.nextInt(9);
      while (seq.isNotEmpty && cell == seq.last) {
        cell = _random.nextInt(9);
      }
      seq.add(cell);
    }
    setState(() {
      _sequence = seq;
      _status = 'شاهد النمط…';
    });
    if (_isBotTurn) {
      _botTargetLength = 3 + _random.nextInt(4);
    }
    _showSequence();
  }

  void _showSequence() {
    setState(() {
      _showing = true;
      _input = false;
      _inputIndex = 0;
      _litCell = null;
    });
    var step = 0;
    _addTimer(
      Timer.periodic(const Duration(milliseconds: 650), (timer) {
        if (!mounted || _phase != _Phase.playing) {
          timer.cancel();
          return;
        }
        if (step >= _sequence.length) {
          timer.cancel();
          if (!mounted || _phase != _Phase.playing) return;
          setState(() {
            _showing = false;
            _litCell = null;
            _input = true;
            _status = 'كرّر النمط!';
          });
          if (_isBotTurn) _botPlay();
          return;
        }
        final cell = _sequence[step];
        step++;
        setState(() => _litCell = cell);
        ArcadeJuice.tick();
        _addTimer(
          Timer(const Duration(milliseconds: 400), () {
            if (mounted && _phase == _Phase.playing && _litCell == cell) {
              setState(() => _litCell = null);
            }
          }),
        );
      }),
    );
  }

  void _botPlay() {
    _botTimer?.cancel();
    _botTimer = Timer.periodic(const Duration(milliseconds: 700), (timer) {
      if (!mounted || _phase != _Phase.playing || !_isBotTurn) {
        timer.cancel();
        return;
      }
      if (!_input) return;
      if (_sequence.length >= _botTargetLength &&
          _inputIndex == _sequence.length - 1) {
        timer.cancel();
        var wrong = _random.nextInt(9);
        while (wrong == _sequence[_inputIndex]) {
          wrong = _random.nextInt(9);
        }
        _tapCell(wrong);
        return;
      }
      _tapCell(_sequence[_inputIndex]);
    });
  }

  void _tapCell(int cell) {
    if (_phase != _Phase.playing || !_input) return;
    if (cell == _sequence[_inputIndex]) {
      ArcadeJuice.tap();
      _inputIndex++;
      if (_inputIndex >= _sequence.length) {
        ArcadeJuice.score();
        final reachedCap = _sequence.length >= _maxSequenceLength;
        setState(() {
          _best[_current] = max(_best[_current], _sequence.length);
          _input = false;
          _status = reachedCap
              ? 'وصلت لأطول نمط ($_maxSequenceLength)! 🎉'
              : 'صح! النمط بيطوّل…';
        });
        if (reachedCap) {
          // Cap reached: the run ends here with the maximum best.
          _addTimer(
            Timer(const Duration(milliseconds: 1200), () {
              if (mounted && _phase == _Phase.playing) _endRun();
            }),
          );
          return;
        }
        _addTimer(
          Timer(const Duration(milliseconds: 900), () {
            if (!mounted || _phase != _Phase.playing) return;
            setState(() => _sequence = [..._sequence, _nextCell()]);
            _showSequence();
          }),
        );
      }
    } else {
      ArcadeJuice.fail();
      _endRun();
    }
  }

  void _endRun() {
    _cancelTimers();
    setState(() {
      _input = false;
      _showing = false;
      _litCell = null;
    });
    if (_practice) {
      _finish();
      return;
    }
    _current++;
    if (_current >= _seats) {
      _finish();
      return;
    }
    _addTimer(
      Timer(const Duration(milliseconds: 900), () {
        if (mounted && _phase == _Phase.playing) _startRun();
      }),
    );
    setState(() {
      final label = _botSeats.contains(_current)
          ? 'بوت ${_arNum(_current + 1)}'
          : PlayerNames.name(_current);
      _status = 'دور $label…';
    });
  }

  void _finish() {
    if (_phase == _Phase.over) return;
    _cancelTimers();
    final best = [for (var i = 0; i < _seats; i++) _best[i]].reduce(max);
    // A 0-0 finish is a draw: nobody is crowned, no win is recorded.
    final winners = best == 0
        ? <int>[]
        : [
            for (var i = 0; i < _seats; i++)
              if (_best[i] == best) i,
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
              ? 'من غير بوتات هتتدرب لوحدك وتشوف أطول نمط'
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
                  color: FlatColors.tileWhite,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: _playerColors[i],
                    width: _current == i ? 3 : 2,
                  ),
                ),
                child: Text(
                  '${_botSeats.contains(i) ? 'بوت ${_arNum(i + 1)}' : PlayerNames.name(i)}: ${_arNum(_best[i])}',
                  style: _t(14),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(_practice ? 'ركّز واحفظ النمط!' : 'دور $label', style: _t(20)),
        const SizedBox(height: 4),
        Text(_status, style: _t(16, w: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(
          'طول النمط: ${_arNum(_sequence.length)}',
          style: _t(16, w: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                itemCount: 9,
                itemBuilder: (context, i) {
                  final lit = _litCell == i;
                  return GestureDetector(
                    onTap: _isBotTurn ? null : () => _tapCell(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      decoration: BoxDecoration(
                        color: lit
                            ? _gold
                            : _playerColors[_current].withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: lit ? FlatColors.ink : _playerColors[_current],
                          width: lit ? 3 : 2,
                        ),
                      ),
                      child: Center(
                        child: Text(lit ? '🌟' : '', style: _t(28)),
                      ),
                    ),
                  );
                },
              ),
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
    final best = _best.reduce(max);
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_practice) ...[
              Text('انتهت جولتك!', style: _t(26)),
              const SizedBox(height: 8),
              Text('أطول نمط كرّرته: ${_arNum(_best[0])}', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              // 0-0 draw: nobody won, no win recorded.
              Text('تعادل! محدش كسب 🤝', style: _t(26)),
              const SizedBox(height: 8),
              Text('محدش كرّر النمط', style: _t(18)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'كرِّر النمط',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text('أطول نمط: ${_arNum(best)}', style: _t(18)),
            ] else ...[
              VictoryFriends(
                gameTitle: 'كرِّر النمط',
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
        title: 'كرِّر النمط',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'كرِّر النمط',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'الشبكة هتنوّر مربعات ورا بعض.. احفظ الترتيب وكرّره بدوسك على نفس المربعات! كل مرة تنجح النمط بيطوّل مربع زيادة، وغلطة واحدة بتنهي جولتك. أطول نمط صحيح يكسب!',
          icon: '🧠',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'كرِّر النمط',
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
