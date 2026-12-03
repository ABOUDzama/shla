import 'dart:math';
import '../games/offline/pass_rule.dart';
import 'link_engine.dart';

/// جوبلت over a link: the offline rules exactly. 3x3, each player has 3
/// small, 3 medium, 3 large pieces to place from their hand (pieces on the
/// board cannot be moved). A bigger piece covers a smaller one. Only the top
/// piece of each stack counts; three of the same colour on top in a line
/// wins. All pieces used with no line = draw. Seat 0 = red (player 1).
class GobbletEngine implements LinkEngine {
  @override
  String get id => 'gobblet';

  List<String> names = [];
  // board[r][c] = stack of piece codes, bottom first. code = player*10 + size(1..3)
  List<List<List<int>>> board = _empty();
  List<List<int>> inventory = [
    [3, 3, 3],
    [3, 3, 3],
  ];
  int current = 1; // 1 red, 2 blue
  int? selected; // size index 0..2 chosen from the hand
  bool over_ = false;
  int? winnerPlayer; // 1 or 2; null with over_ = draw
  int? passedSeat; // seat whose turn was skipped for having no legal move

  static List<List<List<int>>> _empty() =>
      List.generate(3, (_) => List.generate(3, (_) => <int>[]));

  @override
  bool get over => over_;
  int get currentSeat => current - 1;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    board = _empty();
    inventory = [
      [3, 3, 3],
      [3, 3, 3],
    ];
    current = 1;
    selected = null;
    over_ = false;
    winnerPlayer = null;
    passedSeat = null;
  }

  bool canMove(int player) => PassRule.gobbletCanMove(inventory[player - 1], [
    for (final row in board)
      for (final st in row) st.isEmpty ? 0 : st.last % 10,
  ]);

  int? top(int r, int c) => board[r][c].isEmpty ? null : board[r][c].last;

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (over_ || seat != currentSeat) return false;
    switch (a['a']) {
      case 'pick':
        final s = a['s'];
        if (s is! int || s < 0 || s > 2) return false;
        if (inventory[currentSeat][s] <= 0) return false;
        selected = s;
        return true;
      case 'tap':
        final r = a['r'], c = a['c'];
        if (r is! int || c is! int || r < 0 || r > 2 || c < 0 || c > 2)
          return false;
        final sel = selected;
        if (sel == null) return false;
        final t = top(r, c);
        final size = sel + 1;
        if (t != null && size <= t % 10) {
          selected = null; // illegal placement just drops the selection
          return true;
        }
        inventory[currentSeat][sel]--;
        board[r][c].add(current * 10 + size);
        _checkWin();
        passedSeat = null;
        if (!over_) {
          final next = current == 1 ? 2 : 1;
          selected = null;
          if (canMove(next)) {
            current = next;
          } else if (canMove(current)) {
            passedSeat = next - 1; // next player is skipped
          } else {
            _end(null); // nobody can move
          }
        }
        return true;
    }
    return false;
  }

  void _checkWin() {
    int? p(int r, int c) {
      final t = top(r, c);
      return t == null ? null : t ~/ 10;
    }

    bool line(int? a, int? b, int? c) => a != null && a == b && b == c;
    for (var i = 0; i < 3; i++) {
      if (line(p(i, 0), p(i, 1), p(i, 2))) return _end(p(i, 0));
      if (line(p(0, i), p(1, i), p(2, i))) return _end(p(0, i));
    }
    if (line(p(0, 0), p(1, 1), p(2, 2))) return _end(p(0, 0));
    if (line(p(0, 2), p(1, 1), p(2, 0))) return _end(p(0, 2));
    if (inventory.every((h) => h.every((n) => n == 0))) _end(null);
  }

  void _end(int? w) {
    if (over_) return;
    over_ = true;
    winnerPlayer = w;
  }

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'board': [
      for (final row in board) [for (final st in row) List<int>.of(st)],
    ],
    'inv': inventory,
    'cur': current,
    'sel': selected,
    'over': over_,
    'win': winnerPlayer,
    'pass': passedSeat,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    final b = v['board'];
    board = _empty();
    if (b is List && b.length == 3) {
      for (var r = 0; r < 3; r++) {
        final row = b[r];
        if (row is List && row.length == 3) {
          for (var c = 0; c < 3; c++) {
            board[r][c] = asInts(row[c]);
          }
        }
      }
    }
    final inv = v['inv'];
    if (inv is List && inv.length == 2) {
      inventory = [
        for (final h in inv)
          () {
            final l = asInts(h);
            return l.length == 3 ? l : [0, 0, 0];
          }(),
      ];
    }
    current = v['cur'] == 2 ? 2 : 1;
    selected = v['sel'] is int ? v['sel'] as int : null;
    over_ = v['over'] == true;
    winnerPlayer = v['win'] is int ? v['win'] as int : null;
    passedSeat = v['pass'] is int ? v['pass'] as int : null;
  }
}
