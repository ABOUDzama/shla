import 'dart:math';
import '../games/offline/connect4_logic.dart';
import 'link_engine.dart';

/// أربعة في صف between two phones. Seat 0 is player one and moves first.
/// The board is public, so every view is the whole board.
class Connect4LinkEngine implements LinkEngine {
  @override
  String get id => 'connect4';

  List<String> names = [];
  Connect4Engine game = Connect4Engine();
  int wins0 = 0;
  int wins1 = 0;
  bool _counted = false;

  int get turnSeat => game.turn == 1 ? 0 : 1;

  @override
  bool get over => names.isNotEmpty && game.isOver;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    game = Connect4Engine();
    _counted = false;
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.length != 2 || seat < 0 || seat > 1) return false;
    if (a['a'] != 'drop' || over) return false;
    if (seat != turnSeat) return false;
    final col = a['col'];
    if (col is! int) return false;
    final row = game.drop(col);
    if (row < 0) return false;
    if (game.winner != null && !_counted) {
      _counted = true;
      if (game.winner == 1) {
        wins0++;
      } else {
        wins1++;
      }
    }
    return true;
  }

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'board': [for (final r in game.board) List<int>.of(r)],
    'turn': game.turn,
    'winner': game.winner,
    'line': [for (final (r, c) in game.winningLine) [r, c]],
    'draw': game.isDraw,
    'w0': wins0,
    'w1': wins1,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    final b = v['board'];
    game = Connect4Engine();
    if (b is List) {
      for (var r = 0; r < Connect4Engine.rows && r < b.length; r++) {
        final row = asInts(b[r]);
        for (var c = 0; c < Connect4Engine.columns && c < row.length; c++) {
          game.board[r][c] = row[c];
        }
      }
    }
    game.turn = v['turn'] is int ? v['turn'] as int : 1;
    game.winner = v['winner'] is int ? v['winner'] as int : null;
    game.winningLine = [
      if (v['line'] is List)
        for (final p in v['line'] as List)
          if (p is List && p.length == 2 && p[0] is int && p[1] is int)
            (p[0] as int, p[1] as int),
    ];
    wins0 = v['w0'] is int ? v['w0'] as int : 0;
    wins1 = v['w1'] is int ? v['w1'] as int : 0;
  }
}
