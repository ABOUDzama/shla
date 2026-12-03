/// الطاولة (backgammon) rules, pure and testable.
///
/// 24 points, fifteen pieces each. Player one sits on the low points and moves
/// towards point one (home board 1-6), player two sits on the high points and
/// moves towards point twenty-four (home board 19-24). A hit piece goes to the
/// bar and must come back in before anything else moves. A player may bear off
/// only when every piece is home, and only with an exact die unless no piece
/// stands further back.
library;

class BgMove {
  const BgMove({
    required this.from,
    required this.to,
    required this.die,
    this.bearOff = false,
    this.hit = false,
  });

  /// Point index (0-23), or -1 when the piece comes off the bar.
  final int from;

  /// Point index (0-23), or -1 when the move bears the piece off.
  final int to;
  final int die;
  final bool bearOff;
  final bool hit;

  @override
  String toString() =>
      '($from -> ${bearOff ? 'off' : to}) d$die${hit ? ' hit' : ''}';
}

class BackgammonEngine {
  BackgammonEngine() {
    reset();
  }

  static const int points = 24;
  static const int perPlayer = 15;

  /// Positive counts are player one, negative player two.
  final List<int> board = List<int>.filled(points, 0);

  int bar1 = 0;
  int bar2 = 0;
  int off1 = 0;
  int off2 = 0;
  int turn = 1;
  int? winner;

  /// Dice still to be played this turn. Doubles put four entries here.
  final List<int> dice = [];

  void reset() {
    board.fillRange(0, points, 0);
    // Player one: two on point 24, five on 13, three on 8, five on 6.
    board[23] = 2;
    board[12] = 5;
    board[7] = 3;
    board[5] = 5;
    // Player two: two on point 1, five on 12, three on 17, five on 19.
    board[0] = -2;
    board[11] = -5;
    board[16] = -3;
    board[18] = -5;
    bar1 = 0;
    bar2 = 0;
    off1 = 0;
    off2 = 0;
    turn = 1;
    winner = null;
    dice.clear();
  }

  int barOf(int player) => player == 1 ? bar1 : bar2;
  int offOf(int player) => player == 1 ? off1 : off2;

  /// Player one walks down the points, player two walks up.
  static int directionOf(int player) => player == 1 ? -1 : 1;

  static int homeStartOf(int player) => player == 1 ? 0 : 18;
  static bool isHomePoint(int index, int player) =>
      player == 1 ? index < 6 : index >= 18;

  bool get rolled => dice.isNotEmpty;
  bool get isOver => winner != null;

  /// Rolls the dice. Pass values in tests for a deterministic roll.
  void roll([int? a, int? b]) {
    if (winner != null) return;
    dice.clear();
    final d1 = a ?? _nextDie();
    final d2 = b ?? _nextDie();
    dice.add(d1);
    if (d2 == d1) {
      dice.addAll([d1, d1, d1]);
    } else {
      dice.add(d2);
    }
    dice.sort((x, y) => y.compareTo(x));
  }

  int _seed = 7;
  int _nextDie() {
    _seed = (_seed * 1103515245 + 12345) & 0x7fffffff;
    return 1 + (_seed % 6);
  }

  /// Test seam: force the pseudo random sequence.
  void seedRandom(int value) => _seed = value;

  bool allHome(int player) {
    if (barOf(player) > 0) return false;
    for (var i = 0; i < points; i++) {
      final c = board[i];
      final mine = player == 1 ? c > 0 : c < 0;
      if (!mine) continue;
      if (!isHomePoint(i, player)) return false;
    }
    return true;
  }

  bool _canLand(int index, int player) {
    final c = board[index];
    if (c == 0) return true;
    if (player == 1) return c > 0 || c == -1;
    return c < 0 || c == 1;
  }

