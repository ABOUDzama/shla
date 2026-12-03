import 'dart:math';
import 'link_engine.dart';

/// السيجة over a link: the offline rules exactly (3x3, 3 stones each,
/// placement phase then sliding to an adjacent empty cell, three in a line
/// wins, checked after every placement and move). Seat 0 = red (1).
/// No capture and no pass rule exist offline, so none is added here.
class SeegaEngine implements LinkEngine {
  @override
  String get id => 'seega';

  List<String> names = [];
  List<int> board = List.filled(9, 0);
  int current = 1;
  int placed1 = 0, placed2 = 0;
  int? selected;
  int? winnerPlayer;
  bool placement = true;

  @override
  bool get over => winnerPlayer != null;
  int get currentSeat => current - 1;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    board = List.filled(9, 0);
    current = 1;
    placed1 = 0;
    placed2 = 0;
    selected = null;
    winnerPlayer = null;
    placement = true;
  }

  static bool adjacent(int a, int b) {
    final ra = a ~/ 3, ca = a % 3, rb = b ~/ 3, cb = b % 3;
    return (ra == rb && (ca - cb).abs() == 1) || (ca == cb && (ra - rb).abs() == 1);
  }

  /// True when the current player has at least one legal slide (UI hint).
  bool get canMove {
    if (placement) return true;
    for (var i = 0; i < 9; i++) {
      if (board[i] != current) continue;
      for (var j = 0; j < 9; j++) {
        if (board[j] == 0 && adjacent(i, j)) return true;
      }
    }
    return false;
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (over || seat != currentSeat || a['a'] != 'tap') return false;
    final i = a['i'];
    if (i is! int || i < 0 || i > 8) return false;
    if (placement) {
      if (board[i] != 0) return false;
      board[i] = current;
      if (current == 1) {
        placed1++;
      } else {
        placed2++;
      }
      if (placed1 == 3 && placed2 == 3) placement = false;
      _check();
      current = current == 1 ? 2 : 1;
      return true;
    }
    final sel = selected;
    if (sel == null) {
      if (board[i] == current) {
        selected = i;
        return true;
      }
      return false;
    }
    if (adjacent(sel, i) && board[i] == 0) {
      board[i] = current;
      board[sel] = 0;
      selected = null;
      _check();
      current = current == 1 ? 2 : 1;
      return true;
    }
    if (board[i] == current) {
      selected = i;
      return true;
    }
    return false;
  }

  void _check() {
    if (winnerPlayer != null) return;
    const lines = [
      [0, 1, 2], [3, 4, 5], [6, 7, 8],
      [0, 3, 6], [1, 4, 7], [2, 5, 8],
      [0, 4, 8], [2, 4, 6],
    ];
    for (final l in lines) {
      if (board[l[0]] != 0 && board[l[0]] == board[l[1]] && board[l[0]] == board[l[2]]) {
        winnerPlayer = board[l[0]];
        return;
      }
    }
  }

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'board': board,
    'cur': current,
    'p1': placed1,
    'p2': placed2,
    'sel': selected,
    'win': winnerPlayer,
    'pl': placement,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    final b = asInts(v['board']);
    board = b.length == 9 ? b : List.filled(9, 0);
    current = v['cur'] == 2 ? 2 : 1;
    placed1 = v['p1'] is int ? v['p1'] as int : 0;
    placed2 = v['p2'] is int ? v['p2'] as int : 0;
    selected = v['sel'] is int ? v['sel'] as int : null;
    winnerPlayer = v['win'] is int ? v['win'] as int : null;
    placement = v['pl'] != false;
  }
}
