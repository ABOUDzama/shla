/// دومينو rules, pure and testable.
///
/// A double-six set (28 tiles). Each player takes seven, fourteen stay in the
/// stock. A tile may be played when one of its numbers matches an open end.
/// When nothing matches, the player draws from the stock and passes if it runs
/// dry. The first empty hand wins; when both players are stuck the lower pip
/// total wins, and equal totals are a draw.
///
/// Four players (two teams of two, partners sit opposite: seats 1+3 against
/// 2+4) use the whole set, seven each, with no stock. Play passes in seat
/// order and a player with no matching tile passes. The first empty hand wins
/// for its team; when nobody can move the team with the lower pip total wins.
library;

class DominoTile {
  const DominoTile(this.a, this.b);

  final int a;
  final int b;

  bool get isDouble => a == b;
  int get pips => a + b;

  DominoTile flipped() => DominoTile(b, a);

  bool matches(int value) => a == value || b == value;

  @override
  String toString() => '[$a|$b]';
}

enum DominoSide { left, right }

class DominoEngine {
  DominoEngine({this.players = 2}) : assert(players == 2 || players == 4) {
    deal();
  }

  /// محفوظ بلا توزيع: بيتملا من [fromJson] بس (استكمال ماتش متوقف).
  DominoEngine.restore(this.players)
    : assert(players == 2 || players == 4);

