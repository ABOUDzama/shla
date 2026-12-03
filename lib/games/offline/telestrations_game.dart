import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/player_names.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import 'telestrations_logic.dart';

/// تليفون الرسم — one phone goes round: draw the secret word, the next player
/// guesses it.
class TelestrationsGame extends StatefulWidget {
  const TelestrationsGame({super.key, this.debugPlayers});

  /// Test hook: skip the intro and start straight into the game.
  final List<String>? debugPlayers;

  static const String gameTitle = 'تليفون الرسم';

  @override
  State<TelestrationsGame> createState() => _TelestrationsGameState();
}

enum _Phase { draw, guess, result, over }

class _TelestrationsGameState extends State<TelestrationsGame> {
  final TelestrationsEngine _game = TelestrationsEngine();
  List<String> _players = const ['لاعب 1', 'لاعب 2'];
  bool _showIntro = true;
  _Phase _phase = _Phase.draw;
  final List<_Stroke> _strokes = [];
  Color _color = const Color(0xFF2B2140);
  final TextEditingController _guess = TextEditingController();
  bool? _lastCorrect;

  static const String _title = TelestrationsGame.gameTitle;

  static const List<Color> _palette = [
    Color(0xFF2B2140),
    Color(0xFFE5484D),
    Color(0xFF4D8DFF),
    Color(0xFF35C99E),
    Color(0xFFF2B01E),
    Color(0xFF9B7EDE),
  ];

  @override
  void initState() {
    super.initState();
    final names = widget.debugPlayers;
    if (names != null && names.length >= 2) {
      _players = names;
      _showIntro = false;
    } else {
      _players = [PlayerNames.name(0), PlayerNames.name(1)];
    }
  }

  @override
  void dispose() {
    _guess.dispose();
    super.dispose();
  }

  TextStyle _t(double size, {FontWeight w = FontWeight.w700, Color? color}) =>
      flatCairo(fontSize: size, fontWeight: w, color: color ?? FlatColors.ink);

  void _clearBoard() {
    setState(() {
      _strokes.clear();
    });
  }

  void _undo() {
    setState(() {
      if (_strokes.isNotEmpty) _strokes.removeLast();
    });
  }

  void _finishDrawing() {
    setState(() {
      _phase = _Phase.guess;
      _guess.clear();
    });
  }

  void _submitGuess() {
    final correct = _game.submitGuess(_guess.text);
    if (correct) AudioService.playWinVoice();
    setState(() {
      _lastCorrect = correct;
      _phase = _Phase.result;
    });
  }

  void _next() {
    setState(() {
      _game.nextRound();
      _strokes.clear();
      _guess.clear();
      _lastCorrect = null;
      _phase = _game.over ? _Phase.over : _Phase.draw;
    });
  }

