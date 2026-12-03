/// الضامة (Egyptian draughts) rules, pure and testable.
///
/// 8x8 board, twelve pieces each on the dark squares. A man steps one square
/// diagonally forward; a man captures by jumping an enemy piece to the empty
/// square beyond, forwards or backwards, and keeps jumping while it can.
/// Reaching the far row crowns the piece a king (بنت), which steps and jumps
/// one square in any diagonal direction. Capturing is compulsory, and a jump
/// that can continue must continue. A player with no pieces or no legal move
/// loses; sixty moves without a capture is a draw.
library;

class CheckersMove {
  const CheckersMove({
    required this.fromRow,
    required this.fromCol,
    required this.toRow,
    required this.toCol,
    this.capturedRow = -1,
    this.capturedCol = -1,
  });

  final int fromRow;
  final int fromCol;
  final int toRow;
  final int toCol;
  final int capturedRow;
  final int capturedCol;

  bool get isCapture => capturedRow >= 0;

  @override
  String toString() => '($fromRow,$fromCol)->($toRow,$toCol)';
}

class CheckersEngine {
  CheckersEngine() {
    reset();
  }

  static const int size = 8;

  /// board[row][col]: 0 empty, 1 player one man, 2 player one king,
  /// -1 player two man, -2 player two king. Row 0 is the top of the board.
  final List<List<int>> board = List.generate(
    size,
    (_) => List<int>.filled(size, 0),
  );

  int turn = 1;
  int? winner;
  int movesSinceCapture = 0;
  int moves = 0;

  /// When a jump can continue, the piece that must jump again.
  int? chainRow;
  int? chainCol;

  bool get isDraw => winner == null && movesSinceCapture >= 60;
  bool get isOver => winner != null || isDraw;
  bool get inChain => chainRow != null;

  static int ownerOf(int piece) => piece > 0 ? 1 : (piece < 0 ? 2 : 0);
  static bool isKing(int piece) => piece.abs() == 2;

  void reset() {
    for (final row in board) {
      row.fillRange(0, size, 0);
    }
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < size; c++) {
        if ((r + c).isOdd) board[r][c] = -1;
      }
    }
    for (var r = 5; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if ((r + c).isOdd) board[r][c] = 1;
      }
    }
    turn = 1;
    winner = null;
    movesSinceCapture = 0;
    moves = 0;
    chainRow = null;
    chainCol = null;
  }

  int countOf(int player) {
    var n = 0;
    for (final row in board) {
      for (final piece in row) {
        if (ownerOf(piece) == player) n++;
      }
    }
    return n;
  }

  static bool _inside(int r, int c) => r >= 0 && r < size && c >= 0 && c < size;

  static const List<(int, int)> _diagonals = [
    (-1, -1),
    (-1, 1),
    (1, -1),
    (1, 1),
  ];

  /// Every jump this piece can make right now.
  List<CheckersMove> capturesFrom(int r, int c) {
    final piece = board[r][c];
    if (piece == 0) return const [];
    final me = ownerOf(piece);
    final out = <CheckersMove>[];
    for (final (dr, dc) in _diagonals) {
      final midRow = r + dr;
      final midCol = c + dc;
      final toRow = r + dr * 2;
      final toCol = c + dc * 2;
      if (!_inside(toRow, toCol)) continue;
      final victim = board[midRow][midCol];
      if (victim == 0 || ownerOf(victim) == me) continue;
      if (board[toRow][toCol] != 0) continue;
      out.add(
        CheckersMove(
          fromRow: r,
          fromCol: c,
          toRow: toRow,
          toCol: toCol,
          capturedRow: midRow,
          capturedCol: midCol,
        ),
      );
    }
    return out;
  }

  /// Quiet one-square steps: forward only for a man, any diagonal for a king.
  List<CheckersMove> stepsFrom(int r, int c) {
    final piece = board[r][c];
    if (piece == 0) return const [];
    final me = ownerOf(piece);
    final out = <CheckersMove>[];
    for (final (dr, dc) in _diagonals) {
      if (!isKing(piece) && me == 1 && dr != -1)
        continue; // player one moves up
      if (!isKing(piece) && me == 2 && dr != 1)
        continue; // player two moves down
      final toRow = r + dr;
      final toCol = c + dc;
      if (!_inside(toRow, toCol)) continue;
      if (board[toRow][toCol] != 0) continue;
      out.add(CheckersMove(fromRow: r, fromCol: c, toRow: toRow, toCol: toCol));
    }
    return out;
  }

  bool hasCapture(int player) {
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (ownerOf(board[r][c]) != player) continue;
        if (capturesFrom(r, c).isNotEmpty) return true;
      }
    }
    return false;
  }

  /// Legal destinations for the piece at (r, c) for the player to move.
  List<CheckersMove> legalMovesFrom(int r, int c) {
    if (isOver) return const [];
    if (!_inside(r, c)) return const [];
    if (ownerOf(board[r][c]) != turn) return const [];
    if (inChain && (r != chainRow || c != chainCol)) return const [];
    final jumps = capturesFrom(r, c);
    if (jumps.isNotEmpty) return jumps;
    if (inChain) return const []; // a jump that can continue must continue
    if (hasCapture(turn)) return const []; // capturing is compulsory
    return stepsFrom(r, c);
  }

  List<CheckersMove> allLegalMoves() {
    final out = <CheckersMove>[];
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (ownerOf(board[r][c]) != turn) continue;
        out.addAll(legalMovesFrom(r, c));
      }
    }
    return out;
  }

  bool canMove(int r, int c) => legalMovesFrom(r, c).isNotEmpty;

  /// Plays a move. Returns false when the move is not legal.
  bool apply(CheckersMove move) {
    final legal = legalMovesFrom(move.fromRow, move.fromCol);
    final ok = legal.any((m) => m.toRow == move.toRow && m.toCol == move.toCol);
    if (!ok) return false;

    var piece = board[move.fromRow][move.fromCol];
    board[move.fromRow][move.fromCol] = 0;
    if (move.isCapture) {
      board[move.capturedRow][move.capturedCol] = 0;
      movesSinceCapture = 0;
    } else {
      movesSinceCapture++;
    }
    // Crown a man that lands on the far row.
    if (piece == 1 && move.toRow == 0) piece = 2;
    if (piece == -1 && move.toRow == size - 1) piece = -2;
    board[move.toRow][move.toCol] = piece;
    moves++;

    if (move.isCapture && capturesFrom(move.toRow, move.toCol).isNotEmpty) {
      chainRow = move.toRow;
      chainCol = move.toCol;
      return true;
    }
    chainRow = null;
    chainCol = null;
    _endTurn();
    return true;
  }

  void _endTurn() {
    turn = turn == 1 ? 2 : 1;
    if (countOf(turn) == 0 || allLegalMoves().isEmpty) {
      winner = turn == 1 ? 2 : 1;
    }
  }
}
