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

double _angDist(double a, double b) {
  var d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

class _WheelPainter extends CustomPainter {
  final double angle;
  final double zoneWidth;
  final List<double> knives;
  final Color color;

  const _WheelPainter({
    required this.angle,
    required this.zoneWidth,
    required this.knives,
    required this.color,
  });

  double _rad(double deg) => (deg - 90) * pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = min(size.width, size.height) / 2 - 4;
    final rect = Rect.fromCircle(center: c, radius: r);

    final base = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(c, r, base);
    final border = Paint()
      ..color = FlatColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(c, r, border);

    // Target zone (green) around the top.
    final targetPaint = Paint()
      ..color = const Color(0xFF35C99E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16;
    canvas.drawArc(rect, _rad(-zoneWidth / 2), zoneWidth * pi / 180, false,
        targetPaint);

    // Red danger zone around the bottom.
    final redPaint = Paint()
      ..color = const Color(0xFFE5484D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16;
    canvas.drawArc(rect, _rad(180 - 25), 50 * pi / 180, false, redPaint);

    // Stuck knives.
    final knifePaint = Paint()
      ..color = FlatColors.ink
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final k in knives) {
      final a = _rad(k);
      canvas.drawLine(
        c + Offset(cos(a), sin(a)) * (r - 18),
        c + Offset(cos(a), sin(a)) * (r + 2),
        knifePaint,
      );
    }

    // Rotating marker (the knife in hand).
    final a = _rad(angle);
    final markerPaint = Paint()
      ..color = color
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(c, c + Offset(cos(a), sin(a)) * (r - 6), markerPaint);
    final dotPaint = Paint()..color = color;
    canvas.drawCircle(c + Offset(cos(a), sin(a)) * (r - 6), 9, dotPaint);
    canvas.drawCircle(c, 6, Paint()..color = FlatColors.ink);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) =>
      old.angle != angle ||
      old.zoneWidth != zoneWidth ||
      old.knives.length != knives.length ||
      old.color != color;
}

class KnifeThrowGame extends StatefulWidget {
  const KnifeThrowGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<KnifeThrowGame> createState() => _KnifeThrowGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _KnifeThrowGameState extends State<KnifeThrowGame> {
  bool _showIntro = true;
  bool _entranceFaded = false;
  _Phase _phase = _Phase.pickPlayers;
  late final Random _random =
      widget.randomSeed != null ? Random(widget.randomSeed!) : Random();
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

  List<double> _angles = [0, 0, 0, 0];
  List<double> _speeds = [2.5, 2.5, 2.5, 2.5];
  List<double> _zoneWidths = [60, 60, 60, 60];
  List<List<double>> _knives = [[], [], [], []];
  List<int> _hits = [0, 0, 0, 0];
  int _bestHits = 0;
  int _secondsLeft = _matchSeconds;
  bool _running = false;
  String _message = 'دوس على عجلتك لما المؤشر يبقى في الأخضر!';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _clockTimer;
  Timer? _spinTimer;
  Timer? _botTimer;

  void _cancelTimers() {
    _clockTimer?.cancel();
    _clockTimer = null;
    _spinTimer?.cancel();
    _spinTimer = null;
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
      _angles = List<double>.filled(4, 0);
      _speeds = List<double>.filled(4, 2.5);
      _zoneWidths = List<double>.filled(4, 60);
      _knives = [[], [], [], []];
      _hits = List<int>.filled(4, 0);
      _bestHits = 0;
      _secondsLeft = _matchSeconds;
      _running = true;
      _message = 'دوس على عجلتك لما المؤشر يبقى في الأخضر!';
      _winners = [];
      _phase = _Phase.playing;
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 5 && _secondsLeft > 0) ArcadeJuice.tick();
      if (_secondsLeft <= 0) _endByTime();
    });
    _spinTimer = Timer.periodic(const Duration(milliseconds: 40), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() {
        for (var i = 0; i < _seats; i++) {
          _angles[i] = (_angles[i] + _speeds[i]) % 360;
        }
      });
    });
    if (_botSeats.isNotEmpty) {
      _botTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (!mounted || _phase != _Phase.playing || !_running) return;
        for (final b in _botSeats) {
          final inZone = _angDist(_angles[b], 0) <= _zoneWidths[b] / 2;
          if (inZone && _random.nextDouble() < 0.6) {
            _throw(b);
          } else if (!inZone && _random.nextDouble() < 0.05) {
            _throw(b);
          }
        }
      });
    }
  }

  void _throw(int player) {
    if (_phase != _Phase.playing || !_running) return;
    final angle = _angles[player];
    final name = _botSeats.contains(player)
        ? 'بوت ${_arNum(player + 1)}'
        : PlayerNames.name(player);
    if (_angDist(angle, 0) <= _zoneWidths[player] / 2) {
      ArcadeJuice.score();
      setState(() {
        _hits[player]++;
        _bestHits = max(_bestHits, _hits[player]);
        _knives[player] = [..._knives[player], angle];
        _zoneWidths[player] = max(20, _zoneWidths[player] - 6);
        _speeds[player] = min(4.5, _speeds[player] + 0.2);
        _message = '$name رمى صح! 🔪 +١';
      });
      if (!_practice && _hits[player] >= _toWin) {
        _finish([player]);
      }
    } else if (_angDist(angle, 180) <= 25) {
      ArcadeJuice.fail();
      setState(() {
        _hits[player] = max(0, _hits[player] - 1);
        _message = '$name رمى في المنطقة الحمرا! 🔴 −١';
      });
    } else if (_knives[player]
        .any((k) => _angDist(angle, k) <= 10)) {
      ArcadeJuice.fail();
      setState(() {
        _hits[player] = max(0, _hits[player] - 1);
        _message = '$name خبّط في سكينة قديمة! 🔪 −١';
      });
    } else {
      ArcadeJuice.tap();
      setState(() => _message = '$name رمى.. وفاتت! حاول تاني');
    }
  }

  void _endByTime() {
    _running = false;
    _cancelTimers();
    final best = [for (var i = 0; i < _seats; i++) _hits[i]].reduce(max);
    if (_practice || best == 0) {
      _finish([]);
      return;
    }
    _finish([
      for (var i = 0; i < _seats; i++)
        if (_hits[i] == best) i,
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

  TextStyle _t(double size,
          {Color? color, FontWeight w = FontWeight.w800}) =>
      flatCairo(fontSize: size, fontWeight: w, color: color ?? FlatColors.ink)
          .copyWith(fontFamilyFallback: const ['Noto Color Emoji']);

  Widget _bigChoice(String label, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: SizedBox(
          width: 220,
          child: FilledButton(
              onPressed: onTap,
              child: Text(label, style: _t(18, color: Colors.white))),
        ),
      );

  Widget _buildPicker() => Center(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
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
          ]),
        ),
      );

  Widget _buildBots() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('نضيف بوتات؟', style: _t(26)),
          const SizedBox(height: 8),
          Text(
            _humans == 1
                ? 'من غير بوتات هتتدرب لوحدك وتشوف أعلى عدد رميات صح'
                : 'البوتات بتكمّل لحد ٤ لاعبين',
            style: _t(14, w: FontWeight.w600),
          ),
          const SizedBox(height: 20),
          _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
          _bigChoice('لا', () => _startMatch(_humans, false)),
        ]),
      );

  Widget _buildWheel(int player) {
    final isTop = _seats == 2
        ? player == 1
        : _seats > 2 && player < 2;
    final label = _botSeats.contains(player)
        ? 'بوت ${_arNum(player + 1)}'
        : PlayerNames.name(player);
    final color = _playerColors[player];
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$label — ${_arNum(_hits[player])} 🔪',
            style: _t(15)),
        const SizedBox(height: 4),
        SizedBox(
          width: 120,
          height: 120,
          child: CustomPaint(
            painter: _WheelPainter(
              angle: _angles[player],
              zoneWidth: _zoneWidths[player],
              knives: _knives[player],
              color: color,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(_botSeats.contains(player) ? 'بوت بيرمي لوحده' : 'دوس على العجلة!',
            style: _t(12, w: FontWeight.w700)),
      ],
    );
    return Expanded(
      child: GestureDetector(
        key: ValueKey('wheel_$player'),
        onTap: _botSeats.contains(player) ? null : () => _throw(player),
        behavior: HitTestBehavior.opaque,
        child: Container(
          margin: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color, width: 3),
          ),
          child: Center(
            child: isTop
                ? Transform.rotate(angle: pi, child: content)
                : content,
          ),
        ),
      ),
    );
  }

  Widget _buildArena() {
    final wheels = List.generate(_seats, _buildWheel);
    return Column(
      children: [
        Text(
          _practice
              ? 'ارمِ ٥ رميات صح قبل ما يخلص الوقت!'
              : 'أول واحد يرمي ${_arNum(_toWin)} رميات صح يكسب',
          style: _t(18),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text('باقي ${_arNum(_secondsLeft)} ثانية',
            style: _t(16, w: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(_message, style: _t(14, w: FontWeight.w700),
            textAlign: TextAlign.center),
        const SizedBox(height: 6),
        Expanded(
          child: _seats == 1
              ? Column(children: [wheels[0]])
              : _seats == 2
                  ? Column(children: [wheels[1], wheels[0]])
                  : Column(
                      children: [
                        Expanded(child: Row(children: [wheels[1], wheels[0]])),
                        Expanded(
                          child: Row(
                            children: _seats == 4
                                ? [wheels[3], wheels[2]]
                                : [
                                    const Expanded(child: SizedBox()),
                                    wheels[2]
                                  ],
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
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_practice) ...[
            Text('خلص الوقت!', style: _t(26)),
            const SizedBox(height: 8),
            Text('رميت ${_arNum(_bestHits)} رميات صح 🔪',
                style: _t(20)),
          ] else if (_winners.isEmpty) ...[
            Text('تعادل! محدش رمى صح', style: _t(24)),
          ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
            BotsWinLabel(
                gameTitle: 'ارمِ السكين',
                roundId: _roundId,
                players: [for (var i = 0; i < _humans; i++) PlayerNames.name(i)],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          ] else ...[
            VictoryFriends(
              gameTitle: 'ارمِ السكين',
              winnerName: _humanWinners
                  .map((w) => PlayerNames.name(w))
                  .join(' و '),
              winnerSeats: _humanWinners,
              playerCount: _seats,
              roundId: _roundId,
              players: [for (var i = 0; i < _humans; i++) PlayerNames.name(i)],
            ),
            if (_humanWinners.length < _winners.length) ...[
              const SizedBox(height: 8),
              Text('تعادل مع البوت! 🤖',
                  style: _t(16, w: FontWeight.w700)),
            ],
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => setState(() => _phase = _Phase.pickPlayers),
            child: Text('العب تاني',
                style: _t(18, color: Colors.white)),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'ارمِ السكين',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'ارمِ السكين',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'كل لاعب عنده عجلة بتلف.. دوس على عجلتك في اللحظة اللي المؤشر يبقى فيها في المنطقة الخضرا عشان ترمي صح! المنطقة الخضرا بتصغّر كل ما ترمي صح، ولو رمـيت على سكينة قديمة أو في المنطقة الحمرا بتخسر. أول واحد يرمي ٥ رميات صح يكسب، ولو خلصت الـ٤٥ ثانية الأعلى رميات صح يكسب!',
          icon: '🔪',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'ارمِ السكين',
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
