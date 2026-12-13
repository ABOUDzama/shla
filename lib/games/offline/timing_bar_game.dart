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

class TimingBarGame extends StatefulWidget {
  const TimingBarGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<TimingBarGame> createState() => _TimingBarGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _TimingBarGameState extends State<TimingBarGame> {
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
  static const int _attemptsPerPlayer = 5;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<int> _scores = [0, 0, 0, 0];
  int _attemptIndex = 0;
  double _pos = 0;
  int _dir = 1;
  double _zoneCenter = 0.5;
  double _zoneHalf = 0.15;
  bool _sweeping = false;
  int? _lastPoints;
  String _lastResult = '';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _sweepTimer;

  int get _totalAttempts => _attemptsPerPlayer * _seats;
  int get _current => _attemptIndex % _seats;
  int get _round => _attemptIndex ~/ _seats;

  void _addTimer(Timer t) => _timers.add(t);

  void _cancelTimers() {
    _sweepTimer?.cancel();
    _sweepTimer = null;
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
      _attemptIndex = 0;
      _lastPoints = null;
      _lastResult = '';
      _winners = [];
      _phase = _Phase.playing;
    });
    _setupAttempt();
  }

  void _setupAttempt() {
    setState(() {
      _zoneCenter = 0.2 + _random.nextDouble() * 0.6;
      _zoneHalf = max(0.05, 0.15 - _round * 0.02);
      _pos = 0;
      _dir = 1;
      _sweeping = true;
    });
    final step = 0.008 + _round * 0.002;
    _sweepTimer?.cancel();
    _sweepTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!mounted || _phase != _Phase.playing || !_sweeping) return;
      setState(() {
        _pos += _dir * step;
        if (_pos >= 1) {
          _pos = 1;
          _dir = -1;
        } else if (_pos <= 0) {
          _pos = 0;
          _dir = 1;
        }
      });
    });
    _maybeBotTurn();
  }

  void _maybeBotTurn() {
    if (!_isBotTurn || _phase != _Phase.playing) return;
    _addTimer(
      Timer(Duration(milliseconds: 800 + _random.nextInt(1500)), () {
        if (mounted && _phase == _Phase.playing && _sweeping && _isBotTurn) {
          _stop();
        }
      }),
    );
  }

  void _stop() {
    if (_phase != _Phase.playing || !_sweeping) return;
    _sweeping = false;
    _sweepTimer?.cancel();
    _sweepTimer = null;
    final dist = (_pos - _zoneCenter).abs();
    int points;
    String result;
    if (dist <= _zoneHalf) {
      points = (100 - (dist / _zoneHalf * 50)).round();
      ArcadeJuice.score();
      result = 'في الذهبي! +${_arNum(points)}';
    } else {
      points = 0;
      ArcadeJuice.fail();
      result = 'برّه المنطقة.. صفر';
    }
    setState(() {
      _scores[_current] += points;
      _lastPoints = points;
      _lastResult = result;
    });
    if (_attemptIndex + 1 >= _totalAttempts) {
      _finish();
      return;
    }
    // Advance to the next attempt only when it actually starts: incrementing
    // here would make the "دور …" label and score chips show the NEXT
    // player during the 1100ms gap.
    _addTimer(
      Timer(const Duration(milliseconds: 1100), () {
        if (mounted && _phase == _Phase.playing) {
          _attemptIndex++;
          _setupAttempt();
        }
      }),
    );
  }

  void _finish() {
    if (_phase == _Phase.over) return;
    _cancelTimers();
    final best = [for (var i = 0; i < _seats; i++) _scores[i]].reduce(max);
    // A 0-0 finish is a draw: nobody is crowned, no win is recorded.
    final winners = best == 0
        ? <int>[]
        : [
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
              ? 'من غير بوتات هتتدرب لوحدك على توقيتك'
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
    final attemptNo = _round + 1;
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
                  '${_botSeats.contains(i) ? 'بوت ${_arNum(i + 1)}' : PlayerNames.name(i)}: ${_arNum(_scores[i])}',
                  style: _t(14),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'المحاولة ${_arNum(attemptNo)} من ${_arNum(_attemptsPerPlayer)}',
          style: _t(20),
        ),
        const SizedBox(height: 6),
        Text(
          _practice
              ? 'أوقف الإبرة في المنطقة الذهبية!'
              : 'دور $label — أوقف الإبرة في المنطقة الذهبية!',
          style: _t(16),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final zoneLeft = (_zoneCenter - _zoneHalf) * w;
            final zoneWidth = _zoneHalf * 2 * w;
            return Container(
              height: 56,
              decoration: BoxDecoration(
                color: FlatColors.tileWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: FlatColors.ink, width: 2),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: zoneLeft,
                    width: zoneWidth,
                    top: 0,
                    bottom: 0,
                    child: Container(
                      decoration: BoxDecoration(
                        color: _gold,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: FlatColors.ink, width: 2),
                      ),
                    ),
                  ),
                  Positioned(
                    left: _pos * w - 3,
                    top: -6,
                    bottom: -6,
                    width: 6,
                    child: Container(
                      decoration: BoxDecoration(
                        color: FlatColors.ink,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 64,
          child: Center(
            child: Text(
              _lastResult,
              style: _t(
                22,
                color: (_lastPoints ?? 0) > 0
                    ? const Color(0xFF17795A)
                    : const Color(0xFFC63730),
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: (!_sweeping || _isBotTurn) ? null : _stop,
            child: Text('أوقف! ⏱️', style: _t(22, color: Colors.white)),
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
    final best = _scores.reduce(max);
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_practice) ...[
              Text('خلصت المحاولات!', style: _t(26)),
              const SizedBox(height: 8),
              Text('مجموع نقاطك: ${_arNum(_scores[0])}', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              // 0-0 draw: nobody won, no win recorded.
              Text('تعادل! محدش كسب 🤝', style: _t(26)),
              const SizedBox(height: 8),
              Text('محدش جاب ولا نقطة', style: _t(18)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'شريط التوقيت',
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
                gameTitle: 'شريط التوقيت',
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
        title: 'شريط التوقيت',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'شريط التوقيت',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'إبرة بتجري على الشريط رايح جاي.. دوس «أوقف» وهي جوّه المنطقة الذهبية! كل ما تقرّب من نص المنطقة الذهبية تاخد نقط أكتر، لحد ١٠٠ نقطة في المحاولة. المنطقة بتصغّر والسرعة بتزيد كل جولة، وكل لاعب معاه ٥ محاولات.. أعلى مجموع يكسب!',
          icon: '🎯',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'شريط التوقيت',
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
