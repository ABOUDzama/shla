import 'package:flutter/material.dart';

import '../games/offline/domino_logic.dart';
import '../theme/flat_theme.dart';

/// One domino stone drawn from pips: two halves split by a hairline, an
/// outline that says whether the stone can be played, and an accent ring for
/// the stone picked for a side. Shared by the offline board, the Bluetooth
/// game and the online room so all three look like the same game.
class DominoTileView extends StatelessWidget {
  const DominoTileView({
    super.key,
    required this.tile,
    this.width = 62,
    this.height = 31,
    this.playable = false,
    this.selected = false,
    this.end = false,
  });

  final DominoTile tile;
  final double width;
  final double height;
  final bool playable;
  final bool selected;
  final bool end;

  @override
  Widget build(BuildContext context) {
    final border = selected
        ? const Color(0xFFFFC233)
        : end
            ? const Color(0xFF35C99E)
            : playable
                ? FlatColors.ink
                : const Color(0xFFB9A184);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        // Every tile is white with a visible outline: a tile that can't be
        // played used to be cream-on-cream and read as a sliced tile.
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border, width: selected || end ? 2.5 : 1.8),
      ),
      child: Row(
        children: [
          Expanded(
            child: CustomPaint(
              painter: DominoPipsPainter(tile.a),
              child: const SizedBox.expand(),
            ),
          ),
          Container(width: 1.2, color: FlatColors.ink.withValues(alpha: 0.35)),
          Expanded(
            child: CustomPaint(
              painter: DominoPipsPainter(tile.b),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}

class DominoPipsPainter extends CustomPainter {
  DominoPipsPainter(this.value);

  final int value;

  @override
  void paint(Canvas canvas, Size size) {
    if (value <= 0) return;
    final r = size.shortestSide * 0.09;
    final paint = Paint()..color = FlatColors.ink;
    final xs = [size.width * 0.28, size.width * 0.5, size.width * 0.72];
    final ys = [size.height * 0.26, size.height * 0.5, size.height * 0.74];
    final positions = <(int, int)>[];
    switch (value) {
      case 1:
        positions.add((1, 1));
      case 2:
        positions.addAll([(0, 0), (2, 2)]);
      case 3:
        positions.addAll([(0, 0), (1, 1), (2, 2)]);
      case 4:
        positions.addAll([(0, 0), (2, 0), (0, 2), (2, 2)]);
      case 5:
        positions.addAll([(0, 0), (2, 0), (1, 1), (0, 2), (2, 2)]);
      case 6:
        positions.addAll([(0, 0), (2, 0), (0, 1), (2, 1), (0, 2), (2, 2)]);
    }
    for (final (xi, yi) in positions) {
      canvas.drawCircle(Offset(xs[xi], ys[yi]), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant DominoPipsPainter old) => old.value != value;
}