  void _restart() {
    setState(() {
      _game.start();
      _strokes.clear();
      _guess.clear();
      _lastCorrect = null;
      _phase = _Phase.draw;
      _showIntro = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return OfflineGameScaffold(
      title: _title,
      backgroundColor: FlatColors.bg,
      body: _showIntro
          ? GameIntroWidget(
              icon: '✏️',
              title: _title,
              playersLabel: 'لاعبين على موبايل واحد',
              description:
                  'موبايل واحد بيلف: واحد بيرسم كلمة سرية من ٣ كلمات، وبعدها بيسلّم الموبايل للتاني يخمّن اللي اترسم. كل تخمين صح بنقطة، وبعد ٤ جولات اللي نقاطه أكتر يكسب. ✏️',
              onStart: () => setState(() => _showIntro = false),
            )
          : _phase == _Phase.over
              ? _over()
              : _body(),
    );
  }

  Widget _body() {
    final drawer = _players[_game.turn - 1];
    final guesser = _players[_game.turn == 1 ? 1 : 0];
    return Column(
      children: [
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('${_players[0]} · ${_game.score1}', style: _t(13)),
            const SizedBox(width: 14),
            Text('${_players[1]} · ${_game.score2}', style: _t(13)),
            const SizedBox(width: 14),
            Text('الجولة ${_game.roundsPlayed} من ٤', style: _t(13)),
          ],
        ),
        const SizedBox(height: 6),
        if (_phase == _Phase.draw) ...[
          Text('$drawer بيرسم', style: _t(16, w: FontWeight.w900)),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: FlatColors.tileWhite,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: FlatColors.border, width: 2),
            ),
            child: Text('الكلمة: ${_game.currentWord}',
                style: _t(15, w: FontWeight.w900, color: FlatColors.playerBlue)),
          ),
          const SizedBox(height: 6),
        ] else if (_phase == _Phase.guess) ...[
          Text('$guesser يخمّن', style: _t(16, w: FontWeight.w900)),
          const SizedBox(height: 6),
        ] else
          const SizedBox(height: 4),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: FlatColors.border, width: 2),
              ),
              clipBehavior: Clip.antiAlias,
              child: _phase == _Phase.draw
                  ? LayoutBuilder(builder: (context, c) {
                      final size = Size(c.maxWidth, c.maxHeight);
                      void addPoint(Offset p, {bool start = false}) {
                        setState(() {
                          if (start || _strokes.isEmpty) {
                            _strokes.add(_Stroke(_color, [_normalize(p, size)]));
                          } else {
                            _strokes.last.points.add(_normalize(p, size));
                          }
                        });
                      }

                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (d) => addPoint(d.localPosition, start: true),
                        onPanUpdate: (d) => addPoint(d.localPosition),
                        onPanEnd: (_) => setState(() {}),
                        child: CustomPaint(
                          size: size,
                          painter: _StrokesPainter(strokes: _strokes),
                        ),
                      );
                    })
                  : CustomPaint(
                      painter: _StrokesPainter(strokes: _strokes),
                      child: const SizedBox.expand(),
                    ),
            ),
          ),
        ),
        if (_phase == _Phase.draw) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final color in _palette)
                GestureDetector(
                  onTap: () => setState(() => _color = color),
                  child: Container(
                    width: 26,
                    height: 26,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _color == color ? FlatColors.ink : Colors.transparent,
                        width: 3,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: _undo,
                child: Text('تراجع', style: _t(13)),
              ),
              TextButton(
                onPressed: _clearBoard,
                child: Text('امسح', style: _t(13)),
              ),
              const SizedBox(width: 6),
              FilledButton(
                onPressed: _finishDrawing,
                child: Text('خلصت الرسم', style: _t(14, color: Colors.white)),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ] else if (_phase == _Phase.guess) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _guess,
                    textAlign: TextAlign.right,
                    style: _t(15),
                    decoration: InputDecoration(
                      hintText: 'اكتب تخمينك',
                      hintStyle: _t(14, color: FlatColors.ink.withValues(alpha: 0.4)),
                      filled: true,
                      fillColor: FlatColors.tileWhite,
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: FlatColors.border, width: 2),
                      ),
                    ),
                    onSubmitted: (_) => _submitGuess(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _submitGuess,
                  child: Text('خمّن', style: _t(14, color: Colors.white)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ] else if (_phase == _Phase.result) ...[
          const SizedBox(height: 8),
          Text(
            _lastCorrect == true ? 'صح! ✅' : 'غلط ❌',
            style: _t(20, w: FontWeight.w900,
                color: _lastCorrect == true ? FlatColors.mintDark : FlatColors.playerRed),
          ),
          const SizedBox(height: 2),
          Text('الكلمة كانت: ${_game.currentWord}',
              style: _t(13, color: FlatColors.ink.withValues(alpha: 0.7))),
          const SizedBox(height: 6),
          FilledButton(
            onPressed: _next,
            child: Text('الدور على التاني', style: _t(14, color: Colors.white)),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Offset _normalize(Offset p, Size size) => Offset(
        p.dx / size.width,
        p.dy / size.height,
      );

  Widget _over() {
    final w = _game.winner;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (w == null)
              Text('تعادل! 🤝', style: _t(24, w: FontWeight.w900))
            else
              VictoryFriends(
                gameTitle: _title,
                winnerName: _players[w - 1],
                winnerSeats: [w - 1],
                playerCount: _players.length,
                roundId: 'telestrations-$w-${_game.score1}-${_game.score2}',
                players: _players,
              ),
            const SizedBox(height: 10),
            Text(
              w == null
                  ? 'نفس النقاط: ${_game.score1} لكل واحد'
                  : 'النتيجة ${_game.score1} مقابل ${_game.score2}',
              textAlign: TextAlign.center,
              style: _t(14, color: FlatColors.ink.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 240,
              child: FilledButton(
                onPressed: _restart,
                child: Text('العبوا تاني 🔁', style: _t(16, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stroke {
  _Stroke(this.color, this.points);

  final Color color;
  final List<Offset> points;
}

class _StrokesPainter extends CustomPainter {
  _StrokesPainter({required this.strokes});

  final List<_Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      final paint = Paint()
        ..color = stroke.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (stroke.points.length == 1) {
        final p = Offset(
            stroke.points.first.dx * size.width, stroke.points.first.dy * size.height);
        canvas.drawCircle(p, 2.5, Paint()..color = stroke.color);
        continue;
      }
      final path = Path();
      final first = Offset(
          stroke.points.first.dx * size.width, stroke.points.first.dy * size.height);
      path.moveTo(first.dx, first.dy);
      for (var i = 1; i < stroke.points.length; i++) {
        final p = Offset(
            stroke.points[i].dx * size.width, stroke.points[i].dy * size.height);
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StrokesPainter old) => true;
}
