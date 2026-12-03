/// "No legal move: the turn passes" rule for جوبلت and السيجة. One copy,
/// used by the offline screens and the Bluetooth engines so they never
/// diverge. If neither player can move the game is a draw.
class PassRule {
  /// Gobblet: [hand] = pieces left per size (small, medium, large);
  /// [topSizes] = size (1..3) of the top piece of each of the 9 cells, or 0
  /// for an empty cell. A piece may go on an empty cell or on a smaller top.
  static bool gobbletCanMove(List<int> hand, List<int> topSizes) {
    for (var s = 0; s < 3; s++) {
      if (hand[s] <= 0) continue;
      for (final t in topSizes) {
        if (t == 0 || s + 1 > t) return true;
      }
    }
    return false;
  }

  /// Seega: in the placement phase an empty cell always exists. When
  /// sliding, [player] needs one of their stones next to an empty cell.
  static bool seegaCanMove(List<int> board, int player, bool placement) {
    if (placement) return board.contains(0);
    for (var i = 0; i < 9; i++) {
      if (board[i] != player) continue;
      for (var j = 0; j < 9; j++) {
        if (board[j] != 0) continue;
        final ra = i ~/ 3, ca = i % 3, rb = j ~/ 3, cb = j % 3;
        if ((ra == rb && (ca - cb).abs() == 1) ||
            (ca == cb && (ra - rb).abs() == 1)) {
          return true;
        }
      }
    }
    return false;
  }

  static const String notice = 'مفيش حركة متاحة، الدور عدّى';
  static const String drawNotice = 'محدش عنده حركة: تعادل';
}
