import 'dart:math';

import '../offline/domino_logic.dart';
import '../../bluetooth/link_engine.dart';

/// دومينو over a link or an online room: the offline rules exactly (see
/// [DominoEngine]), host-authoritative, with each seat seeing only its own
/// hand. Two seats play one against one with a stock; four seats play two
/// teams of two (seats 1+3 against 2+4, partners opposite) with no stock.
///
/// Seats here are 0-based like every [LinkEngine] (seat 0 = host); the
/// underlying [DominoEngine] counts seats from 1.
class DominoLinkEngine implements LinkEngine {
  DominoLinkEngine({this.players = 2});

  /// 2 or 4.
  int players;

  @override
  String get id => 'domino';

  List<String> names = [];
  DominoEngine game = DominoEngine();

  /// Seat this instance renders for (guests learn it from the view).
  int viewSeat = 0;

  /// Running team scores (four players) across rounds.
  List<int> teamScore = [0, 0];
  bool _scored = false;

  /// Seat that has just been skipped for having no move (shown as a note).
  int? passedSeat;

  @override
  bool get over => game.isOver;

  int get turnSeat => game.turn - 1;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    _mirror = false;
    players = n.length >= 4 ? 4 : 2;
    game = DominoEngine(players: players)..deal(seed: rng.nextInt(1 << 30) + 1);
    teamScore = [0, 0];
    _scored = false;
    passedSeat = null;
    _autoPass();
  }

  /// Players with no move and nothing to draw are skipped, so the table never
  /// waits for a tap that cannot help.
  void _autoPass() {
    passedSeat = null;
    var guard = 0;
    while (!game.isOver && guard++ < 8) {
      final seat = game.turn;
      if (game.hasPlay(seat) || game.stock.isNotEmpty) break;
      if (game.isBlocked) {
        game.pass(); // settles the blocked table
        break;
      }
      passedSeat = seat - 1;
      game.pass();
    }
    if (game.isOver && !_scored && players == 4) {
      final t = game.winnerTeam;
      if (t != null) teamScore[t] += game.roundPoints;
      _scored = true;
    }
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (game.isOver || seat != turnSeat) return false;
    switch (a['a']) {
      case 'play':
        final t = a['t'];
        final s = a['s'];
        if (t is! List || t.length != 2 || t[0] is! int || t[1] is! int) {
          return false;
        }
        final side = s == 'l' ? DominoSide.left : DominoSide.right;
        if (!game.play(DominoTile(t[0] as int, t[1] as int), side)) {
          return false;
        }
        _autoPass();
        return true;
      case 'draw':
        if (game.hasPlay(game.turn)) return false;
        return game.drawTile();
      case 'again':
        return false;
    }
    return false;
  }

  /// Host: start the next round, keeping team scores.
  void nextRound(Random rng) {
    game = DominoEngine(players: players)..deal(seed: rng.nextInt(1 << 30) + 1);
    _scored = false;
    passedSeat = null;
    _autoPass();
  }

  List<DominoTile> myHand(int seat) => game.handOf(seat + 1);

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'n': players,
    'seat': seat,
    'hand': [
      for (final t in myHand(seat)) [t.a, t.b],
    ],
    'counts': [for (var s = 1; s <= players; s++) game.handOf(s).length],
    'chain': [
      for (final t in game.chain) [t.a, t.b],
    ],
    'stock': game.stock.length,
    'turn': game.turn - 1,
    'win': game.winner == null ? null : game.winner! - 1,
    'draw': game.draw,
    'pts': game.isOver ? game.roundPoints : 0,
    'score': teamScore,
    'pass': passedSeat,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    players = v['n'] == 4 ? 4 : 2;
    viewSeat = v['seat'] is int ? v['seat'] as int : 0;
    final g = DominoEngine(players: players);
    for (final h in g.hands) {
      h.clear();
    }
    g.stock.clear();
    g.chain.clear();
    final counts = asInts(v['counts']);
    for (var s = 0; s < players; s++) {
      final n = s < counts.length ? counts[s] : 0;
      if (s == viewSeat) {
        final hand = v['hand'];
        if (hand is List) {
          for (final p in hand) {
            final l = asInts(p);
            if (l.length == 2) g.hands[s].add(DominoTile(l[0], l[1]));
          }
        }
      } else {
        // Hidden: only the count is known, shown as blank tiles.
        for (var i = 0; i < n; i++) {
          g.hands[s].add(const DominoTile(-1, -1));
        }
      }
    }
    final chain = v['chain'];
    if (chain is List) {
      for (final p in chain) {
        final l = asInts(p);
        if (l.length == 2) g.chain.add(DominoTile(l[0], l[1]));
      }
    }
    final stock = v['stock'] is int ? v['stock'] as int : 0;
    for (var i = 0; i < stock; i++) {
      g.stock.add(const DominoTile(-1, -1));
    }
    g.turn = (v['turn'] is int ? v['turn'] as int : 0) + 1;
    g.winner = v['win'] is int ? (v['win'] as int) + 1 : null;
    g.draw = v['draw'] == true;
    game = g;
    final sc = asInts(v['score']);
    teamScore = sc.length == 2 ? sc : [0, 0];
    passedSeat = v['pass'] is int ? v['pass'] as int : null;
    _mirrorPoints = v['pts'] is int ? v['pts'] as int : 0;
    _mirror = true;
  }

  int _mirrorPoints = 0;
  bool _mirror = false;

  /// Points of the finished round (host and guest alike).
  int get roundPoints =>
      game.winner == null ? 0 : (_mirror ? _mirrorPoints : game.roundPoints);
}
