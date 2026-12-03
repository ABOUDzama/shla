/// أونو rules, pure and testable.
///
/// A 108 card deck: for each of the four colours one 0, two of each 1-9, two
/// skip, two reverse and two draw-two, plus four wild and four wild-draw-four.
/// Seven cards each, the rest is the draw pile. A card may be played when it
/// matches the colour, the number or the symbol of the card on the pile, and a
/// wild may always be played. With two players a skip or a reverse simply
/// means the same player goes again. The first empty hand wins.
library;

enum UnoColor { red, yellow, green, blue, wild }

enum UnoKind { number, skip, reverse, draw2, wild, wildDraw4 }

class UnoCard {
  const UnoCard(this.color, this.kind, [this.number = -1]);

  final UnoColor color;
  final UnoKind kind;
  final int number;

  bool get isWild => color == UnoColor.wild;

  String get label {
    switch (kind) {
      case UnoKind.number:
        return '$number';
      case UnoKind.skip:
        return 'تخطي';
      case UnoKind.reverse:
        return 'عكس';
      case UnoKind.draw2:
        return '+2';
      case UnoKind.wild:
        return '🌈';
      case UnoKind.wildDraw4:
        return '+4';
    }
  }

  @override
  String toString() => '${color.name}:${kind.name}:$number';
}

class UnoEngine {
  UnoEngine() {
    deal();
  }

  final List<UnoCard> drawPile = [];
  final List<UnoCard> pile = [];
  final List<UnoCard> hand1 = [];
  final List<UnoCard> hand2 = [];

  int turn = 1;
  int? winner;

  /// The colour in force: a played wild sets it, everything else uses its own.
  UnoColor activeColor = UnoColor.red;

  List<UnoCard> handOf(int player) => player == 1 ? hand1 : hand2;

  UnoCard get top => pile.last;

  static List<UnoCard> fullDeck() {
    final cards = <UnoCard>[];
    for (final color in [
      UnoColor.red,
      UnoColor.yellow,
      UnoColor.green,
      UnoColor.blue,
    ]) {
      cards.add(UnoCard(color, UnoKind.number, 0));
      for (var n = 1; n <= 9; n++) {
        cards.add(UnoCard(color, UnoKind.number, n));
        cards.add(UnoCard(color, UnoKind.number, n));
      }
      for (final kind in [UnoKind.skip, UnoKind.reverse, UnoKind.draw2]) {
        cards.add(UnoCard(color, kind));
        cards.add(UnoCard(color, kind));
      }
    }
    for (var i = 0; i < 4; i++) {
      cards.add(const UnoCard(UnoColor.wild, UnoKind.wild));
      cards.add(const UnoCard(UnoColor.wild, UnoKind.wildDraw4));
    }
    return cards;
  }

  void deal({int seed = 3, List<UnoCard>? forcedOrder}) {
    drawPile.clear();
    pile.clear();
    hand1.clear();
    hand2.clear();
    turn = 1;
    winner = null;
    final cards = forcedOrder != null
        ? List<UnoCard>.from(forcedOrder)
        : fullDeck();
    if (forcedOrder == null) {
      var s = seed;
      for (var i = cards.length - 1; i > 0; i--) {
        s = (s * 1103515245 + 12345) & 0x7fffffff;
        final j = s % (i + 1);
        final tmp = cards[i];
        cards[i] = cards[j];
        cards[j] = tmp;
      }
    }
    for (var i = 0; i < 7; i++) {
      hand1.add(cards.removeLast());
      hand2.add(cards.removeLast());
    }
    drawPile.addAll(cards);
    // The first card on the pile is never a wild.
    var start = drawPile.removeLast();
    while (start.isWild) {
      drawPile.insert(0, start);
      start = drawPile.removeLast();
    }
    pile.add(start);
    activeColor = start.color;
  }

  bool canPlay(UnoCard card) {
    if (winner != null) return false;
    if (card.isWild) return true;
    if (card.color == activeColor) return true;
    if (card.kind == UnoKind.number && top.kind == UnoKind.number) {
      return card.number == top.number;
    }
    return card.kind == top.kind && card.kind != UnoKind.number;
  }

  List<UnoCard> playable(int player) => handOf(player).where(canPlay).toList();

  bool hasPlay(int player) => playable(player).isNotEmpty;

  /// Plays a card for the player to move. [chosenColor] is required for wilds.
  bool play(UnoCard card, {UnoColor? chosenColor}) {
    if (winner != null) return false;
    final hand = handOf(turn);
    final at = hand.indexWhere(
      (c) =>
          c.color == card.color &&
          c.kind == card.kind &&
          c.number == card.number,
    );
    if (at < 0) return false;
    if (!canPlay(card)) return false;
    if (card.isWild && chosenColor == null) return false;
    if (card.isWild && chosenColor == UnoColor.wild) return false;

    hand.removeAt(at);
    pile.add(card);
    activeColor = card.isWild ? chosenColor! : card.color;

    if (hand.isEmpty) {
      winner = turn;
      return true;
    }

    switch (card.kind) {
      case UnoKind.skip:
      case UnoKind.reverse:
        // Two players: the same player goes again.
        break;
      case UnoKind.draw2:
        _give(2);
        _switch();
        break;
      case UnoKind.wildDraw4:
        _give(4);
        _switch();
        break;
      default:
        _switch();
    }
    return true;
  }

  void _switch() {
    turn = turn == 1 ? 2 : 1;
  }

  void _give(int count) {
    final other = turn == 1 ? 2 : 1;
    final hand = handOf(other);
    for (var i = 0; i < count; i++) {
      if (drawPile.isEmpty) _reshuffle();
      if (drawPile.isEmpty) break;
      hand.add(drawPile.removeLast());
    }
  }

  /// Draws one card for the player to move. False when nothing is left.
  bool drawOne() {
    if (winner != null) return false;
    if (drawPile.isEmpty) _reshuffle();
    if (drawPile.isEmpty) return false;
    handOf(turn).add(drawPile.removeLast());
    return true;
  }

  /// Puts the pile, minus its top card, back under the draw pile.
  void _reshuffle() {
    if (pile.length <= 1) return;
    final top = pile.removeLast();
    drawPile.addAll(pile);
    pile
      ..clear()
      ..add(top);
    activeColor = top.isWild ? activeColor : top.color;
  }

  void pass() {
    if (winner != null) return;
    _switch();
  }

  bool get isOver => winner != null;

  int get cardsLeft => drawPile.length;
}
