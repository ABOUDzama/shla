/// أربعة في صف (Connect Four) rules, pure and testable.
///
/// Seven columns, six rows. Players drop a disc into a column and it falls to
/// the lowest free cell. First player to line up four discs — across, down or
/// on either diagonal — wins. A full board with no line is a draw.
class Connect4Engine {
  Connect4Engine();

  static const int columns = 7;
  static const int rows = 6;

  /// board[row][col]; 0 = empty, 1 = player one, 2 = player two.
  /// Row 0 is the bottom row, so a disc always falls to the lowest index.
  final List<List<int>> board = List.generate(
    rows,
    (_) => List<int>.filled(columns, 0),
  );

  int turn = 1;
  int? winner;
  List<(int, int)> winningLine = const [];

  bool get isDraw =>
      winner == null && board.every((r) => r.every((c) => c != 0));

  bool get isOver => winner != null || isDraw;

  bool canDrop(int col) =>
      col >= 0 && col < columns && board[rows - 1][col] == 0;

  /// Lowest free row in a column, or -1 when the column is full.
  int landingRow(int col) {
    if (col < 0 || col >= columns) return -1;
    for (var r = 0; r < rows; r++) {
      if (board[r][col] == 0) return r;
    }
    return -1;
  }

  /// Drops a disc for the player whose turn it is. Returns the row it landed
  /// in, or -1 when the move was not allowed.
  int drop(int col) {
    if (isOver) return -1;
    final row = landingRow(col);
    if (row < 0) return -1;
    board[row][col] = turn;
    _checkWinner(row, col);
    if (winner == null) turn = turn == 1 ? 2 : 1;
    return row;
  }

  void _checkWinner(int row, int col) {
    const directions = [(0, 1), (1, 0), (1, 1), (1, -1)];
    final player = board[row][col];
    for (final (dr, dc) in directions) {
      final line = <(int, int)>[(row, col)];
      for (final sign in [1, -1]) {
        var r = row + dr * sign;
        var c = col + dc * sign;
        while (r >= 0 &&
            r < rows &&
            c >= 0 &&
            c < columns &&
            board[r][c] == player) {
          line.add((r, c));
          r += dr * sign;
          c += dc * sign;
        }
      }
      if (line.length >= 4) {
        winner = player;
        winningLine = line;
        return;
      }
    }
  }

  void reset() {
    for (final r in board) {
      r.fillRange(0, columns, 0);
    }
    turn = 1;
    winner = null;
    winningLine = const [];
  }
}
