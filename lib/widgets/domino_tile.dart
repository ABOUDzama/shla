import 'dart:math';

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
    this.vertical = false,
  });

  final DominoTile tile;
  final double width;
  final double height;
  final bool playable;
  final bool selected;
  final bool end;

  /// Stand the stone upright (hand tiles). Width/height stay the long and
  /// short side of the horizontal stone; the footprint is swapped.
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final glow = selected
        ? const Color(0xFFFFC233)
        : end
        ? const Color(0xFF35C99E)
        : playable
        ? const Color(0xFFFF8A3D)
        : null;
    final r = BorderRadius.circular(height * 0.2);
    final body = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: r,
        // A thick lower edge plus a soft shadow gives the stone depth.
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFB9A184),
            offset: Offset(0, height * 0.1),
            blurRadius: 0,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            offset: Offset(0, height * 0.16),
            blurRadius: height * 0.18,
          ),
          if (glow != null)
            BoxShadow(
              color: glow.withValues(alpha: 0.85),
              blurRadius: height * 0.22,
              spreadRadius: height * 0.06,
            ),
        ],
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFFBF6EA), Color(0xFFE9DFCB)],
          stops: [0, 0.55, 1],
        ),
        border: Border.all(
          color: glow ?? const Color(0xFF8C7A60),
          width: glow != null ? 2.4 : 1.2,
        ),
      ),
      child: Row(
        // The first number is always the left half; an RTL screen must not
        // swap the halves or the chain stops matching.
        textDirection: TextDirection.ltr,
        children: [
          Expanded(
            child: CustomPaint(
              painter: DominoPipsPainter(tile.a),
              child: const SizedBox.expand(),
            ),
          ),
          Container(
            width: 2,
            margin: EdgeInsets.symmetric(vertical: height * 0.14),
            decoration: BoxDecoration(
              color: FlatColors.ink.withValues(alpha: 0.45),
              boxShadow: const [
                BoxShadow(color: Colors.white, offset: Offset(1, 0)),
              ],
            ),
          ),
          Expanded(
            child: CustomPaint(
              painter: DominoPipsPainter(tile.b),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
    final padded = Padding(
      padding: EdgeInsets.only(bottom: height * 0.12),
      child: body,
    );
    if (!vertical) return padded;
    return RotatedBox(quarterTurns: 1, child: padded);
  }
}

class DominoPipsPainter extends CustomPainter {
  DominoPipsPainter(this.value);

  final int value;

  @override
  void paint(Canvas canvas, Size size) {
    if (value <= 0) return;
    final r = size.shortestSide * 0.1;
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
      final c = Offset(xs[xi], ys[yi]);
      canvas.drawCircle(c, r * 1.12, paint);
      canvas.drawCircle(
        c.translate(-r * 0.3, -r * 0.3),
        r * 0.28,
        Paint()..color = Colors.white.withValues(alpha: 0.35),
      );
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
        color: active
            ? const Color(0xFFEFE7FF)
            : Colors.white.withValues(alpha: 0.75),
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
                      color: const Color(0xFFB99A72),
                      width: 1.2,
                    ),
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
                color: active
                    ? const Color(0xFF6C5CE7)
                    : const Color(0xFF6B5B7A),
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
    this.onLeft,
    this.onRight,
  });

  final List<DominoTile> chain;
  final double tileWidth;
  final double gap;

  /// When set, a tappable drop zone is drawn at that end of the chain.
  final VoidCallback? onLeft;
  final VoidCallback? onRight;

  @override
  Widget build(BuildContext context) {
    if (chain.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, c) {
        final maxW = c.maxWidth.isFinite ? c.maxWidth : 360.0;
        final maxH = c.maxHeight.isFinite ? c.maxHeight : 360.0;
        // The biggest stone size at which the whole chain fits the table.
        final w = dominoFitWidth(
          chain,
          maxW: maxW,
          maxH: maxH,
          start: tileWidth,
          gap: gap,
        );
        final h = w / 2;
        // Layout in a virtual field the size of the table; if the chain still
        // spills over, the whole picture is scaled down to fit.
        final fieldW = maxW - 2 * _kChainPad;
        final fieldH = maxH;
        final layout = layoutDominoChain(
          chain,
          w: w,
          gap: gap,
          fieldW: fieldW,
          fieldH: fieldH,
        );
        final placed = layout.placed;
        final rEnd = layout.rightEnd;
        final lEnd = layout.leftEnd;

        var minX = double.infinity, minY = double.infinity;
        var maxX = -double.infinity, maxY = -double.infinity;
        Rect rectOf(DominoPlacement p) => Rect.fromCenter(
          center: p.center,
          width: p.horizontal ? (p.dbl ? h : w) : (p.dbl ? w : h),
          height: p.horizontal ? (p.dbl ? w : h) : (p.dbl ? h : w),
        );
        for (final p in placed) {
          final r = rectOf(p);
          minX = r.left < minX ? r.left : minX;
          minY = r.top < minY ? r.top : minY;
          maxX = r.right > maxX ? r.right : maxX;
          maxY = r.bottom > maxY ? r.bottom : maxY;
        }
        const pad = _kChainPad;
        minX -= pad;
        minY -= pad;
        maxX += pad;
        maxY += pad;
        final bw = maxX - minX;
        final bh = maxY - minY;
        Widget zone(Offset at, VoidCallback? tap, Key key) {
          if (tap == null) return const SizedBox.shrink();
          return Positioned(
            left: at.dx - minX - h / 2 - 4,
            top: at.dy - minY - w / 4 - 4,
            child: GestureDetector(
              key: key,
              onTap: tap,
              child: Container(
                width: h + 8,
                height: w / 2 + 8,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFC233).withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFFFFC233),
                    width: 2.4,
                  ),
                ),
                child: const Icon(
                  Icons.add_rounded,
                  color: Color(0xFFB07A00),
                  size: 22,
                ),
              ),
            ),
          );
        }

        final leftZone = lEnd + const Offset(0, 0);
        final rightZone = rEnd;
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: bw,
            height: bh,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final p in placed)
                  Positioned(
                    left: rectOf(p).left - minX,
                    top: rectOf(p).top - minY,
                    width: rectOf(p).width,
                    height: rectOf(p).height,
                    child: Center(
                      child: RotatedBox(
                        quarterTurns: p.turns,
                        child: DominoTileView(
                          tile: chain[p.index],
                          width: w,
                          height: h,
                          end: p.index == 0 || p.index == chain.length - 1,
                        ),
                      ),
                    ),
                  ),
                zone(leftZone, onLeft, const Key('domino_drop_left')),
                zone(rightZone, onRight, const Key('domino_drop_right')),
              ],
            ),
          ),
        );
      },
    );
  }
}