  /// حالة الماتش كـJSON صغير — للاستكمال.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'p': players,
    's': <List<int>>[
      for (final t in stock) <int>[t.a, t.b],
    ],
    'h': <List<List<int>>>[
      for (final hand in hands)
        <List<int>>[
          for (final t in hand) <int>[t.a, t.b],
        ],
    ],
    'c': <List<int>>[
      for (final t in chain) <int>[t.a, t.b],
    ],
    't': turn,
    'w': winner,
    'd': draw,
  };

  /// بيرجّع null لو الحالة مش مفهومة أو ناقصة.
  static DominoEngine? fromJson(Map<String, dynamic> m) {
    try {
      final count = (m['p'] as num).toInt();
      if (count != 2 && count != 4) return null;
      List<DominoTile> tiles(dynamic raw) {
        final list = raw as List;
        return <DominoTile>[
          for (final t in list)
            DominoTile(
              ((t as List)[0] as num).toInt(),
              (t[1] as num).toInt(),
            ),
        ];
      }

      final engine = DominoEngine.restore(count);
      engine.stock.addAll(tiles(m['s']));
      final rawHands = m['h'] as List;
      if (rawHands.length != 4) return null;
      for (var i = 0; i < 4; i++) {
        engine.hands[i].addAll(tiles(rawHands[i]));
      }
      engine.chain.addAll(tiles(m['c']));
      engine.turn = (m['t'] as num?)?.toInt() ?? 1;
      if (engine.turn < 1 || engine.turn > count) engine.turn = 1;
      engine.winner = (m['w'] as num?)?.toInt();
      engine.draw = (m['d'] as bool?) ?? false;
      return engine;
    } catch (_) {
      return null;
    }
  }

  /// 2 (one against one) or 4 (two teams of two).
  final int players;

  final List<DominoTile> stock = [];
  final List<List<DominoTile>> hands = [[], [], [], []];
  final List<DominoTile> chain = [];

  List<DominoTile> get hand1 => hands[0];
  List<DominoTile> get hand2 => hands[1];

  int turn = 1;
  int? winner; // seat 1..players
  bool draw = false;

  int get leftEnd => chain.isEmpty ? -1 : chain.first.a;
  int get rightEnd => chain.isEmpty ? -1 : chain.last.b;

  List<DominoTile> handOf(int player) => hands[player - 1];

  /// Team index (0 or 1) of a seat. In a two player game every seat is its own
  /// team. In four player games seats 1+3 are team 0 and 2+4 are team 1.
  int teamOf(int seat) => (seat - 1) % 2;

  /// The seat across the table from [seat] (four players), the same seat for
  /// two players.
  int partnerOf(int seat) => players == 4 ? (seat + 1) % 4 + 1 : seat;

  /// Winning team (0 or 1), or null before the round ends or on a draw.
  int? get winnerTeam => winner == null ? null : teamOf(winner!);

  /// Builds the 28 tile set in a fixed order.
  static List<DominoTile> fullSet() {
    final tiles = <DominoTile>[];
    for (var a = 0; a <= 6; a++) {
      for (var b = a; b <= 6; b++) {
        tiles.add(DominoTile(a, b));
      }
    }
    return tiles;
  }

  /// Deals a new round. [seed] makes the shuffle repeatable in tests.
  void deal({int seed = 1, List<DominoTile>? forcedOrder}) {
    stock.clear();
    for (final h in hands) {
      h.clear();
    }
    chain.clear();
    turn = 1;
    winner = null;
    draw = false;
    final tiles = forcedOrder != null
        ? List<DominoTile>.from(forcedOrder)
        : fullSet();
    if (forcedOrder == null) {
      var s = seed;
      for (var i = tiles.length - 1; i > 0; i--) {
        s = (s * 1103515245 + 12345) & 0x7fffffff;
        final j = s % (i + 1);
        final tmp = tiles[i];
        tiles[i] = tiles[j];
        tiles[j] = tmp;
      }
    }
    for (var i = 0; i < 7; i++) {
      for (var seat = 0; seat < players; seat++) {
        hands[seat].add(tiles.removeLast());
      }
    }
    stock.addAll(tiles);
  }

  bool canPlay(DominoTile tile) {
    if (chain.isEmpty) return true;
    return tile.matches(leftEnd) || tile.matches(rightEnd);
  }

  List<DominoSide> sidesFor(DominoTile tile) {
    if (chain.isEmpty) return const [DominoSide.right];
    final sides = <DominoSide>[];
    if (tile.matches(leftEnd)) sides.add(DominoSide.left);
    if (tile.matches(rightEnd)) sides.add(DominoSide.right);
    return sides;
  }

  List<DominoTile> playableTiles(int player) =>
      handOf(player).where(canPlay).toList();

  bool hasPlay(int player) => playableTiles(player).isNotEmpty;

  /// Plays a tile for the player whose turn it is.
  bool play(DominoTile tile, DominoSide side) {
    if (winner != null) return false;
    final hand = handOf(turn);
    final at = hand.indexWhere((t) => t.a == tile.a && t.b == tile.b);
    if (at < 0) return false;
    if (!canPlay(tile)) return false;

    final sides = sidesFor(tile);
    if (!sides.contains(side)) return false;

    hand.removeAt(at);
    if (chain.isEmpty) {
      chain.add(tile);
    } else if (side == DominoSide.left) {
      // The touching number must sit on the chain side of the tile.
      final oriented = tile.b == leftEnd ? tile : tile.flipped();
      chain.insert(0, oriented);
    } else {
      final oriented = tile.a == rightEnd ? tile : tile.flipped();
      chain.add(oriented);
    }

    if (hand.isEmpty) {
      winner = turn;
      return true;
    }
    _next();
    return true;
  }

  /// Draws one tile for the player to move. False when the stock is empty.
  bool drawTile() {
    if (stock.isEmpty || winner != null) return false;
    handOf(turn).add(stock.removeLast());
    return true;
  }

  /// True when nobody can move and the stock is empty.
  bool get isBlocked =>
      stock.isEmpty &&
      [
        for (var seat = 1; seat <= players; seat++) hasPlay(seat),
      ].every((can) => !can);

  void pass() {
    if (winner != null) return;
    if (isBlocked) {
      _settleBlocked();
      return;
    }
    _next();
  }

  void _settleBlocked() {
    if (players == 2) {
      final p1 = pipsIn(1);
      final p2 = pipsIn(2);
      if (p1 < p2) {
        winner = 1;
      } else if (p2 < p1) {
        winner = 2;
      } else {
        draw = true;
        winner = null;
      }
      return;
    }
    final t0 = teamPips(0);
    final t1 = teamPips(1);
    if (t0 == t1) {
      draw = true;
      winner = null;
      return;
    }
    final team = t0 < t1 ? 0 : 1;
    // The seat on the winning team with the fewest pips takes the round.
    final seats = [
      for (var s = 1; s <= 4; s++)
        if (teamOf(s) == team) s,
    ];
    seats.sort((a, b) => pipsIn(a).compareTo(pipsIn(b)));
    winner = seats.first;
  }

  void _next() {
    turn = turn % players + 1;
  }

  bool get isOver => winner != null || draw;

  int pipsIn(int player) =>
      handOf(player).fold<int>(0, (sum, t) => sum + t.pips);

  /// Pips left in the hands of one team (four players) or one seat (two).
  int teamPips(int team) {
    var sum = 0;
    for (var seat = 1; seat <= players; seat++) {
      if (teamOf(seat) == team) sum += pipsIn(seat);
    }
    return sum;
  }

  /// Points the winning side scores: the pips left in the other side's hands.
  /// Zero before the round ends or on a draw.
  int get roundPoints {
    final team = winnerTeam;
    if (team == null) return 0;
    return teamPips(1 - team);
  }
}
