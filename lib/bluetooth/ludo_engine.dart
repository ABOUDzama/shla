import 'dart:math';
import '../games/offline/ludo_logic.dart';
import 'link_engine.dart';

/// لودو over a link. Wraps the offline [LudoGame] state machine unchanged, so
/// every rule (6 to leave the yard, extra roll on 6, third six forfeits,
/// captures, blocks, safe squares, exact finish) is the offline rule.
/// Two phones = two players (seats 0 and 1), same as offline 2-player Ludo.
/// The host rolls the dice, so a guest cannot fake a roll.
class LudoEngine implements LinkEngine {
  @override
  String get id => 'ludo';

  List<String> names = [];
  LudoGame game = LudoGame(playerCount: 2);

  /// Last roll, for the dice UI (a forfeit or no-move roll clears
  /// [LudoGame.dice] at once, so the UI needs its own copy).
  int lastRoll = 0;
  int lastRollSeat = 0;
  int rollSeq = 0;

  @override
  bool get over => game.isOver;
  int get current => game.currentPlayer;
  int? get winner => game.winner;
  int? get dice => game.dice;
  List<int> legalMoves() => game.legalMoves();

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    game = LudoGame(playerCount: 2, random: rng);
    lastRoll = 0;
    lastRollSeat = 0;
    rollSeq = 0;
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (game.isOver || seat != game.currentPlayer) return false;
    switch (a['a']) {
      case 'roll':
        if (game.dice != null) return false;
        final v = game.rollDice();
        lastRoll = v;
        lastRollSeat = seat;
        rollSeq++;
        return true;
      case 'move':
        final t = a['t'];
        if (t is! int || game.dice == null) return false;
        if (!game.legalMoves().contains(t)) return false;
        game.moveToken(t);
        return true;
    }
    return false;
  }

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'tokens': game.tokens,
    'cur': game.currentPlayer,
    'dice': game.dice,
    'win': game.winner,
    'last': lastRoll,
    'lastSeat': lastRollSeat,
    'seq': rollSeq,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    final t = v['tokens'];
    if (t is List && t.length == 2) {
      for (var p = 0; p < 2; p++) {
        final row = asInts(t[p]);
        if (row.length == 4) {
          for (var i = 0; i < 4; i++) {
            final s = row[i];
            game.tokens[p][i] = (s >= -1 && s <= LudoGame.finished) ? s : -1;
          }
        }
      }
    }
    game.currentPlayer = v['cur'] == 1 ? 1 : 0;
    game.dice = v['dice'] is int ? v['dice'] as int : null;
    game.winner = v['win'] is int ? v['win'] as int : null;
    lastRoll = v['last'] is int ? v['last'] as int : 0;
    lastRollSeat = v['lastSeat'] == 1 ? 1 : 0;
    rollSeq = v['seq'] is int ? v['seq'] as int : 0;
  }
}
