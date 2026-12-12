import 'dart:math';
import '../games/offline/checkers_logic.dart';
import 'link_engine.dart';

/// الضامة between two phones. Seat 0 is player one (moves first, starts at
/// the bottom of the host's screen). The board is public.
class CheckersLinkEngine implements LinkEngine {
  @override
  String get id => 'checkers';

  List<String> names = [];
  CheckersEngine game = CheckersEngine();
  int wins0 = 0;
  int wins1 = 0;
  bool _counted = false;

  int get turnSeat => game.turn == 1 ? 0 : 1;

  @override
  bool get over => names.isNotEmpty && game.isOver;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    game = CheckersEngine();
    _counted = false;
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.length != 2 || seat < 0 || seat > 1 || over) return false;
    if (a['a'] != 'move' || seat != turnSeat) return false;
    final fr = a['fr'], fc = a['fc'], tr = a['tr'], tc = a['tc'];
    if (fr is! int || fc is! int || tr is! int || tc is! int) return false;
    if (fr < 0 || fr >= 8 || fc < 0 || fc >= 8) return false;
    if (CheckersEngine.ownerOf(game.board[fr][fc]) != game.turn) return false;
    final moves = game.legalMovesFrom(fr, fc);
    for (final m in moves) {
      if (m.toRow == tr && m.toCol == tc) {
        if (!game.apply(m)) return false;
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
    }
    return false;
  }

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'board': [for (final r in game.board) List<int>.of(r)],
    'turn': game.turn,
    'winner': game.winner,
    'moves': game.moves,
    'since': game.movesSinceCapture,
    'cr': game.chainRow,
    'cc': game.chainCol,
    'w0': wins0,
    'w1': wins1,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    game = CheckersEngine();
    final b = v['board'];
    if (b is List) {
      for (var r = 0; r < 8 && r < b.length; r++) {
        final row = asInts(b[r]);
        for (var c = 0; c < 8 && c < row.length; c++) {
          game.board[r][c] = row[c];
        }
      }
    }
    game.turn = v['turn'] is int ? v['turn'] as int : 1;
    game.winner = v['winner'] is int ? v['winner'] as int : null;
    game.moves = v['moves'] is int ? v['moves'] as int : 0;
    game.movesSinceCapture = v['since'] is int ? v['since'] as int : 0;
    game.chainRow = v['cr'] is int ? v['cr'] as int : null;
    game.chainCol = v['cc'] is int ? v['cc'] as int : null;
    wins0 = v['w0'] is int ? v['w0'] as int : 0;
    wins1 = v['w1'] is int ? v['w1'] as int : 0;
  }
}
