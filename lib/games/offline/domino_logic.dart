/// دومينو rules, pure and testable.
///
/// A double-six set (28 tiles). Each player takes seven, fourteen stay in the
/// stock. A tile may be played when one of its numbers matches an open end.
/// When nothing matches, the player draws from the stock and passes if it runs
/// dry. The first empty hand wins; when both players are stuck the lower pip
/// total wins, and equal totals are a draw.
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
  DominoEngine() {
    deal();
  }

  final List<DominoTile> stock = [];
  final List<DominoTile> hand1 = [];
  final List<DominoTile> hand2 = [];
  final List<DominoTile> chain = [];

  int turn = 1;
  int? winner; // 1 or 2
  bool draw = false;

  int get leftEnd => chain.isEmpty ? -1 : chain.first.a;
  int get rightEnd => chain.isEmpty ? -1 : chain.last.b;

  List<DominoTile> handOf(int player) => player == 1 ? hand1 : hand2;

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
    hand1.clear();
    hand2.clear();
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
      hand1.add(tiles.removeLast());
      hand2.add(tiles.removeLast());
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

  /// True when neither player can move and the stock is empty.
  bool get isBlocked =>
      stock.isEmpty && !hasPlay(1) && !hasPlay(2);

  void pass() {
    if (winner != null) return;
    if (isBlocked) {
      _settleBlocked();
      return;
    }
    _next();
  }

  void _settleBlocked() {
    final p1 = hand1.fold<int>(0, (sum, t) => sum + t.pips);
    final p2 = hand2.fold<int>(0, (sum, t) => sum + t.pips);
    if (p1 < p2) {
      winner = 1;
    } else if (p2 < p1) {
      winner = 2;
    } else {
      draw = true;
      winner = null;
    }
  }

  void _next() {
    turn = turn == 1 ? 2 : 1;
  }

  bool get isOver => winner != null || draw;

  int pipsIn(int player) =>
      handOf(player).fold<int>(0, (sum, t) => sum + t.pips);
}
