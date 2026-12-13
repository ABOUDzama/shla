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

double _angDiff(double a, double b) {
  var d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

/// مرّر القنبلة: inspired by the verified 1234playergames.com description —
/// the bomb spins in the centre; tap when it faces the next player to pass
/// it. A mistimed tap (or a burnt fuse) drops it and everyone else scores.
/// First to 3 wins.
class FusePassGame extends StatefulWidget {
  const FusePassGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<FusePassGame> createState() => _FusePassGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _FusePassGameState extends State<FusePassGame> {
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
  static const int _toWin = 3;
  static const double _passWindow = 30;
  static const int _fuseMs = 5000;
  static const int _practiceSeconds = 45;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<int> _scores = [0, 0, 0, 0];
  int _bestScore = 0;
  int _passes = 0;
  double _angle = 0;
  double _speed = 120;
  int _holder = 0;
  int _fuseLeftMs = _fuseMs;
  int _secondsLeft = _practiceSeconds;
  bool _running = false;
  String _message = 'استنّوا القنبلة تلف..';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _tickTimer;
  Timer? _clockTimer;

  /// Screen angle (0° = east, clockwise) of each seat's corner.
  double _cornerAngle(int seat) {
    if (_seats == 2) return seat == 0 ? 90 : 270;
    const angles = [45.0, 315.0, 135.0, 225.0];
    return angles[seat];
  }

  Alignment _cornerAlignment(int seat) {
    if (_seats == 2) {
      return seat == 0 ? Alignment.bottomCenter : Alignment.topCenter;
    }
    const aligns = [
      Alignment.bottomRight,
      Alignment.topRight,
      Alignment.bottomLeft,
      Alignment.topLeft,
    ];
    return aligns[seat];
  }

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
      _scores = List<int>.filled(4, 0);
      _bestScore = 0;
      _passes = 0;
      _angle = _random.nextDouble() * 360;
      _speed = 120;
      _holder = 0;
      _fuseLeftMs = _fuseMs;
      _secondsLeft = _practiceSeconds;
      _running = true;
      _message = _practice
          ? 'دوس على زرّك لما القنبلة تواجه السهم!'
          : 'القنبلة مع ${_name(0)} — مرّرها لما تواجه اللي بعدك!';
      _winners = [];
      _phase = _Phase.playing;
    });
    _tickTimer = Timer.periodic(const Duration(milliseconds: 40), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() {
        _angle = (_angle + _speed * 0.04) % 360;
        _fuseLeftMs -= 40;
      });
      if (_fuseLeftMs <= 1000 && _fuseLeftMs > 0) ArcadeJuice.tick();
      if (_fuseLeftMs <= 0) {
        _drop(_holder, burnt: true);
        return;
      }
      // Bots holding the bomb pass when it lines up, and sometimes fumble.
      if (_botSeats.contains(_holder)) {
        final inWindow = _practice
            ? false
            : _angDiff(_angle, _cornerAngle((_holder + 1) % _seats)) <=
                  _passWindow;
        if (inWindow && _random.nextDouble() < 0.45) {
          _tap(_holder);
        } else if (!inWindow && _random.nextDouble() < 0.012) {
          _tap(_holder);
        }
      }
    });
    if (_practice) {
      _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _phase != _Phase.playing || !_running) return;
        setState(() => _secondsLeft--);
        if (_secondsLeft <= 0) _finish([]);
      });
    }
  }

  double _targetAngle() {
    if (_practice) return _cornerAngle(0);
    return _cornerAngle((_holder + 1) % _seats);
  }

  void _tap(int seat) {
    if (_phase != _Phase.playing || !_running) return;
    if (_botSeats.contains(seat)) {
      // Bots only act through the tick timer; ignore stray taps.
      if (seat != _holder) return;
    } else if (seat != _holder) {
      // Only the holder can pass. A silent ignore felt like a dead tap,
      // so buzz + say whose turn it is.
      ArcadeJuice.fail();
      setState(() => _message = 'القنبلة مع ${_name(_holder)} — استنى دورك!');
      return;
    }
    final inWindow = _angDiff(_angle, _targetAngle()) <= _passWindow;
    if (!inWindow) {
      _drop(_holder, burnt: false);
      return;
    }
    ArcadeJuice.score();
    setState(() {
      _passes++;
      _speed = min(300, _speed + 15);
      _fuseLeftMs = _fuseMs;
      if (_practice) {
        _message = 'تمريرة صح! 👏 عدد التمريرات: ${_arNum(_passes)}';
      } else {
        _holder = (_holder + 1) % _seats;
        _message =
            'اتمرّرت! القنبلة دلوقتي مع ${_name(_holder)} — مرّرها للي بعدك!';
      }
    });
  }

  void _drop(int holder, {required bool burnt}) {
    ArcadeJuice.hit();
    setState(() {
      if (!_practice) {
        for (var i = 0; i < _seats; i++) {
          if (i != holder) {
            _scores[i]++;
            _bestScore = max(_bestScore, _scores[i]);
          }
        }
      }
      _message = burnt
          ? 'الفتيل خلص والقنبلة وقعت من ${_name(holder)}! 💥'
          : '${_name(holder)} مرّرها غلط والقنبلة وقعت! 💥';
      _angle = _random.nextDouble() * 360;
      _speed = 120;
      _fuseLeftMs = _fuseMs;
      _holder = _random.nextInt(_seats);
    });
    if (!_practice) {
      final best = [for (var i = 0; i < _seats; i++) _scores[i]].reduce(max);
      if (best >= _toWin) {
        _finish([
          for (var i = 0; i < _seats; i++)
            if (_scores[i] == best) i,
        ]);
      }
    }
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
              ? 'من غير بوتات هتتدرب لوحدك وتعدّ تمريراتك الصح'
              : 'البوتات بتكمّل لحد ٤ لاعبين',
          style: _t(14, w: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
        _bigChoice('لا', () => _startMatch(_humans, false)),
      ],
    ),
  );

  Widget _scoreChip(int i) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: FlatColors.tileWhite,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: _playerColors[i], width: 2),
    ),
    child: Text('${_name(i)}: ${_arNum(_scores[i])}', style: _t(14)),
  );

  Widget _passButton(int seat) {
    final isHolder = seat == _holder;
    final color = _playerColors[seat];
    final onColor = FlatDecor.textOn(color);
    final button = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isHolder ? 1 : 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: FlatColors.ink, width: isHolder ? 3 : 1.5),
        // Glow on the holder's button so it can't be missed.
        boxShadow: isHolder
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.55),
                  blurRadius: 18,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _name(seat),
            style: flatCairo(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: onColor,
            ),
          ),
          Text(
            isHolder ? 'مرّر! 💣' : 'استنّى..',
            style: flatCairo(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: onColor,
            ),
          ),
        ],
      ),
    );
    return Align(
      alignment: _cornerAlignment(seat),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: GestureDetector(
          key: ValueKey('pass_$seat'),
          onTap: _botSeats.contains(seat) ? null : () => _tap(seat),
          // Continuous pulse on the holder's button (scale loop).
          child: isHolder
              ? button
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .scale(
                      begin: const Offset(1, 1),
                      end: const Offset(1.08, 1.08),
                      duration: 600.ms,
                    )
              : button,
        ),
      ),
    );
  }

  Widget _buildArena() {
    final target = _targetAngle();
    final inWindow = _angDiff(_angle, target) <= _passWindow;
    return Column(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [for (var i = 0; i < _seats; i++) _scoreChip(i)],
        ),
        const SizedBox(height: 6),
        Text(
          _practice
              ? 'مرّر صح أكتر عدد في ${_arNum(_practiceSeconds)} ثانية!'
              : 'أول واحد يوصل ${_arNum(_toWin)} نقط يكسب — النقطة بتيجي لما القنبلة تقع من غيرك',
          style: _t(16),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          _practice
              ? 'باقي ${_arNum(_secondsLeft)} ثانية — تمريرات صح: ${_arNum(_passes)}'
              : 'الفتيل: ${_arNum((_fuseLeftMs / 1000).ceil())} ثواني',
          style: _t(16, w: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          _message,
          style: _t(14, w: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Stack(
            children: [
              Container(
                decoration: FlatDecor.card(radius: 24),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 170,
                        height: 170,
                        child: CustomPaint(
                          painter: _BombPainter(
                            angle: _angle,
                            targetAngle: target,
                            inWindow: inWindow,
                            holderColor: _playerColors[_holder],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _practice
                            ? 'السهم الأخضر هو اتجاه التمريرة الصح'
                            : 'القنبلة مع ${_name(_holder)}',
                        style: _t(15, w: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
              for (var i = 0; i < _seats; i++) _passButton(i),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'دوس على زرّك بس لما القنبلة تكون معاك',
          style: _t(13, w: FontWeight.w700),
          textAlign: TextAlign.center,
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
              Text('مرّرت ${_arNum(_passes)} تمريرة صح 💣', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! محدش جاب نقط 🤝', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'مرّر القنبلة',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'مرّر القنبلة',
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
        title: 'مرّر القنبلة',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'مرّر القنبلة',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'القنبلة بتلف في النص وفتيلها بيخلص! اللي معاه القنبلة يدوس على زرّه في اللحظة اللي القنبلة تواجه فيها اللي بعدك عشان يمرّرها له. لو مرّرتها غلط أو الفتيل خلص، القنبلة بتقع وكل اللي غيرك بياخد نقطة! أول واحد يوصل ٣ نقط يكسب.',
          icon: '💣',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'مرّر القنبلة',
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

class _BombPainter extends CustomPainter {
  final double angle;
  final double targetAngle;
  final bool inWindow;
  final Color holderColor;

  const _BombPainter({
    required this.angle,
    required this.targetAngle,
    required this.inWindow,
    required this.holderColor,
  });

  double _rad(double deg) => deg * pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = min(size.width, size.height) / 2 - 6;
    // Target direction marker (green wedge).
    final targetPaint = Paint()
      ..color = const Color(0xFF35C99E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      _rad(targetAngle - 30),
      60 * pi / 180,
      false,
      targetPaint,
    );
    // Spinning bomb pointer.
    final a = _rad(angle);
    final linePaint = Paint()
      ..color = inWindow ? const Color(0xFF35C99E) : holderColor
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(c, c + Offset(cos(a), sin(a)) * (r - 10), linePaint);
    canvas.drawCircle(
      c + Offset(cos(a), sin(a)) * (r - 10),
      12,
      Paint()..color = holderColor,
    );
    // Bomb body.
    canvas.drawCircle(c, 34, Paint()..color = FlatColors.ink);
    final fusePaint = Paint()
      ..color = const Color(0xFFFFC53D)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      c + const Offset(0, -34),
      c + const Offset(14, -52),
      fusePaint,
    );
    canvas.drawCircle(
      c + const Offset(16, -54),
      5,
      Paint()..color = const Color(0xFFFFC53D),
    );
  }

  @override
  bool shouldRepaint(covariant _BombPainter old) =>
      old.angle != angle ||
      old.targetAngle != targetAngle ||
      old.inWindow != inWindow;
}