const double _kChainPad = 6;

/// Size of the box that holds every stone of the laid-out chain.
Size dominoBounds(DominoLayout l, double w) {
  final h = w / 2;
  var minX = double.infinity, minY = double.infinity;
  var maxX = -double.infinity, maxY = -double.infinity;
  for (final p in l.placed) {
    final cw = p.horizontal ? (p.dbl ? h : w) : (p.dbl ? w : h);
    final ch = p.horizontal ? (p.dbl ? w : h) : (p.dbl ? h : w);
    minX = min(minX, p.center.dx - cw / 2);
    maxX = max(maxX, p.center.dx + cw / 2);
    minY = min(minY, p.center.dy - ch / 2);
    maxY = max(maxY, p.center.dy + ch / 2);
  }
  return Size(maxX - minX + 2 * _kChainPad, maxY - minY + 2 * _kChainPad);
}

/// Largest stone width (from [start] down) at which the chain fits in a
/// table of [maxW] x [maxH]. A full 28-stone chain still fits, just smaller.
double dominoFitWidth(
  List<DominoTile> chain, {
  required double maxW,
  required double maxH,
  required double start,
  required double gap,
}) {
  for (var w = start; w >= 24; w -= 2) {
    final l = layoutDominoChain(
      chain,
      w: w,
      gap: gap,
      fieldW: maxW - 2 * _kChainPad,
      fieldH: maxH,
    );
    final b = dominoBounds(l, w);
    if (b.width <= maxW && b.height <= maxH) return w;
  }
  return 24;
}

