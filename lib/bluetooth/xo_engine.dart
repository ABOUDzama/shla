/// Pure tic-tac-toe rules (same rules as the offline and online XO).
/// Seat 0 = X (host, moves first), seat 1 = O.
class XoEngine {
  List<String> board = List.filled(9, '');
  bool xTurn = true;
  String? winner;
  List<int>? line;

  static const lines = [
    [0, 1, 2],
    [3, 4, 5],
    [6, 7, 8],
    [0, 3, 6],
    [1, 4, 7],
    [2, 5, 8],
    [0, 4, 8],
    [2, 4, 6],
  ];

  bool get isDraw => winner == null && board.every((c) => c != '');
  bool get over => winner != null || isDraw;
  int get turnSeat => xTurn ? 0 : 1;

  /// Applies a move for [seat]. Returns false (and changes nothing) when the
  /// move is illegal: wrong turn, taken cell, out of range, game over.
  bool play(int seat, int index) {
    if (over) return false;
    if (index < 0 || index > 8) return false;
    if (seat != turnSeat) return false;
    if (board[index] != '') return false;
    board[index] = xTurn ? 'X' : 'O';
    xTurn = !xTurn;
    for (final l in lines) {
      if (board[l[0]] != '' &&
          board[l[0]] == board[l[1]] &&
          board[l[0]] == board[l[2]]) {
        winner = board[l[0]];
        line = l;
        break;
      }
    }
    return true;
  }

  void reset() {
    board = List.filled(9, '');
    xTurn = true;
    winner = null;
    line = null;
  }

  Map<String, dynamic> toJson() => {
    'board': board,
    'xTurn': xTurn,
    'winner': winner,
    'line': line,
  };

  void loadJson(Map<String, dynamic> j) {
    final b = j['board'];
    if (b is List && b.length == 9) {
      board = b.map((e) => e == 'X' || e == 'O' ? e as String : '').toList();
    }
    xTurn = j['xTurn'] == true;
    final w = j['winner'];
    winner = (w == 'X' || w == 'O') ? w as String : null;
    final l = j['line'];
    line = l is List ? l.whereType<int>().toList() : null;
  }
}
