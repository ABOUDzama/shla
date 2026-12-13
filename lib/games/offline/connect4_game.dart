import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/player_names.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/game_table_surface.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import 'connect4_logic.dart';

/// أربعة في صف — Connect Four for two players on one phone.
///
/// Seven columns, six rows: tap a column, the disc falls to the bottom of the
/// stack. First to four in a line (across, down or diagonal) wins.
class Connect4Game extends StatefulWidget {
  const Connect4Game({super.key, this.debugPlayers});

  /// Test hook: skip the intro and start straight into the game.
  final List<String>? debugPlayers;

  static const String gameTitle = 'أربعة في صف';

  @override
  State<Connect4Game> createState() => _Connect4GameState();
}

class _Connect4GameState extends State<Connect4Game> {
  final Connect4Engine _game = Connect4Engine();
  List<String> _players = const ['لاعب 1', 'لاعب 2'];
  bool _showIntro = true;

  static const String _title = Connect4Game.gameTitle;
  static const Color _p1 = Color(0xFFE5484D); // coral red
  static const Color _p2 = Color(0xFFF2B01E); // amber yellow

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

  Color _color(int player) => player == 1 ? _p1 : _p2;

  TextStyle _t(double size, {FontWeight w = FontWeight.w700, Color? color}) =>
      flatCairo(fontSize: size, fontWeight: w, color: color ?? FlatColors.ink);

  void _drop(int col) {
    if (_game.isOver) return;
    final row = _game.drop(col);
    if (row < 0) {
      AudioService.playFailure();
      return;
    }
    AudioService.playClick();
    if (_game.winner != null) AudioService.playWinVoice();
    setState(() {});
  }

  void _restart() {
    setState(() {
      _game.reset();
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
              icon: '🔴',
              title: _title,
              playersLabel: 'لاعبين على موبايل واحد',
              description:
                  '٧ أعمدة و٦ صفوف. دوس على العمود والقرص بينزل لتحت. أول واحد يكوّن ٤ أقراص ورا بعض أفقي أو رأسي أو بالعرض يكسب. 🔴',
              onStart: () => setState(() => _showIntro = false),
            )
          : _game.isOver
          ? _over()
          : _play(),
    );
  }

  Widget _play() {
    return Column(
      children: [
        const SizedBox(height: 4),
        Expanded(
          child: GameTableSurface(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
            child: LayoutBuilder(
              builder: (context, c) {
                // The whole block (chips, turn, board, hint) is centred in the
                // surface and the hint sits right under the board.
                const chrome = 122.0;
                final availH = (c.maxHeight - chrome).clamp(140.0, c.maxHeight);
                final cell = (c.maxWidth / Connect4Engine.columns).clamp(
                  0.0,
                  availH / (Connect4Engine.rows + 0.9),
                );
                final boardW = cell * Connect4Engine.columns;
                final boardH = cell * Connect4Engine.rows;
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var p = 1; p <= 2; p++) ...[
                            if (p == 2) const SizedBox(width: 16),
                            Icon(Icons.circle, color: _color(p), size: 15),
                            const SizedBox(width: 6),
                            Text(
                              _players[p - 1],
                              style: _t(
                                14,
                                w: _game.turn == p
                                    ? FontWeight.w900
                                    : FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'دور ${_players[_game.turn - 1]}',
                        style: _t(16, w: FontWeight.w900),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: boardW,
                        height: boardH + cell * 0.9,
                        child: Column(
                          children: [
                            // Drop buttons, one per column.
                            SizedBox(
                              height: cell * 0.9,
                              child: Row(
                                children: [
                                  for (
                                    var col = 0;
                                    col < Connect4Engine.columns;
                                    col++
                                  )
                                    SizedBox(
                                      width: cell,
                                      child: Center(
                                        child: GestureDetector(
                                          onTap: _game.canDrop(col)
                                              ? () => _drop(col)
                                              : null,
                                          child: Icon(
                                            Icons.arrow_drop_down_rounded,
                                            size: cell * 0.85,
                                            color: _game.canDrop(col)
                                                ? _color(_game.turn)
                                                : FlatColors.ink.withValues(
                                                    alpha: 0.2,
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: boardW,
                              height: boardH,
                              child: CustomPaint(
                                painter: _BoardPainter(
                                  board: _game.board,
                                  p1: _p1,
                                  p2: _p2,
                                  line: _game.winningLine,
                                  columns: Connect4Engine.columns,
                                  rows: Connect4Engine.rows,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'دوس على العمود اللي تحبه',
                        style: _t(
                          12,
                          color: FlatColors.ink.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }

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
                roundId:
                    'connect4-${w}-${_game.board.expand((r) => r).where((c) => c != 0).length}',
                players: _players,
              ),
            const SizedBox(height: 10),
            Text(
              w == null
                  ? 'اللوحة اتملت ومحدش عمل ٤ في صف'
                  : '${_players[w - 1]} عمل ٤ في صف!',
              textAlign: TextAlign.center,
              style: _t(14, color: FlatColors.ink.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 240,
              child: FilledButton(
                onPressed: _restart,
                child: Text(
                  'العبوا تاني',
                  style: _t(16, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The board: a blue frame with round holes, discs drawn in each cell, and the
/// winning line ringed in white.
class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.board,
    required this.p1,
    required this.p2,
    required this.line,
    required this.columns,
    required this.rows,
  });

  final List<List<int>> board;
  final Color p1;
  final Color p2;
  final List<(int, int)> line;
  final int columns;
  final int rows;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / columns;
    final frame = Paint()..color = const Color(0xFF2E6FD8);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(cell * 0.18)),
      frame,
    );
    final hole = Paint()..color = const Color(0xFFFFFBF2);
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < columns; col++) {
        // Draw from the top row of the screen: board row 0 is the bottom.
        final screenRow = rows - 1 - row;
        final center = Offset((col + 0.5) * cell, (screenRow + 0.5) * cell);
        canvas.drawCircle(center, cell * 0.4, hole);
        final v = board[row][col];
        if (v != 0) {
          final disc = Paint()..color = v == 1 ? p1 : p2;
          canvas.drawCircle(center, cell * 0.34, disc);
          canvas.drawCircle(
            center,
            cell * 0.34,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.5)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        }
        if (line.contains((row, col))) {
          canvas.drawCircle(
            center,
            cell * 0.38,
            Paint()
              ..color = Colors.white
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
