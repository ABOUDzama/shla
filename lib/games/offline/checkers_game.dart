import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/player_names.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/game_table_surface.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import 'checkers_logic.dart';

/// الضامة — Egyptian draughts for two players on one phone.
class CheckersGame extends StatefulWidget {
  const CheckersGame({super.key, this.debugPlayers});

  /// Test hook: skip the intro and start straight into the game.
  final List<String>? debugPlayers;

  static const String gameTitle = 'الضامة';

  @override
  State<CheckersGame> createState() => _CheckersGameState();
}

class _CheckersGameState extends State<CheckersGame> {
  final CheckersEngine _game = CheckersEngine();
  List<String> _players = const ['لاعب 1', 'لاعب 2'];
  bool _showIntro = true;
  int? _selRow;
  int? _selCol;
  List<CheckersMove> _legal = const [];

  static const String _title = CheckersGame.gameTitle;
  static const Color _p1 = Color(0xFFE5484D); // coral
  static const Color _p2 = Color(0xFF2B2140); // ink
  static const Color _lightSquare = Color(0xFFF6E7CE);
  static const Color _darkSquare = Color(0xFF8B6A4F);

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

  TextStyle _t(double size, {FontWeight w = FontWeight.w700, Color? color}) =>
      flatCairo(fontSize: size, fontWeight: w, color: color ?? FlatColors.ink);

  void _select(int row, int col) {
    final moves = _game.legalMovesFrom(row, col);
    setState(() {
      if (moves.isEmpty) {
        _selRow = null;
        _selCol = null;
        _legal = const [];
      } else {
        _selRow = row;
        _selCol = col;
        _legal = moves;
      }
    });
  }

  void _tapAt(int row, int col) {
    if (_game.isOver) return;
    if (_selRow != null) {
      CheckersMove? move;
      for (final m in _legal) {
        if (m.toRow == row && m.toCol == col) {
          move = m;
          break;
        }
      }
      if (move != null) {
        final before = _game.winner;
        _game.apply(move);
        AudioService.playClick();
        if (_game.winner != null && before == null) AudioService.playWinVoice();
        setState(() {
          if (_game.inChain) {
            _selRow = _game.chainRow;
            _selCol = _game.chainCol;
            _legal = _game.legalMovesFrom(_game.chainRow!, _game.chainCol!);
          } else {
            _selRow = null;
            _selCol = null;
            _legal = const [];
          }
        });
        return;
      }
    }
    // Tapping another of your own pieces switches the selection.
    if (CheckersEngine.ownerOf(_game.board[row][col]) == _game.turn) {
      _select(row, col);
    } else {
      setState(() {
        _selRow = null;
        _selCol = null;
        _legal = const [];
      });
    }
  }

  void _restart() {
    setState(() {
      _game.reset();
      _showIntro = false;
      _selRow = null;
      _selCol = null;
      _legal = const [];
    });
  }

  String get _hint {
    if (_game.inChain) return 'كمّل الأكل';
    if (_game.hasCapture(_game.turn)) return 'الأكل إجباري، لازم تاكل';
    return 'دوس على قطعة من بتوعك عشان تختارها';
  }

  @override
  Widget build(BuildContext context) {
    return OfflineGameScaffold(
      title: _title,
      backgroundColor: FlatColors.bg,
      body: _showIntro
          ? GameIntroWidget(
              icon: '⚫',
              title: _title,
              playersLabel: 'لاعبين على موبايل واحد',
              description:
                  '٨×٨ و١٢ قطعة لكل واحد. القطعة بتمشي خطوة قطرية لقدام، والأكل بالقفز فوق قطعة الخصم. الأكل إجباري، ولو فيه أكل تاني بنفس القطعة لازم تكمّله. اللي يوصل لآخر صف بيترقّى لبنت وبيتحرك في كل الاتجاهات. اللي يخلص عليه قطعه أو حركاته يخسر. ⚫',
              onStart: () => setState(() => _showIntro = false),
            )
          : _game.isOver
          ? _over()
          : _play(),
    );
  }

