import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import '../../services/player_names.dart';
import '../../services/results_service.dart';
import '../../services/arcade_juice.dart';
import 'air_hockey_logic.dart';

/// هوكي الشلة: air hockey for 1-2. Drag your mallet inside your half and hit
/// the puck into the other goal. First to 5. Original code and flat art.
class AirHockeyGame extends StatefulWidget {
  const AirHockeyGame({super.key, this.randomSeed});

  final int? randomSeed;

  @override
  State<AirHockeyGame> createState() => _AirHockeyGameState();
}

enum _Phase { pickPlayers, playing, over }

class _AirHockeyGameState extends State<AirHockeyGame> {
  static const _emojiFallback = ['Noto Color Emoji'];
  static const _colors = [Color(0xFF4D8DFF), Color(0xFFFF8A5C)];

  bool _showIntro = true;
  _Phase _phase = _Phase.pickPlayers;
  String _roundId = '';
  late AirHockeyMatch _match;
  Timer? _ticker;
  final Map<int, int> _pointerSeat = {};
  Size _tableSize = const Size(1, 1);

  TextStyle _t(
    double size, {
    FontWeight w = FontWeight.w800,
    Color color = FlatColors.ink,
  }) => flatCairo(
    fontSize: size,
    fontWeight: w,
    color: color,
  ).copyWith(fontFamilyFallback: _emojiFallback);