  /// Every move the player may play with [die] right now.
  List<BgMove> movesWithDie(int player, int die) {
    final out = <BgMove>[];
    if (barOf(player) > 0) {
      final entry = player == 1 ? 24 - die : die - 1;
      if (entry >= 0 && entry < points && _canLand(entry, player)) {
        out.add(
          BgMove(
            from: -1,
            to: entry,
            die: die,
            hit: player == 1 ? board[entry] == -1 : board[entry] == 1,
          ),
        );
      }
      return out;
    }
    final dir = directionOf(player);
    for (var i = 0; i < points; i++) {
      final c = board[i];
      final mine = player == 1 ? c > 0 : c < 0;
      if (!mine) continue;
      final to = i + dir * die;
      if (to >= 0 && to < points) {
        if (!_canLand(to, player)) continue;
        out.add(
          BgMove(
            from: i,
            to: to,
            die: die,
            hit: player == 1 ? board[to] == -1 : board[to] == 1,
          ),
        );
      } else {
        // Bearing off.
        if (!allHome(player)) continue;
        final exact = player == 1 ? to == -1 : to == points;
        if (!exact && _hasPieceCloserToOff(i, player)) continue;
        out.add(BgMove(from: i, to: -1, die: die, bearOff: true));
      }
    }
    return out;
  }

  /// True when a piece stands closer to bearing off than [index].
  bool _hasPieceCloserToOff(int index, int player) {
    if (player == 1) {
      for (var i = 0; i < index; i++) {
        if (board[i] > 0) return true;
      }
      return false;
    }
    for (var i = index + 1; i < points; i++) {
      if (board[i] < 0) return true;
    }
    return false;
  }

  List<BgMove> legalMoves(int player) {
    final out = <BgMove>[];
    for (final die in dice.toSet()) {
      out.addAll(movesWithDie(player, die));
    }
    return out;
  }

  /// Moves available from a given source point (or the bar when from == -1).
  List<BgMove> movesFrom(int player, int from) {
    final out = <BgMove>[];
    for (final die in dice.toSet()) {
      for (final m in movesWithDie(player, die)) {
        if (m.from == from) out.add(m);
      }
    }
    return out;
  }

  /// Plays a move for the player whose turn it is. Returns false when illegal.
  bool apply(BgMove move) {
    if (winner != null) return false;
    final options = legalMoves(turn);
    final ok = options.any(
      (m) =>
          m.from == move.from &&
          m.to == move.to &&
          m.bearOff == move.bearOff &&
          m.die == move.die,
    );
    if (!ok) return false;

    if (move.from == -1) {
      if (turn == 1) {
        bar1--;
      } else {
        bar2--;
      }
    } else {
      board[move.from] += turn == 1 ? -1 : 1;
    }

    if (move.bearOff) {
      if (turn == 1) {
        off1++;
      } else {
        off2++;
      }
    } else {
      final wasHit = turn == 1 ? board[move.to] == -1 : board[move.to] == 1;
      if (wasHit) {
        board[move.to] = 0;
        if (turn == 1) {
          bar2++;
        } else {
          bar1++;
        }
      }
      board[move.to] += turn == 1 ? 1 : -1;
    }

    dice.remove(move.die);

    if (offOf(turn) >= perPlayer) {
      winner = turn;
      dice.clear();
      return true;
    }
    if (dice.isEmpty || legalMoves(turn).isEmpty) _endTurn();
    return true;
  }

  /// Passes the dice when nothing can be played, or ends the turn.
  void _endTurn() {
    dice.clear();
    turn = turn == 1 ? 2 : 1;
  }

  /// Called by the screen once the player has no move left to play.
  void passTurn() {
    if (winner != null) return;
    _endTurn();
  }

  bool get turnHasMoves => legalMoves(turn).isNotEmpty;

  int pipCount(int player) {
    var pips = 0;
    for (var i = 0; i < points; i++) {
      final c = board[i];
      final n = player == 1 ? c : -c;
      if (n <= 0) continue;
      // Distance still to travel before bearing off.
      final d = player == 1 ? i + 1 : points - i;
      pips += n * d;
    }
    pips += barOf(player) * 25;
    return pips;
  }
}
