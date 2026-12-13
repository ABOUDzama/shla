import 'dart:math';

import 'package:flutter/material.dart';

import '../../theme/flat_theme.dart';
import 'ludo_logic.dart';

/// The classic 15x15 Ludo board, drawn as original flat art: 52-square track,
/// four yards with token pads, four home columns and the four-triangle center.
///
/// Extracted from the offline لودو الشلة screen so the online mode renders the
/// exact same board. Everything is state-driven: pass the token positions
/// (steps per seat, [LudoGame.yard] .. [LudoGame.finished]), whose turn it is,
/// and which tokens may move.
class LudoBoard extends StatelessWidget {
  const LudoBoard({
    super.key,
    required this.tokens,
    required this.playerCount,
    required this.currentPlayer,
    required this.seatLabel,
    this.isBot,
    this.legal = const <int>[],
    this.onTokenTap,
    this.showNames = true,
  });

  /// Token steps per seat: [LudoGame.yard], 0..57, [LudoGame.finished].
  final List<List<int>> tokens;
  final int playerCount;
  final int currentPlayer;
  final String Function(int seat) seatLabel;
  final bool Function(int seat)? isBot;

  /// Token indices of [currentPlayer] that may move right now.
  final List<int> legal;
  final void Function(int token)? onTokenTap;
  final bool showNames;

  static const List<String> emojiFallback = ['Noto Color Emoji'];

  /// Classic Ludo palette: red top-left, green top-right, yellow
  /// bottom-right, blue bottom-left (reference board colors, drawn as
  /// original flat art).
  static const List<Color> colors = [
    Color(0xFFEF3437),
    Color(0xFF18A957),
    Color(0xFFF7C500),
    Color(0xFF1B96D3),
  ];

  /// The 52 main-track squares as (row, col) on the 15x15 board grid.
  static const List<(int, int)> path = [
    (6, 1),
    (6, 2),
    (6, 3),
    (6, 4),
    (6, 5),
    (5, 6),
    (4, 6),
    (3, 6),
    (2, 6),
    (1, 6),
    (0, 6),
    (0, 7),
    (0, 8),
    (1, 8),
    (2, 8),
    (3, 8),
    (4, 8),
    (5, 8),
    (6, 9),
    (6, 10),
    (6, 11),
    (6, 12),
    (6, 13),
    (6, 14),
    (7, 14),
    (8, 14),
    (8, 13),
    (8, 12),
    (8, 11),
    (8, 10),
    (8, 9),
    (9, 8),
    (10, 8),
    (11, 8),
    (12, 8),
    (13, 8),
    (14, 8),
    (14, 7),
    (14, 6),
    (13, 6),
    (12, 6),
    (11, 6),
    (10, 6),
    (9, 6),
    (8, 5),
    (8, 4),
    (8, 3),
    (8, 2),
    (8, 1),
    (8, 0),
    (7, 0),
    (6, 0),
  ];

  /// Home-column cells per player (steps 51..55; step 56 lands on [homeEnd]).
  static const List<List<(int, int)>> homeCol = [
    [(7, 1), (7, 2), (7, 3), (7, 4), (7, 5)],
    [(1, 7), (2, 7), (3, 7), (4, 7), (5, 7)],
    [(7, 13), (7, 12), (7, 11), (7, 10), (7, 9)],
    [(13, 7), (12, 7), (11, 7), (10, 7), (9, 7)],
  ];

  /// The cell a token sits on when it has finished (step 57 shows here).
  static const List<(int, int)> homeEnd = [(7, 6), (6, 7), (7, 8), (8, 7)];

