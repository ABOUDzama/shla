import 'package:flutter/material.dart';

import '../../theme/flat_theme.dart';
import 'blocade_logic.dart';

/// The بلوكيد board as drawn in the offline game: 9x9 rounded cells on a warm
/// board, goal tints per seat, placed walls in their owner's color, the legal
/// move hints, the last-move trail and the wall preview.
///
/// Shared so the online mode renders the exact same board as the offline one.
class BlocadeBoardPainter extends CustomPainter {
  BlocadeBoardPainter({
    required this.playerCount,
    required this.sideOf,
    required this.pawns,
    required this.placed,
    required this.current,
    required this.colorOf,
    this.legal = const <Cell>[],
    this.preview,
    this.previewOk = true,
    this.previewColor = const Color(0xFF2FB36B),
    this.lastFrom,
    this.lastTo,
  });

  final int playerCount;

  /// Seat -> start side: 'bottom', 'top', 'left', 'right'.
  final String Function(int seat) sideOf;
  final List<Cell> pawns;
  final List<Wall> placed;
  final int current;
  final Color Function(int) colorOf;
  final List<Cell> legal;
  final Wall? preview;
  final bool previewOk;
  final Color previewColor;
  final Cell? lastFrom, lastTo;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / BlocadeGame.size;
    final gap = s * 0.10;
    final r = Radius.circular(s * 0.16);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(s * 0.2)),
      Paint()..color = const Color(0xFFE9DFCB),
    );
    Rect cellRect(int row, int col) =>
        Rect.fromLTWH(col * s + gap / 2, row * s + gap / 2, s - gap, s - gap);

    // Goal tint per seat
    Color? goalTint(int row, int col) {
      for (var i = 0; i < playerCount; i++) {
        final side = sideOf(i);
        // goal side of seat i is the OPPOSITE of its start side
        final bool inGoal = switch (side) {
          'bottom' => row == 0,
          'top' => row == 8,
          'left' => col == 8,
          _ => col == 0,
        };
        if (inGoal) return colorOf(i).withValues(alpha: 0.22);
      }
      return null;
    }

    for (var row = 0; row < 9; row++) {
      for (var col = 0; col < 9; col++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(cellRect(row, col), r),
          Paint()..color = goalTint(row, col) ?? const Color(0xFFFFFBF2),
        );
      }
    }
    // Last move trail
    if (lastFrom != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(cellRect(lastFrom!.r, lastFrom!.c), r),
        Paint()
          ..color = FlatColors.ink.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    // Legal moves
    for (final m in legal) {
      final c = cellRect(m.r, m.c).center;
      canvas.drawCircle(
        c,
        s * 0.2,
        Paint()..color = previewColor.withValues(alpha: 0.85),
      );
      canvas.drawCircle(
        c,
        s * 0.34,
        Paint()
          ..color = previewColor.withValues(alpha: 0.3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    // Walls
    void drawWall(Wall w, Color col, {double alpha = 1}) {
      final t = s * 0.14;
      final Rect rect;
      if (w.horizontal) {
        rect = Rect.fromLTWH(
          w.c * s + gap / 2,
          (w.r + 1) * s - t / 2,
          2 * s - gap,
          t,
        );
      } else {
        rect = Rect.fromLTWH(
          (w.c + 1) * s - t / 2,
          w.r * s + gap / 2,
          t,
          2 * s - gap,
        );
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(t / 2)),
        Paint()..color = col.withValues(alpha: alpha),
      );
    }

    for (final w in placed) {
      drawWall(w, w.owner >= 0 ? colorOf(w.owner) : FlatColors.ink);
    }
    if (preview != null) {
      drawWall(
        preview!,
        previewOk ? const Color(0xFF2FB36B) : const Color(0xFFD93025),
        alpha: 0.85,
      );
    }
    // Pawns
    for (var i = 0; i < playerCount && i < pawns.length; i++) {
      final p = pawns[i];
      final c = cellRect(p.r, p.c).center;
      canvas.drawCircle(
        c + Offset(0, s * 0.03),
        s * 0.33,
        Paint()..color = Colors.black.withValues(alpha: 0.18),
      );
      canvas.drawCircle(c, s * 0.33, Paint()..color = colorOf(i));
      canvas.drawCircle(
        c,
        s * 0.33,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      if (i == current) {
        canvas.drawCircle(
          c,
          s * 0.43,
          Paint()
            ..color = colorOf(i)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant BlocadeBoardPainter old) => true;
}
