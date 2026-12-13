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

class BalloonPopGame extends StatefulWidget {
  const BalloonPopGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<BalloonPopGame> createState() => _BalloonPopGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _BalloonPopGameState extends State<BalloonPopGame> {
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
  static const Color _balloonColor = Color(0xFFFF6FA5);
  static const int _totalRounds = 3;
  static const int _roundsToWin = 2;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<int> _roundWins = [0, 0, 0, 0];
  List<int> _roundLocked = [-1, -1, -1, -1];
  // Cumulative locked sums per player: tiebreak when the round cap is hit
  // without anyone winning two rounds.
  List<int> _totalLocked = [0, 0, 0, 0];
  int _bestLock = 0;
  int _round = 1;
  int _turn = 0;
  int _balloon = 0;
  int _popAt = 15;
  int _botTarget = 10;
  bool _inflating = false;
  bool _betweenRounds = false;
  int? _lastRoundWinner;
  List<int> _winners = [];
  String _roundId = '';
  Timer? _inflateTimer;

  void _addTimer(Timer t) => _timers.add(t);

  void _cancelTimers() {
    _inflateTimer?.cancel();
    _inflateTimer = null;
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

  bool get _isBotTurn => _botSeats.contains(_turn);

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
      _roundLocked = List<int>.filled(4, -1);
      _totalLocked = List<int>.filled(4, 0);
      _bestLock = 0;
      _round = 1;
      _turn = 0;
      _balloon = 0;
      _betweenRounds = false;
      _lastRoundWinner = null;
      _winners = [];
      _phase = _Phase.playing;
    });
    _startTurn();
  }

  void _startTurn() {
    _inflateTimer?.cancel();
    setState(() {
      _balloon = 0;
      _popAt = 10 + _random.nextInt(16);
      _botTarget = 6 + _random.nextInt(13);
      _inflating = true;
    });
    _inflateTimer = Timer.periodic(const Duration(milliseconds: 450), (_) {
      if (!mounted || _phase != _Phase.playing || !_inflating) return;
      setState(() => _balloon++);
      if (_balloon % 5 == 0) ArcadeJuice.tick();
      if (_balloon >= _popAt) {
        _pop();
      } else if (_isBotTurn && _balloon >= _botTarget) {
        _lock();
      }
    });
  }

  void _lock() {
    if (_phase != _Phase.playing || !_inflating) return;
    _inflating = false;
    _inflateTimer?.cancel();
    _inflateTimer = null;
    ArcadeJuice.score();
    setState(() {
      _roundLocked[_turn] = _balloon;
      _bestLock = max(_bestLock, _balloon);
    });
    _advanceTurn();
  }

  void _pop() {
    if (_phase != _Phase.playing || !_inflating) return;
    _inflating = false;
    _inflateTimer?.cancel();
    _inflateTimer = null;
    ArcadeJuice.hit();
    setState(() {
      _roundLocked[_turn] = 0;
    });
    _advanceTurn();
  }

  void _advanceTurn() {
    _turn++;
    if (_turn >= _seats) {
      _endRound();
      return;
    }
    _addTimer(
      Timer(const Duration(milliseconds: 900), () {
        if (mounted && _phase == _Phase.playing) _startTurn();
      }),
    );
  }

  void _endRound() {
    final best = _roundLocked.reduce(max);
    int? roundWinner;
    if (best > 0) {
      final top = [
        for (var i = 0; i < _seats; i++)
          if (_roundLocked[i] == best) i,
      ];
      if (top.length == 1) roundWinner = top.first;
    }
    for (var i = 0; i < _seats; i++) {
      if (_roundLocked[i] > 0) _totalLocked[i] += _roundLocked[i];
    }
    setState(() {
      _lastRoundWinner = roundWinner;
      if (roundWinner != null) _roundWins[roundWinner]++;
      _betweenRounds = true;
    });
    if (!_practice &&
        roundWinner != null &&
        _roundWins[roundWinner] >= _roundsToWin) {
      _finish([roundWinner]);
      return;
    }
    if (_practice && _round >= _totalRounds) {
      _finish([]);
      return;
    }
    if (!_practice && _round >= _totalRounds) {
      // Nobody won two rounds (ties / all popped): highest total locked
      // sum wins; a shared best total is a shared win.
      final bestTotal = [
        for (var i = 0; i < _seats; i++) _totalLocked[i],
      ].reduce(max);
      // A 0-0 finish is a draw: nobody is crowned, no win is recorded.
      if (bestTotal == 0) {
        _finish([]);
        return;
      }
      final winners = [
        for (var i = 0; i < _seats; i++)
          if (_totalLocked[i] == bestTotal) i,
      ];
      _finish(winners);
      return;
    }
  }

  void _nextRound() {
    ArcadeJuice.tap();
    setState(() {
      _round++;
      _turn = 0;
      _roundLocked = List<int>.filled(4, -1);
      _betweenRounds = false;
      _lastRoundWinner = null;
    });
    _startTurn();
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
              ? 'من غير بوتات هتتدرب لوحدك وتشوف أعلى رقم'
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
    final label = _botSeats.contains(_turn)
        ? 'بوت ${_arNum(_turn + 1)}'
        : PlayerNames.name(_turn);
    final size = (90 + _balloon * 7).clamp(90, 260).toDouble();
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
                    width: _turn == i && !_betweenRounds ? 3 : 2,
                  ),
                ),
                child: Text(
                  '${_botSeats.contains(i) ? 'بوت ${_arNum(i + 1)}' : PlayerNames.name(i)}: ${_roundLocked[i] < 0 ? '…' : _arNum(_roundLocked[i])}  •  فوز: ${_arNum(_roundWins[i])}',
                  style: _t(14),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'الجولة ${_arNum(_round)} من ${_arNum(_totalRounds)}',
          style: _t(20),
        ),
        const SizedBox(height: 4),
        if (_betweenRounds)
          Text(
            _lastRoundWinner == null
                ? 'محدش كسب الجولة دي!'
                : 'كسب الجولة: ${_botSeats.contains(_lastRoundWinner!) ? 'بوت ${_arNum(_lastRoundWinner! + 1)}' : PlayerNames.name(_lastRoundWinner!)}',
            style: _t(18),
            textAlign: TextAlign.center,
          )
        else
          Text(
            _practice
                ? 'البالونة بتكبر.. أقفِل قبل ما تفرقع!'
                : 'دور $label — أقفِل قبل ما البالونة تفرقع!',
            style: _t(16),
            textAlign: TextAlign.center,
          ),
        Expanded(
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: _balloonColor,
                shape: BoxShape.circle,
                border: Border.all(color: FlatColors.ink, width: 3),
              ),
              child: Center(
                child: Text(
                  _arNum(_balloon),
                  style: flatCairo(
                    fontSize: 44,
                    fontWeight: FontWeight.w900,
                    color: FlatDecor.textOn(_balloonColor),
                  ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
                ),
              ),
            ),
          ),
        ),
        if (_betweenRounds)
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _nextRound,
              child: Text(
                'الجولة اللي بعدها 🎈',
                style: _t(20, color: Colors.white),
              ),
            ),
          )
        else
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _isBotTurn ? null : _lock,
              child: Text(
                _isBotTurn ? 'البوت بيفكّر…' : 'أقفِل! ✋',
                style: _t(22, color: Colors.white),
              ),
            ),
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
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_practice) ...[
              Text('خلصت الجولات!', style: _t(26)),
              const SizedBox(height: 8),
              Text('أعلى رقم قفلت عليه: ${_arNum(_bestLock)}', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              // 0-0 draw: nobody won, no win recorded.
              Text('تعادل! محدش كسب 🤝', style: _t(26)),
              const SizedBox(height: 8),
              Text('محدش قفل على رقم', style: _t(18)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'لا تفجّر البالون',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'لا تفجّر البالون',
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
        title: 'لا تفجّر البالون',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'لا تفجّر البالون',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'بالونة واحدة بتكبر وبتكبر.. وكل لاعب في دوره يقدر يدوس «أقفِل» ويثبّت الرقم اللي وصلت له! بس لو البالونة فرقعت قبل ما تقفّل تاخد صفر. أعلى رقم مثبّت يكسب الجولة، والماتش من ٣ جولات: أول واحد يكسب جولتين ياخد الماتش، ولو محدش كسب جولتين أعلى مجموع أرقام مثبّتة يكسب!',
          icon: '🎈',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'لا تفجّر البالون',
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