  @visibleForTesting
  AirHockeyMatch get debugMatch => _match;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _startGame(int humans) {
    ArcadeJuice.tap();
    _roundId = ResultsService.newRoundId();
    _ticker?.cancel();
    _pointerSeat.clear();
    setState(() {
      _match = AirHockeyMatch(
        random: widget.randomSeed != null ? Random(widget.randomSeed!) : null,
      );
      if (humans == 1) _match.botSeats.add(1);
      _phase = _Phase.playing;
    });
    _ticker = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!mounted) return;
      setState(() {
        final before = _match.scores[0] + _match.scores[1];
        _match.step(0.016);
        if (_match.scores[0] + _match.scores[1] > before) ArcadeJuice.score();
        if (_match.over) {
          _ticker?.cancel();
          _phase = _Phase.over;
          final w = _match.winner;
          if (w != null) {
            _match.botSeats.contains(w)
                ? ArcadeJuice.lose()
                : ArcadeJuice.win();
          }
        }
      });
    });
  }

  Offset _toUnits(Offset local) => Offset(
    local.dx / _tableSize.width * AirHockeyMatch.fieldW,
    local.dy / _tableSize.height * AirHockeyMatch.fieldH,
  );

  void _down(PointerDownEvent e) {
    if (_phase != _Phase.playing) return;
    final u = _toUnits(e.localPosition);
    final seat = u.dy >= AirHockeyMatch.fieldH / 2 ? 0 : 1;
    if (_match.botSeats.contains(seat)) return;
    if (_pointerSeat.containsValue(seat)) return;
    _pointerSeat[e.pointer] = seat;
    _match.setTarget(seat, u.dx, u.dy);
  }

  void _move(PointerMoveEvent e) {
    final seat = _pointerSeat[e.pointer];
    if (seat == null || _phase != _Phase.playing) return;
    final u = _toUnits(e.localPosition);
    _match.setTarget(seat, u.dx, u.dy);
  }

  void _up(PointerEvent e) {
    final seat = _pointerSeat.remove(e.pointer);
    if (seat != null && _phase == _Phase.playing) _match.clearTarget(seat);
  }

  // ------------------------------------------------------------ pickers ---

  Widget _bigChoice(String label, VoidCallback onTap, {Key? key}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: SizedBox(
      width: 220,
      child: FilledButton(
        key: key,
        onPressed: onTap,
        child: Text(label, style: _t(18, color: Colors.white)),
      ),
    ),
  );

  Widget _pickPlayers() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('كام لاعب؟ 🏒', style: _t(22, w: FontWeight.w900)),
        const SizedBox(height: 8),
        Text(
          'لاعب واحد = تلعب ضد بوت 🤖',
          style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
        ),
        const SizedBox(height: 20),
        _bigChoice(
          'لاعب واحد',
          () => _startGame(1),
          key: const ValueKey('hockey_one'),
        ),
        _bigChoice(
          'لاعبين',
          () => _startGame(2),
          key: const ValueKey('hockey_two'),
        ),
      ],
    ),
  );

  // -------------------------------------------------------------- game ---

  Widget _scoreChip(int seat) {
    final c = _colors[seat];
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c, width: 1.5),
      ),
      child: Text(
        '${_match.botSeats.contains(seat) ? '🤖 ' : ''}${PlayerNames.name(seat)}  ${_match.scores[seat]}',
        textDirection: TextDirection.rtl,
        style: _t(13, w: FontWeight.w900),
      ),
    );
  }

  Widget _playing() {
    return Column(
      children: [
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [_scoreChip(1), _scoreChip(0)],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '⏱ باقي ${(AirHockeyMatch.maxSeconds - _match.time).ceil()} ثانية — أول واحد يوصل ${AirHockeyMatch.goalsToWin} يكسب',
            style: _t(
              12,
              w: FontWeight.w700,
              color: FlatColors.ink.withValues(alpha: 0.6),
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Center(
              child: AspectRatio(
                aspectRatio: AirHockeyMatch.fieldW / AirHockeyMatch.fieldH,
                child: LayoutBuilder(
                  builder: (context, c) {
                    _tableSize = Size(c.maxWidth, c.maxHeight);
                    return Listener(
                      key: const ValueKey('hockey_table'),
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: _down,
                      onPointerMove: _move,
                      onPointerUp: _up,
                      onPointerCancel: _up,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: CustomPaint(
                          painter: _HockeyPainter(_match, _colors),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOver() {
    final w = _match.winner;
    final humans = [
      for (var i = 0; i < 2; i++)
        if (!_match.botSeats.contains(i)) PlayerNames.name(i),
    ];
    Widget head;
    if (w == null) {
      head = Text('تعادل! الوقت خلص 🤝', style: _t(22));
    } else if (_match.botSeats.contains(w)) {
      head = BotsWinLabel(
        gameTitle: 'هوكي الشلة',
        style: _t(22),
        roundId: _roundId,
        players: humans,
      );
    } else {
      head = VictoryFriends(
        gameTitle: 'هوكي الشلة',
        winnerName: PlayerNames.name(w),
        winnerSeats: [w],
        playerCount: 2,
        roundId: _roundId,
        players: humans,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        head,
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => setState(() => _phase = _Phase.pickPlayers),
          child: Text('العبوا تاني 🏒', style: _t(18, color: Colors.white)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'هوكي الشلة',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'هوكي الشلة',
          playersLabel: '١-٢ لاعبين',
          showBotsChip: true,
          description:
              'اسحب المضرب في نصّك من الترابيزة واضرب القرص في جون الخصم. أول واحد يسجّل ${AirHockeyMatch.goalsToWin} يكسب، ولو الوقت خلص الأعلى سكور يكسب 🏒',
          icon: '🏒',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    return OfflineGameScaffold(
      title: 'هوكي الشلة',
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: switch (_phase) {
          _Phase.pickPlayers => _pickPlayers(),
          _Phase.over => Center(child: _buildOver()),
          _Phase.playing => _playing(),
        },
      ),
    );
  }
}

class _HockeyPainter extends CustomPainter {
  _HockeyPainter(this.m, this.colors);

  final AirHockeyMatch m;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / AirHockeyMatch.fieldW;
    final sy = size.height / AirHockeyMatch.fieldH;
    Offset P(double x, double y) => Offset(x * sx, y * sy);
    const fh = AirHockeyMatch.fieldH;

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFEAF6FF),
    );
    final line = Paint()
      ..color = const Color(0xFF4D8DFF).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawLine(P(0, fh / 2), P(100, fh / 2), line);
    canvas.drawCircle(P(50, fh / 2), 16 * sx, line);
    // goal mouths
    for (final top in [true, false]) {
      final r = Rect.fromCenter(
        center: P(50, top ? 0 : fh),
        width: AirHockeyMatch.goalHalf * 2 * sx,
        height: 8 * sy,
      );
      canvas.drawRect(
        r,
        Paint()..color = colors[top ? 1 : 0].withValues(alpha: 0.35),
      );
      canvas.drawArc(
        Rect.fromCenter(
          center: P(50, top ? 0 : fh),
          width: 52 * sx,
          height: 52 * sx,
        ),
        top ? 0 : pi,
        pi,
        false,
        line,
      );
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = FlatColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );

    // mallets
    for (var s = 0; s < 2; s++) {
      final c = P(m.mx[s], m.my[s]);
      final r = AirHockeyMatch.malletR * sx;
      canvas.drawCircle(
        c + Offset(0, r * 0.18),
        r,
        Paint()..color = Colors.black.withValues(alpha: 0.2),
      );
      canvas.drawCircle(c, r, Paint()..color = FlatColors.ink);
      canvas.drawCircle(c, r * 0.88, Paint()..color = colors[s]);
      canvas.drawCircle(
        c,
        r * 0.42,
        Paint()..color = Colors.white.withValues(alpha: 0.6),
      );
    }
    // puck
    final pc = P(m.puckX, m.puckY);
    final pr = AirHockeyMatch.puckR * sx;
    canvas.drawCircle(
      pc + Offset(0, pr * 0.3),
      pr,
      Paint()..color = Colors.black.withValues(alpha: 0.22),
    );
    canvas.drawCircle(pc, pr, Paint()..color = FlatColors.ink);
    canvas.drawCircle(pc, pr * 0.5, Paint()..color = const Color(0xFF55616E));
  }

  @override
  bool shouldRepaint(covariant _HockeyPainter old) => true;
}
