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

class _SnapTarget {
  int owner; // 0..3 player colour, -1 bomb
  double x; // 0..1 across the centre
  double y; // 0..1 down the centre
  double speed;
  int dir; // 1 left->right, -1 right->left
  _SnapTarget(this.owner, this.x, this.y, this.speed, this.dir);
}

class CrabSnapGame extends StatefulWidget {
  const CrabSnapGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<CrabSnapGame> createState() => _CrabSnapGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _CrabSnapGameState extends State<CrabSnapGame> {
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
  static const int _toWin = 30;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<int> _scores = [0, 0, 0, 0];
  int _bestScore = 0;
  int _secondsLeft = _matchSeconds;
  bool _running = false;
  List<_SnapTarget> _targets = [];
  Size _centreSize = Size.zero;
  String _message = 'دوس على دواير لونك بس!';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _clockTimer;
  Timer? _moveTimer;
  Timer? _spawnTimer;
  Timer? _botTimer;

  void _cancelTimers() {
    _clockTimer?.cancel();
    _clockTimer = null;
    _moveTimer?.cancel();
    _moveTimer = null;
    _spawnTimer?.cancel();
    _spawnTimer = null;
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
      _targets = [];
      _message = 'دوس على دواير لونك بس!';
      _winners = [];
      _phase = _Phase.playing;
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 5 && _secondsLeft > 0) ArcadeJuice.tick();
      if (_secondsLeft <= 0) _endByTime();
    });
    _moveTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() {
        for (final t in _targets) {
          t.x += t.dir * t.speed;
        }
        _targets.removeWhere((t) => t.x < -0.12 || t.x > 1.12);
      });
    });
    _spawnTimer = Timer.periodic(const Duration(milliseconds: 650), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      if (_targets.length >= 6) return;
      _spawnTarget();
    });
    if (_botSeats.isNotEmpty) {
      _botTimer = Timer.periodic(const Duration(milliseconds: 450), (_) {
        if (!mounted || _phase != _Phase.playing || !_running) return;
        for (final b in _botSeats) {
          final roll = _random.nextDouble();
          final mine = _targets.where((t) => t.owner == b).toList();
          if (mine.isNotEmpty && roll < 0.55) {
            _resolveTap(b, mine.first);
          } else if (roll < 0.60) {
            final bombs = _targets.where((t) => t.owner == -1).toList();
            if (bombs.isNotEmpty) _resolveTap(b, bombs.first);
          } else if (roll < 0.64) {
            final others = _targets
                .where((t) => t.owner >= 0 && t.owner != b)
                .toList();
            if (others.isNotEmpty) _resolveTap(b, others.first);
          }
        }
      });
    }
  }

  void _spawnTarget() {
    final bomb = _random.nextDouble() < 0.15;
    final owner = bomb ? -1 : _random.nextInt(_seats);
    final dir = _random.nextBool() ? 1 : -1;
    setState(() {
      _targets.add(
        _SnapTarget(
          owner,
          dir == 1 ? -0.08 : 1.08,
          0.15 + _random.nextDouble() * 0.7,
          0.008 + _random.nextDouble() * 0.010,
          dir,
        ),
      );
    });
  }

  int _tapperFor(Offset p) {
    if (_seats == 1) return 0;
    final left = p.dx < _centreSize.width / 2;
    final top = p.dy < _centreSize.height / 2;
    if (_seats == 2) return top ? 1 : 0;
    if (top) return left ? 1 : 0;
    return _seats == 4 ? (left ? 3 : 2) : 2;
  }

  void _onCentreTapDown(TapDownDetails d) {
    if (_phase != _Phase.playing || !_running) return;
    if (_centreSize == Size.zero) return;
    _SnapTarget? hit;
    var bestDist = 40.0;
    for (final t in _targets) {
      final cx = t.x * _centreSize.width;
      final cy = t.y * _centreSize.height;
      final dist = (Offset(cx, cy) - d.localPosition).distance;
      if (dist < bestDist) {
        bestDist = dist;
        hit = t;
      }
    }
    if (hit == null) return;
    _resolveTap(_tapperFor(d.localPosition), hit);
  }

  void _resolveTap(int tapper, _SnapTarget target) {
    if (_phase != _Phase.playing || !_running) return;
    if (!_targets.contains(target)) return;
    setState(() => _targets.remove(target));
    if (target.owner == -1) {
      ArcadeJuice.hit();
      _applyScore(tapper, -1);
      setState(
        () => _message =
            '${_botSeats.contains(tapper) ? 'بوت ${_arNum(tapper + 1)}' : PlayerNames.name(tapper)} فجّر قنبلة! 💣 −١',
      );
      return;
    }
    if (target.owner == tapper) {
      ArcadeJuice.score();
      _applyScore(tapper, 1);
      if (!_practice && _scores[tapper] >= _toWin) {
        _finish([tapper]);
        return;
      }
    } else {
      ArcadeJuice.score();
      _applyScore(target.owner, 1);
      setState(
        () => _message =
            'غلطة! النقطة راحت لـ${_botSeats.contains(target.owner) ? 'بوت ${_arNum(target.owner + 1)}' : PlayerNames.name(target.owner)}',
      );
      if (!_practice && _scores[target.owner] >= _toWin) {
        _finish([target.owner]);
        return;
      }
    }
  }

  void _applyScore(int player, int delta) {
    setState(() {
      _scores[player] = max(0, _scores[player] + delta);
      _bestScore = max(_bestScore, _scores[player]);
    });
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
              ? 'من غير بوتات هتتدرب لوحدك وتشوف أعلى عدد'
              : 'البوتات بتكمّل لحد ٤ لاعبين',
          style: _t(14, w: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
        _bigChoice('لا', () => _startMatch(_humans, false)),
      ],
    ),
  );

  /// Corner of the play area this seat taps from: mirrors the
  /// _tapperFor/_playerForPosition quadrant mapping, so the chip shows
  /// whose corner it is (name + colour, like Tap Race's zones).
  Alignment _cornerAlignment(int player) {
    if (_seats == 1) return Alignment.topRight;
    if (_seats == 2) {
      return player == 1 ? Alignment.topLeft : Alignment.bottomRight;
    }
    if (player == 0) return Alignment.topRight;
    if (player == 1) return Alignment.topLeft;
    return player == 2 ? Alignment.bottomRight : Alignment.bottomLeft;
  }

  Widget _cornerChip(int player) {
    final label = _botSeats.contains(player)
        ? 'بوت ${_arNum(player + 1)}'
        : PlayerNames.name(player);
    final color = _playerColors[player];
    return Align(
      alignment: _cornerAlignment(player),
      child: IgnorePointer(
        child: Container(
          margin: const EdgeInsets.all(8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: FlatColors.ink, width: 1.5),
          ),
          child: Text(label, style: _t(12, color: FlatDecor.textOn(color))),
        ),
      ),
    );
  }

  Widget _buildScoreChip(int player) {
    final label = _botSeats.contains(player)
        ? 'بوت ${_arNum(player + 1)}'
        : PlayerNames.name(player);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _playerColors[player], width: 2),
      ),
      child: Text('$label: ${_arNum(_scores[player])}', style: _t(14)),
    );
  }

  Widget _buildCentre() {
    return LayoutBuilder(
      builder: (context, constraints) {
        _centreSize = Size(constraints.maxWidth, constraints.maxHeight);
        return GestureDetector(
          onTapDown: _onCentreTapDown,
          behavior: HitTestBehavior.opaque,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            decoration: FlatDecor.card(radius: 24),
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (final t in _targets)
                  Positioned(
                    left: t.x * _centreSize.width - 26,
                    top: t.y * _centreSize.height - 26,
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: t.owner == -1
                            ? Colors.black87
                            : _playerColors[t.owner],
                        shape: BoxShape.circle,
                        border: Border.all(color: FlatColors.ink, width: 2),
                      ),
                      child: Center(
                        child: Text(
                          t.owner == -1 ? '💣' : '🦀',
                          style: const TextStyle(fontSize: 24).copyWith(
                            fontFamilyFallback: const ['Noto Color Emoji'],
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8,
                  child: Center(
                    child: Text(
                      _message,
                      style: _t(14, w: FontWeight.w700),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildArena() {
    return Column(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [for (var i = 0; i < _seats; i++) _buildScoreChip(i)],
        ),
        const SizedBox(height: 6),
        Text(
          _practice
              ? 'دوس على دواير لونك بس — أول واحد يوصل ${_arNum(_toWin)}'
              : 'أول واحد يوصل ${_arNum(_toWin)} نقطة يكسب',
          style: _t(18),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          'باقي ${_arNum(_secondsLeft)} ثانية — دوس من ركنك!',
          style: _t(14, w: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Stack(
            children: [
              _buildCentre(),
              for (var i = 0; i < _seats; i++) _cornerChip(i),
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
              Text('جبت ${_arNum(_bestScore)} نقطة 🦀', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! محدش جاب نقاط', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'اقبض على لونك',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'اقبض على لونك',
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
        title: 'اقبض على لونك',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'اقبض على لونك',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'دواير ملونة بتعدّي في النص.. دوس على الدايرة اللي بلونك انت بس تاخد نقطة! لو دوست على دايرة بلون لاعب تاني النقطة بتروح له هو، ولو دوست على القنبلة السودا بتخسر نقطة. أول واحد يوصل ٣٠ نقطة يكسب، ولو خلصت الـ٤٥ ثانية الأعلى نقاط يكسب!',
          icon: '🦀',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'اقبض على لونك',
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