class DominoLayout {
  DominoLayout(this.placed, this.leftEnd, this.rightEnd);
  final List<DominoPlacement> placed;
  final Offset leftEnd;
  final Offset rightEnd;
}

/// Where each stone of [chain] sits on the table: from the centre both ways,
/// turning at the table edge. Pure geometry, so tests can check it.
DominoLayout layoutDominoChain(
  List<DominoTile> chain, {
  required double w,
  required double gap,
  required double fieldW,
  required double fieldH,
}) {
  final h = w / 2;
  final placed = <DominoPlacement>[];
  const dirs = [Offset(1, 0), Offset(0, 1), Offset(-1, 0), Offset(0, -1)];
  final mid = (chain.length / 2).ceil();

  // arm: indices in travel order, first direction, turn direction (+1
  // clockwise for the right arm, +1 for the left arm too: it goes
  // left, then up, then right).
  Offset walk(List<int> idxs, int d0, bool rightArm, Offset start) {
    var d = d0;
    var hDir = d0;
    var cursor = start;
    var vertRun = 0;
    var prevDbl = false;
    const margin = 4.0;
    for (final i in idxs) {
      final t = chain[i];
      final dbl = t.a == t.b;
      final len = dbl ? h : w;
      var v = dirs[d];
      var isH = v.dx != 0;
      final probe = cursor + v * (len / 2);
      final leaves =
          isH &&
          (probe.dx + len / 2 > fieldW - margin || probe.dx - len / 2 < margin);
      if (leaves || (!isH && vertRun >= 2)) {
        final old = v;
        if (isH) {
          hDir = d;
          d = rightArm ? 1 : 3;
        } else {
          d = (hDir + 2) % 4;
        }
        v = dirs[d];
        isH = v.dx != 0;
        cursor =
            cursor -
            old * (gap + h / 2) +
            v * ((prevDbl ? w / 2 : h / 2) + gap);
        vertRun = 0;
      }
      final center = cursor + v * (len / 2);
      final aSide = rightArm ? (d + 2) % 4 : d;
      const turnsFor = {2: 0, 3: 1, 0: 2, 1: 3};
      var turns = turnsFor[aSide]!;
      if (dbl) turns = isH ? 1 : 0;
      placed.add(DominoPlacement(i, center, turns, isH, dbl));
      cursor = cursor + v * (len + gap);
      vertRun = isH ? 0 : vertRun + 1;
      prevDbl = dbl;
    }
    return cursor;
  }

  final centerPt = Offset(fieldW / 2, fieldH / 2);
  // Right arm starts at the middle of the chain going right; the left
  // arm starts at the same spot going left.
  final rightIdx = [for (var i = mid; i < chain.length; i++) i];
  final leftIdx = [for (var i = mid - 1; i >= 0; i--) i];
  // The first stone of the right arm starts at the centre line.
  final rEnd = walk(rightIdx, 0, true, centerPt + Offset(gap / 2, 0));
  final lEnd = walk(leftIdx, 2, false, centerPt - Offset(gap / 2, 0));

  return DominoLayout(placed, lEnd, rEnd);
}

class DominoPlacement {
  DominoPlacement(
    this.index,
    this.center,
    this.turns,
    this.horizontal,
    this.dbl,
  );
  final int index;
  final Offset center;

  /// Quarter turns of the stone: 0 = first half on the left, 1 = on top,
  /// 2 = on the right, 3 = at the bottom.
  final int turns;
  final bool horizontal;
  final bool dbl;
}
