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

/// تصويب السلة (Swish Shot): turn-based hoop shooting, clearly different
/// from BallShoot's tap-to-pop balloons. Players take turns swiping the
/// ball upward in an arc toward the fixed hoop at the top. Most baskets
/// before the 60-second timer ends wins.
class SwishShotGame extends StatefulWidget {
  const SwishShotGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<SwishShotGame> createState() => _SwishShotGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _SwishShotGameState extends State<SwishShotGame> {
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
  static const double _matchSeconds = 60;
  static const double _gravity = 2.0;
  static const double _hoopY = 0.14;
  static const double _hoopHalfWidth = 0.11;
  static const double _rimOuter = 0.16;
  static const Offset _ballRest = Offset(0.5, 0.82);
  static const double _maxFlight = 2.5;
  static const double _swipeScale = 3.0;
  static const double _maxSpeed = 2.6;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  int _turnSeat = 0;
  List<int> _baskets = [0, 0, 0, 0];
  bool _flying = false;
  Offset _ball = _ballRest;
  Offset _vel = Offset.zero;
  double _prevY = _ballRest.dy;
  double _flightTime = 0;
  Offset? _dragStart;
  Offset? _dragCurrent;
  double _elapsed = 0;
  bool _timeUp = false;
  String _message = 'اسحب الكورة لفوق ناحية السلة!';
  List<int> _winners = [];
  String _roundId = '';
  Size _arenaSize = Size.zero;
  Timer? _tickTimer;
  Timer? _botTimer;

  String _name(int seat) => _botSeats.contains(seat)
      ? 'بوت ${_arNum(seat + 1)}'
      : PlayerNames.name(seat);

  int get _secondsLeft =>
      (_matchSeconds - _elapsed).ceil().clamp(0, _matchSeconds.toInt());

  bool get _isBotTurn => _botSeats.contains(_turnSeat);

  void _cancelTimers() {
    _tickTimer?.cancel();
    _tickTimer = null;
    _botTimer?.cancel();
    _botTimer = null;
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
      _turnSeat = 0;
      _baskets = [0, 0, 0, 0];
      _flying = false;
      _ball = _ballRest;
      _vel = Offset.zero;
      _flightTime = 0;
      _dragStart = null;
      _dragCurrent = null;
      _elapsed = 0;
      _timeUp = false;
      _message = 'اسحب الكورة لفوق ناحية السلة!';
      _winners = [];
      _phase = _Phase.playing;
      _maybeBotTurn();
    });
    _tickTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _phase != _Phase.playing) return;
      setState(() => _step(0.05));
      _checkEnd();
    });
  }

  void _maybeBotTurn() {
    _botTimer?.cancel();
    if (_practice || !_isBotTurn || _phase != _Phase.playing) return;
    _botTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted || _phase != _Phase.playing || _flying) return;
      _botShoot();
    });
  }

  /// Bot aim: solve the arc for a 0.9s flight to the hoop, then add noise
  /// so bots make roughly half their shots.
  void _botShoot() {
    const flight = 0.9;
    final vx = (_random.nextDouble() - 0.5) * 0.5;
    final vy =
        (_hoopY - _ballRest.dy - 0.5 * _gravity * flight * flight) / flight +
        (_random.nextDouble() - 0.5) * 0.3;
    _launch(Offset(vx, vy));
  }

  void _launch(Offset velocity) {
    final len = velocity.distance;
    final v = len > _maxSpeed ? velocity / len * _maxSpeed : velocity;
    _vel = v;
    _flying = true;
    _flightTime = 0;
    _prevY = _ball.dy;
    _dragStart = null;
    _dragCurrent = null;
    ArcadeJuice.tap();
  }

  void _step(double dt) {
    _elapsed += dt;
    if (_elapsed >= _matchSeconds) _timeUp = true;
    if (!_flying) return;
    _flightTime += dt;
    _prevY = _ball.dy;
    var next = _ball + _vel * dt;
    var vx = _vel.dx;
    var vy = _vel.dy + _gravity * dt;
    // Side walls: soft bounce.
    if (next.dx < 0.04) {
      next = Offset(0.04, next.dy);
      vx = vx.abs() * 0.6;
    } else if (next.dx > 0.96) {
      next = Offset(0.96, next.dy);
      vx = -vx.abs() * 0.6;
    }
    _ball = next;
    _vel = Offset(vx, vy);
    // Basket: the ball falls through the hoop plane inside the rim.
    if (vy > 0 && _prevY < _hoopY && _ball.dy >= _hoopY) {
      final dx = (_ball.dx - 0.5).abs();
      if (dx < _hoopHalfWidth) {
        _scoreBasket();
        return;
      }
      // Clanked the rim: bounce off with a little sideways kick.
      if (dx < _rimOuter) {
        _vel = Offset(vx + (_ball.dx - 0.5) * 2.0, -vy.abs() * 0.45);
        ArcadeJuice.tick();
      }
    }
    // Miss: ball hit the floor or the flight ran too long.
    if (_ball.dy >= 0.94 || _flightTime >= _maxFlight) {
      _resolveShot(scored: false);
    }
  }

  void _scoreBasket() {
    _baskets[_turnSeat]++;
    ArcadeJuice.score();
    _message = '${_name(_turnSeat)} جاب سلة! 🏀 ${_arNum(_baskets[_turnSeat])}';
    _resolveShot(scored: true);
  }

  void _resolveShot({required bool scored}) {
    _flying = false;
    if (!scored) {
      ArcadeJuice.fail();
      _message = '${_name(_turnSeat)} ضيّعها! 🏀';
    }
    if (_timeUp) {
      _finishLeaders();
      return;
    }
    _ball = _ballRest;
    _vel = Offset.zero;
    if (_practice) {
      _maybeBotTurn();
      return;
    }
    _turnSeat = (_turnSeat + 1) % _seats;
    _maybeBotTurn();
  }

  void _checkEnd() {
    if (_phase != _Phase.playing) return;
    if (_timeUp && !_flying) _finishLeaders();
  }

  void _finishLeaders() {
    final best = [for (var i = 0; i < _seats; i++) _baskets[i]].reduce(max);
    if (best == 0) {
      _finish([]);
      return;
    }
    final tied = [
      for (var i = 0; i < _seats; i++)
        if (_baskets[i] == best) i,
    ];
    // A mixed human+bot tie crowns the humans only.
    final humans = tied.where((t) => !_botSeats.contains(t)).toList();
    _finish(humans.isNotEmpty ? humans : tied);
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
    } else if (winners.isEmpty) {
      ArcadeJuice.lose();
    } else if (winners.any((w) => !_botSeats.contains(w))) {
      ArcadeJuice.win();
    } else {
      ArcadeJuice.lose();
    }
  }

  /// Dotted arc preview while the current player drags the ball.
  List<Offset> _previewArc() {
    if (_dragStart == null || _dragCurrent == null) return [];
    final drag = _dragCurrent! - _dragStart!;
    var v = drag * _swipeScale;
    final len = v.distance;
    if (len > _maxSpeed) v = v / len * _maxSpeed;
    var p = _ballRest;
    final points = <Offset>[];
    for (var i = 0; i < 14; i++) {
      p += v * 0.05;
      v = Offset(v.dx, v.dy + _gravity * 0.05);
      points.add(p);
      if (p.dy > 0.95) break;
    }
    return points;
  }

  void _onPanStart(DragStartDetails details) {
    if (_phase != _Phase.playing || _flying || _isBotTurn || _timeUp) return;
    if (_arenaSize.width <= 0) return;
    _dragStart = Offset(
      details.localPosition.dx / _arenaSize.width,
      details.localPosition.dy / _arenaSize.height,
    );
    _dragCurrent = _dragStart;
    setState(() {});
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_dragStart == null || _flying) return;
    if (_arenaSize.width <= 0) return;
    setState(() {
      _dragCurrent = Offset(
        details.localPosition.dx / _arenaSize.width,
        details.localPosition.dy / _arenaSize.height,
      );
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (_dragStart == null || _dragCurrent == null || _flying) {
      setState(() {
        _dragStart = null;
        _dragCurrent = null;
      });
      return;
    }
    final drag = _dragCurrent! - _dragStart!;
    setState(() {
      _dragStart = null;
      _dragCurrent = null;
    });
    // Only an upward flick toward the hoop launches the ball.
    if (drag.dy < -0.05 && drag.distance > 0.08) {
      _launch(drag * _swipeScale);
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
              ? 'من غير بوتات هتتدرب لوحدك على التصويب'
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
    return Column(
      children: [
        Text(
          _practice
              ? 'صوّب على السلة — باقي ${_arNum(_secondsLeft)} ثانية!'
              : 'دور ${_name(_turnSeat)} — باقي ${_arNum(_secondsLeft)} ثانية!',
          style: _t(16),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          _message,
          style: _t(14, w: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < _seats; i++)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _playerColors[i].withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _playerColors[i], width: 1.5),
                ),
                child: Text(
                  '${_name(i)}: ${_arNum(_baskets[i])} 🏀',
                  style: _t(13),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(constraints.maxWidth, constraints.maxHeight);
              _arenaSize = size;
              final preview = _previewArc();
              return GestureDetector(
                onPanStart: _onPanStart,
                onPanUpdate: _onPanUpdate,
                onPanEnd: _onPanEnd,
                child: Container(
                  decoration: FlatDecor.card(radius: 24),
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      // Hoop: backboard, rim and net.
                      Positioned(
                        left: size.width * 0.5 - 52,
                        top: size.height * _hoopY - 34,
                        child: Container(
                          width: 104,
                          height: 62,
                          decoration: BoxDecoration(
                            color: FlatColors.tileWhite,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: FlatColors.ink, width: 2),
                          ),
                        ),
                      ),
                      Positioned(
                        left: size.width * 0.5 - 40,
                        top: size.height * _hoopY - 4,
                        child: Container(
                          width: 80,
                          height: 8,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF6B35),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: FlatColors.ink,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: size.width * 0.5 - 34,
                        top: size.height * _hoopY + 4,
                        child: Container(
                          width: 68,
                          height: 24,
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(
                                color: FlatColors.ink.withValues(alpha: 0.45),
                                width: 1.5,
                              ),
                              right: BorderSide(
                                color: FlatColors.ink.withValues(alpha: 0.45),
                                width: 1.5,
                              ),
                              bottom: BorderSide(
                                color: FlatColors.ink.withValues(alpha: 0.45),
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Trajectory preview dots.
                      for (final p in preview)
                        Positioned(
                          left: p.dx * size.width - 3,
                          top: p.dy * size.height - 3,
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: _playerColors[_turnSeat].withValues(
                                alpha: 0.7,
                              ),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      // The ball, ringed in the current player's color.
                      Positioned(
                        left: _ball.dx * size.width - 19,
                        top: _ball.dy * size.height - 19,
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF8A3D),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _playerColors[_turnSeat],
                              width: 3,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '🏀',
                              style: TextStyle(fontSize: 22).copyWith(
                                fontFamilyFallback: const ['Noto Color Emoji'],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (!_flying && !_isBotTurn && !_timeUp)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 10,
                          child: Text(
                            'اسحب الكورة لفوق وسيبها! 👆',
                            textAlign: TextAlign.center,
                            style: _t(14, w: FontWeight.w700),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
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
              Text('جبت ${_arNum(_baskets[0])} سلة 🏀', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! 🤝', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'تصويب السلة',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'تصويب السلة',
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
        title: 'تصويب السلة',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'تصويب السلة',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'كل لاعب ليه دور: اسحب الكورة لفوق ناحية السلة وسيبها تطير بقوس! اللي يجيب أكتر سلّات قبل ما الـ٦٠ ثانية يخلصوا يكسب. دي لعبة تصويب بقوس ثابت للسلة، مش ضرب بالونات!',
          icon: '🏀',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'تصويب السلة',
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
