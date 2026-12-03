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

/// The boneyard as a pile of face-down stones at the side of the table. No
/// label: the pile is the draw. It lights up (and can be tapped) only when the
/// phone to move has nothing to play, which is the only time drawing is legal.
class DominoPile extends StatelessWidget {
  const DominoPile({
    super.key,
    required this.count,
    this.active = false,
    this.onTap,
    this.size = 30,
  });

  final int count;
  final bool active;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final w = size * 1.9;
    final h = size;
    Widget back(double dx, double dy) => Positioned(
          left: dx,
          top: dy,
          child: Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
              color: const Color(0xFFF3E3C8),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFB99A72), width: 1.4),
            ),
            child: Center(
              child: Container(
                width: h * 0.22,
                height: h * 0.22,
                decoration: const BoxDecoration(
                  color: Color(0xFFB99A72),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        );

    return GestureDetector(
      key: const Key('domino_pile'),
      onTap: active ? onTap : null,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.white.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? const Color(0xFF35C99E) : const Color(0xFFDCC29C),
            width: active ? 2.6 : 1.6,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: w + 8,
              height: h + 8,
              child: Stack(children: [back(0, 0), back(4, 4), back(8, 8)]),
            ),
            const SizedBox(height: 2),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: active
                    ? const Color(0xFF1E9C77)
                    : FlatColors.ink.withValues(alpha: 0.55),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A hand that is not yours, shown the way the reference games show it: a row
/// of face-down stones. The count is the number of stones, so no counter text.
class DominoHiddenHand extends StatelessWidget {
  const DominoHiddenHand({
    super.key,
    required this.count,
    this.name,
    this.active = false,
    this.tileWidth = 20,
  });

  final int count;
  final String? name;
  final bool active;
  final double tileWidth;

  @override
  Widget build(BuildContext context) {
    final w = tileWidth;
    final h = w * 1.9;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: active ? const Color(0xFFEFE7FF) : Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active ? const Color(0xFF6C5CE7) : const Color(0xFFDCC29C),
          width: active ? 2.2 : 1.4,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < count; i++)
                Container(
                  width: w,
                  height: h,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3E3C8),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                        color: const Color(0xFFB99A72), width: 1.2),
                  ),
                  child: Center(
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(
                        color: Color(0xFFB99A72),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (name != null) ...[
            const SizedBox(height: 2),
            Text(
              name!,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: active ? const Color(0xFF6C5CE7) : const Color(0xFF6B5B7A),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The chain on the table. Stones keep one size and the chain turns at the
/// table edge into a new row: the next row runs the other way and starts from
/// the edge the previous row ended on, like stones laid on a real table.
class DominoChain extends StatelessWidget {
  const DominoChain({
    super.key,
    required this.chain,
    this.tileWidth = 54,
    this.gap = 3,
  });

  final List<DominoTile> chain;
  final double tileWidth;
  final double gap;

  @override
  Widget build(BuildContext context) {
    if (chain.isEmpty) return const SizedBox.shrink();
    final h = tileWidth / 2;
    return LayoutBuilder(builder: (context, c) {
      final perRow =
          ((c.maxWidth - gap) / (tileWidth + gap)).floor().clamp(2, 12);
      final rows = <List<int>>[];
      for (var i = 0; i < chain.length; i += perRow) {
        rows.add([for (var j = i; j < i + perRow && j < chain.length; j++) j]);
      }
      return SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var r = 0; r < rows.length; r++)
              Padding(
                padding: EdgeInsets.only(top: r == 0 ? 0 : gap),
                child: SizedBox(
                  width: c.maxWidth,
                  child: Row(
                    // A row that turns back starts at the edge the previous
                    // row finished on, so the chain reads as one line.
                    mainAxisAlignment: r.isEven
                        ? MainAxisAlignment.start
                        : MainAxisAlignment.end,
                    children: [
                      for (final idx in (r.isEven
                          ? rows[r]
                          : rows[r].reversed.toList()))
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: gap / 2),
                          child: DominoTileView(
                            tile: chain[idx],
                            width: tileWidth,
                            height: h,
                            end: idx == 0 || idx == chain.length - 1,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }
}