  /// Yard spots (the four token pads) per player, absolute (row, col).
  static const List<List<(int, int)>> yardSpots = [
    [(1, 1), (1, 4), (4, 1), (4, 4)],
    [(1, 10), (1, 13), (4, 10), (4, 13)],
    [(10, 10), (10, 13), (13, 10), (13, 13)],
    [(10, 1), (10, 4), (13, 1), (13, 4)],
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final side = c.maxWidth < c.maxHeight ? c.maxWidth : c.maxHeight;
        final cell = side / 15;
        return SizedBox(
          width: side,
          height: side,
          child: Stack(
            clipBehavior: Clip.none,
            children: [..._boardCells(cell), ..._tokens(cell)],
          ),
        );
      },
    );
  }

  int? _yardOf(int row, int col) {
    const yardRows = [(0, 5), (0, 5), (9, 14), (9, 14)];
    const yardCols = [(0, 5), (9, 14), (9, 14), (0, 5)];
    for (var p = 0; p < 4; p++) {
      if (row >= yardRows[p].$1 &&
          row <= yardRows[p].$2 &&
          col >= yardCols[p].$1 &&
          col <= yardCols[p].$2) {
        return p;
      }
    }
    return null;
  }

  int? _startOwner(int row, int col) {
    for (var p = 0; p < 4; p++) {
      if (path[(p * 13) % 52] == (row, col)) return p;
    }
    return null;
  }

  Color _cellColor(int row, int col) {
    for (var p = 0; p < 4; p++) {
      if (homeCol[p].contains((row, col))) return colors[p];
      if (homeEnd[p] == (row, col)) return colors[p];
    }
    final start = _startOwner(row, col);
    if (start != null) return colors[start];
    return Colors.white;
  }

  List<Widget> _boardCells(double cell) {
    final cells = <Widget>[];
    for (var row = 0; row < 15; row++) {
      for (var col = 0; col < 15; col++) {
        if (_yardOf(row, col) != null) continue; // yards drawn as overlays
        final onTrack = path.contains((row, col));
        final isHomeCol = homeCol.any((c) => c.contains((row, col)));
        if (!onTrack && !isHomeCol) continue; // center drawn as overlay
        final trackIndex = onTrack ? path.indexOf((row, col)) : -1;
        final start = _startOwner(row, col);
        final safe =
            onTrack && start == null && LudoGame.isSafeSquare(trackIndex);
        cells.add(
          Positioned(
            left: col * cell,
            top: row * cell,
            width: cell,
            height: cell,
            child: Container(
              decoration: BoxDecoration(
                color: _cellColor(row, col),
                border: Border.all(color: FlatColors.border, width: 0.6),
              ),
              child: safe
                  ? Center(
                      child: Text(
                        '⭐',
                        style: TextStyle(
                          fontSize: cell * 0.42,
                          fontFamilyFallback: emojiFallback,
                        ),
                      ),
                    )
                  : start != null
                  ? Center(
                      child: Transform.rotate(
                        angle: [pi / 2, pi, -pi / 2, 0.0][start],
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          color: Colors.white,
                          size: cell * 0.5,
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        );
      }
    }
    // Yard overlays: saturated color block, white rounded inner square and
    // the four token pads (reference Ludo layout, original art).
    const yardOrigins = [(0, 0), (0, 9), (9, 9), (9, 0)];
    for (var pl = 0; pl < 4; pl++) {
      final (r0, c0) = yardOrigins[pl];
      cells.add(
        Positioned(
          left: c0 * cell,
          top: r0 * cell,
          width: cell * 6,
          height: cell * 6,
          child: Container(color: colors[pl]),
        ),
      );
      cells.add(
        Positioned(
          left: (c0 + 1) * cell,
          top: (r0 + 1) * cell,
          width: cell * 4,
          height: cell * 4,
          child: Container(
            decoration: BoxDecoration(
              color: FlatColors.tileWhite,
              borderRadius: BorderRadius.circular(cell * 0.45),
            ),
          ),
        ),
      );
      // Seat name in white on the yard's outer edge (reference layout);
      // only for seats actually in this game.
      if (showNames && pl < playerCount) {
        cells.add(
          Positioned(
            left: c0 * cell,
            top: (pl <= 1 ? r0 + 0.08 : r0 + 5.05) * cell,
            width: cell * 6,
            height: cell * 0.9,
            child: Center(
              child: Text(
                seatLabel(pl),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                style:
                    flatCairo(
                      fontSize: cell * 0.52,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ).copyWith(
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 3,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
              ),
            ),
          ),
        );
      }
      for (final (sr, sc) in yardSpots[pl]) {
        cells.add(
          Positioned(
            left: (sc + 0.12) * cell,
            top: (sr + 0.12) * cell,
            width: cell * 0.76,
            height: cell * 0.76,
            child: Container(
              decoration: BoxDecoration(
                color: colors[pl].withValues(alpha: 0.22),
                shape: BoxShape.circle,
                border: Border.all(color: colors[pl], width: 2),
              ),
            ),
          ),
        );
      }
    }
    // Center home: four colored triangles meeting in the middle (one per
    // player, pointing at their home column).
    cells.add(
      Positioned(
        left: 6 * cell,
        top: 6 * cell,
        width: cell * 3,
        height: cell * 3,
        child: const CustomPaint(painter: LudoCenterPainter(colors)),
      ),
    );
    return cells;
  }

  List<Widget> _tokens(double cell) {
    final widgets = <Widget>[];
    // Group tokens occupying the same board cell so they fan out.
    final placed = <(int, int), int>{};
    for (var p = 0; p < playerCount && p < tokens.length; p++) {
      for (var t = 0; t < tokens[p].length; t++) {
        final steps = tokens[p][t];
        final (int, int) spot;
        if (steps == LudoGame.yard) {
          spot = yardSpots[p][t];
        } else if (steps >= 51) {
          // Steps 51..55 are the home column; step 56 is the center home
          // cell (57 = finished).
          spot = steps >= 56 ? homeEnd[p] : homeCol[p][steps - 51];
        } else {
          spot = path[LudoGame.absoluteSquare(p, steps)!];
        }
        final inYard = steps == LudoGame.yard;
        final index = inYard ? -1 : (placed[spot] ?? 0);
        if (!inYard) placed[spot] = index + 1;
        final isMovable =
            onTokenTap != null && p == currentPlayer && legal.contains(t);
        widgets.add(
          _tokenWidget(
            cell,
            spot,
            index,
            colors[p],
            isMovable,
            () => onTokenTap?.call(t),
          ),
        );
      }
    }
    return widgets;
  }

  Widget _tokenWidget(
    double cell,
    (int, int) spot,
    int stackIndex,
    Color color,
    bool isMovable,
    VoidCallback onTap,
  ) {
    // Fan stacked tokens into the cell's corners.
    final offsets = [
      const Offset(0.28, 0.28),
      const Offset(0.72, 0.28),
      const Offset(0.28, 0.72),
      const Offset(0.72, 0.72),
    ];
    final o = stackIndex < 0 ? const Offset(0.5, 0.5) : offsets[stackIndex % 4];
    final size = cell * 0.66;
    return Positioned(
      left: (spot.$2 + o.dx) * cell - size / 2,
      top: (spot.$1 + o.dy) * cell - size / 2,
      width: size,
      height: size,
      child: GestureDetector(
        onTap: isMovable ? onTap : null,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 180),
          scale: isMovable ? 1.18 : 1.0,
          child: Container(
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: isMovable ? FlatColors.ink : Colors.white,
                width: isMovable ? 3 : 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.5),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Container(
                width: size * 0.34,
                height: size * 0.34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The four colored home triangles at the board center (left = player 0,
/// top = player 1, right = player 2, bottom = player 3), matching the home
/// column that meets each one. Original flat art of the classic layout.
class LudoCenterPainter extends CustomPainter {
  const LudoCenterPainter(this.colors);

  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final paint = Paint()..style = PaintingStyle.fill;
    final tris = [
      // left triangle (player 0)
      [Offset(0, 0), Offset(0, h), center],
      // top triangle (player 1)
      [Offset(0, 0), Offset(w, 0), center],
      // right triangle (player 2)
      [Offset(w, 0), Offset(w, h), center],
      // bottom triangle (player 3)
      [Offset(0, h), Offset(w, h), center],
    ];
    for (var i = 0; i < 4; i++) {
      paint.color = colors[i];
      final path = Path()
        ..moveTo(tris[i][0].dx, tris[i][0].dy)
        ..lineTo(tris[i][1].dx, tris[i][1].dy)
        ..lineTo(tris[i][2].dx, tris[i][2].dy)
        ..close();
      canvas.drawPath(path, paint);
    }
    // Thin white separators between the triangles.
    final line = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset.zero, Offset(w, h), line);
    canvas.drawLine(Offset(0, h), Offset(w, 0), line);
  }

  @override
  bool shouldRepaint(LudoCenterPainter oldDelegate) => false;
}