  Widget _scoreChip(int player) {
    final active = _game.turn == player;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: active ? FlatColors.tileWhite : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? (player == 1 ? _p1 : _p2) : FlatColors.border,
          width: 2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 14, color: player == 1 ? _p1 : _p2),
          const SizedBox(width: 6),
          Text(
            '${_players[player - 1]} · ${_game.countOf(player)}',
            style: _t(14, w: active ? FontWeight.w900 : FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _play() {
    return Column(
      children: [
        const SizedBox(height: 4),
        Expanded(
          child: GameTableSurface(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
            child: LayoutBuilder(
              builder: (context, c) {
                const chrome = 136.0;
                final availH = (c.maxHeight - chrome).clamp(140.0, c.maxHeight);
                final cell = (c.maxWidth / CheckersEngine.size).clamp(
                  0.0,
                  availH / CheckersEngine.size,
                );
                final side = cell * CheckersEngine.size;
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _scoreChip(1),
                          const SizedBox(width: 10),
                          _scoreChip(2),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'دور ${_players[_game.turn - 1]}',
                        style: _t(16, w: FontWeight.w900),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: side,
                        height: side,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (d) {
                            final col = (d.localPosition.dx / cell).floor();
                            final row = (d.localPosition.dy / cell).floor();
                            if (row < 0 || row >= CheckersEngine.size) return;
                            if (col < 0 || col >= CheckersEngine.size) return;
                            _tapAt(row, col);
                          },
                          child: CustomPaint(
                            painter: _CheckersPainter(
                              board: _game.board,
                              p1: _p1,
                              p2: _p2,
                              light: _lightSquare,
                              dark: _darkSquare,
                              selRow: _selRow,
                              selCol: _selCol,
                              legal: _legal,
                              chainRow: _game.chainRow,
                              chainCol: _game.chainCol,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _hint,
                        textAlign: TextAlign.center,
                        style: _t(
                          13,
                          color: FlatColors.ink.withValues(alpha: 0.7),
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
                roundId: 'checkers-$w-${_game.moves}',
                players: _players,
              ),
            const SizedBox(height: 10),
            Text(
              w == null
                  ? '٦٠ حركة من غير أكل، الجولة انتهت بالتعادل'
                  : w == 1
                  ? 'خلّصت قطع ${_players[1]}!'
                  : 'خلّصت قطع ${_players[0]}!',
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

/// Board colours and painting shared with the Bluetooth room.
const Color kCheckersP1 = Color(0xFFE5484D);
const Color kCheckersP2 = Color(0xFF2B2140);
const Color kCheckersLight = Color(0xFFF6E7CE);
const Color kCheckersDark = Color(0xFF8B6A4F);

typedef CheckersBoardPainter = _CheckersPainter;

class _CheckersPainter extends CustomPainter {
  _CheckersPainter({
    required this.board,
    required this.p1,
    required this.p2,
    required this.light,
    required this.dark,
    required this.selRow,
    required this.selCol,
    required this.legal,
    required this.chainRow,
    required this.chainCol,
  });

  final List<List<int>> board;
  final Color p1;
  final Color p2;
  final Color light;
  final Color dark;
  final int? selRow;
  final int? selCol;
  final List<CheckersMove> legal;
  final int? chainRow;
  final int? chainCol;

  @override
  void paint(Canvas canvas, Size size) {
    const n = CheckersEngine.size;
    final cell = size.width / n;
    final boardRect = Rect.fromLTWH(0, 0, cell * n, cell * n);
    final rrect = RRect.fromRectAndRadius(
      boardRect,
      Radius.circular(cell * 0.25),
    );
    canvas.save();
    canvas.clipRRect(rrect);
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final isDark = (r + c).isOdd;
        final paint = Paint()..color = isDark ? dark : light;
        canvas.drawRect(Rect.fromLTWH(c * cell, r * cell, cell, cell), paint);
      }
    }
    canvas.restore();
    // Wooden frame so the board edge reads against the cream background.
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = const Color(0xFF6B4A33)
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.12,
    );

    // Piece radius.
    final pr = cell * 0.34;

    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final piece = board[r][c];
        if (piece == 0) continue;
        final center = Offset((c + 0.5) * cell, (r + 0.5) * cell);
        final color = CheckersEngine.ownerOf(piece) == 1 ? p1 : p2;
        canvas.drawCircle(
          center,
          pr,
          Paint()..color = Colors.black.withValues(alpha: 0.18),
        );
        canvas.drawCircle(
          center.translate(0, -cell * 0.02),
          pr,
          Paint()..color = color,
        );
        canvas.drawCircle(
          center.translate(0, -cell * 0.02),
          pr * 0.72,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.22)
            ..style = PaintingStyle.fill,
        );
        if (CheckersEngine.isKing(piece)) {
          _crown(canvas, center.translate(0, -cell * 0.02), pr * 0.9);
        }
      }
    }

    // Selection ring.
    if (selRow != null && selCol != null) {
      final center = Offset((selCol! + 0.5) * cell, (selRow! + 0.5) * cell);
      canvas.drawCircle(
        center,
        pr * 1.18,
        Paint()
          ..color = FlatColors.ink.withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.06,
      );
    }
    // Chain highlight.
    if (chainRow != null && chainCol != null) {
      final center = Offset((chainCol! + 0.5) * cell, (chainRow! + 0.5) * cell);
      canvas.drawCircle(
        center,
        pr * 1.32,
        Paint()
          ..color = const Color(0xFFFFC233)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.05,
      );
    }

    // Legal destinations.
    final dot = Paint()..color = const Color(0xFF35C99E);
    for (final m in legal) {
      final center = Offset((m.toCol + 0.5) * cell, (m.toRow + 0.5) * cell);
      if (m.isCapture) {
        canvas.drawCircle(
          center,
          pr * 1.05,
          Paint()
            ..color = const Color(0xFF35C99E)
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.06,
        );
      } else {
        canvas.drawCircle(center, cell * 0.12, dot);
      }
    }
  }

  void _crown(Canvas canvas, Offset center, double r) {
    final paint = Paint()..color = const Color(0xFFFFC233);
    final path = Path();
    final w = r * 1.05;
    final h = r * 0.72;
    final left = center.dx - w / 2;
    final top = center.dy - h / 2;
    path.moveTo(left, top + h);
    path.lineTo(left, top + h * 0.25);
    path.lineTo(left + w * 0.25, top + h * 0.55);
    path.lineTo(left + w * 0.5, top);
    path.lineTo(left + w * 0.75, top + h * 0.55);
    path.lineTo(left + w, top + h * 0.25);
    path.lineTo(left + w, top + h);
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CheckersPainter old) =>
      old.board != board ||
      old.selRow != selRow ||
      old.selCol != selCol ||
      old.chainRow != chainRow ||
      old.chainCol != chainCol ||
      old.legal.length != legal.length;
}
