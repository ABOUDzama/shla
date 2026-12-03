import 'package:flutter_test/flutter_test.dart';

import 'package:shella/games/offline/uno_logic.dart';

void main() {
  group('deck and deal', () {
    test('108 cards, seven each, one on the pile', () {
      final e = UnoEngine();
      expect(UnoEngine.fullDeck().length, 108);
      expect(e.hand1.length, 7);
      expect(e.hand2.length, 7);
      expect(e.pile.length, 1);
      expect(e.drawPile.length, 93);
      expect(e.top.isWild, isFalse);
      expect(e.activeColor, e.top.color);
    });

    test('the same seed deals the same hands', () {
      final a = UnoEngine()..deal(seed: 9);
      final b = UnoEngine()..deal(seed: 9);
      expect(a.hand1.join('|'), b.hand1.join('|'));
    });
  });

  group('matching', () {
    test('colour, number and symbol all match', () {
      final e = UnoEngine();
      e.deal(forcedOrder: [
        ...UnoEngine.fullDeck()
            .where((c) => !(c.color == UnoColor.red && c.number == 5)),
        const UnoCard(UnoColor.red, UnoKind.number, 5),
      ]);
      e.pile
        ..clear()
        ..add(const UnoCard(UnoColor.red, UnoKind.number, 5));
      e.activeColor = UnoColor.red;
      expect(e.canPlay(const UnoCard(UnoColor.red, UnoKind.number, 9)), isTrue);
      expect(e.canPlay(const UnoCard(UnoColor.blue, UnoKind.number, 5)), isTrue);
      expect(e.canPlay(const UnoCard(UnoColor.red, UnoKind.skip)), isTrue);
      expect(e.canPlay(const UnoCard(UnoColor.blue, UnoKind.number, 9)), isFalse);
      expect(e.canPlay(const UnoCard(UnoColor.blue, UnoKind.skip)), isFalse);
      expect(e.canPlay(const UnoCard(UnoColor.wild, UnoKind.wild)), isTrue);
    });
  });

  group('playing', () {
    test('a card leaves the hand, lands on the pile and passes the turn', () {
      final e = UnoEngine();
      e.deal(forcedOrder: [
        ...UnoEngine.fullDeck()
            .where((c) => !(c.color == UnoColor.green && c.number == 2)),
        const UnoCard(UnoColor.green, UnoKind.number, 2),
      ]);
      e.pile
        ..clear()
        ..add(const UnoCard(UnoColor.green, UnoKind.number, 7));
      e.activeColor = UnoColor.green;
      expect(e.play(const UnoCard(UnoColor.green, UnoKind.number, 2)), isTrue);
      expect(e.hand1.any((c) => c.number == 2 && c.color == UnoColor.green), isFalse);
      expect(e.top.number, 2);
      expect(e.turn, 2);
    });

    test('a wild needs a colour and sets it', () {
      final e = UnoEngine();
      final wild = e.hand1.firstWhere((c) => c.isWild, orElse: () => e.hand2.firstWhere((c) => c.isWild));
      final hand = e.hand1.contains(wild) ? e.hand1 : e.hand2;
      e.turn = e.hand1.contains(wild) ? 1 : 2;
      expect(e.play(wild), isFalse);
      expect(e.play(wild, chosenColor: UnoColor.blue), isTrue);
      expect(e.activeColor, UnoColor.blue);
      expect(hand.contains(wild), isFalse);
    });

    test('a card the player does not hold is refused', () {
      final e = UnoEngine();
      final other = e.hand2.firstWhere((c) => !e.hand1.contains(c));
      expect(e.play(other), isFalse);
    });

    test('draw two gives the opponent two cards and skips them', () {
      final e = UnoEngine();
      e.deal(forcedOrder: [
        ...UnoEngine.fullDeck()
            .where((c) => !(c.color == UnoColor.red && c.kind == UnoKind.draw2)),
        const UnoCard(UnoColor.red, UnoKind.draw2),
      ]);
      e.pile
        ..clear()
        ..add(const UnoCard(UnoColor.red, UnoKind.number, 3));
      e.activeColor = UnoColor.red;
      final before = e.hand2.length;
      expect(e.play(const UnoCard(UnoColor.red, UnoKind.draw2)), isTrue);
      expect(e.hand2.length, before + 2);
      expect(e.turn, 2);
    });

    test('a skip makes the same player go again', () {
      final e = UnoEngine();
      e.deal(forcedOrder: [
        ...UnoEngine.fullDeck()
            .where((c) => !(c.color == UnoColor.red && c.kind == UnoKind.skip)),
        const UnoCard(UnoColor.red, UnoKind.skip),
      ]);
      e.pile
        ..clear()
        ..add(const UnoCard(UnoColor.red, UnoKind.number, 3));
      e.activeColor = UnoColor.red;
      expect(e.play(const UnoCard(UnoColor.red, UnoKind.skip)), isTrue);
      expect(e.turn, 1);
    });
  });

  group('drawing and ending', () {
    test('drawing takes one card', () {
      final e = UnoEngine();
      final before = e.hand1.length;
      expect(e.drawOne(), isTrue);
      expect(e.hand1.length, before + 1);
      expect(e.drawPile.length, 92);
    });

    test('an empty hand wins', () {
      final e = UnoEngine();
      e.deal(forcedOrder: [
        ...UnoEngine.fullDeck()
            .where((c) => !(c.color == UnoColor.red && c.number == 4)),
        const UnoCard(UnoColor.red, UnoKind.number, 4),
      ]);
      e.hand1
        ..clear()
        ..add(const UnoCard(UnoColor.red, UnoKind.number, 4));
      e.pile
        ..clear()
        ..add(const UnoCard(UnoColor.red, UnoKind.number, 9));
      e.activeColor = UnoColor.red;
      expect(e.play(const UnoCard(UnoColor.red, UnoKind.number, 4)), isTrue);
      expect(e.winner, 1);
      expect(e.isOver, isTrue);
    });

    test('an empty draw pile is refilled from the pile', () {
      final e = UnoEngine();
      while (e.drawPile.isNotEmpty) {
        e.drawPile.removeLast();
      }
      for (var i = 0; i < 5; i++) {
        e.pile.add(UnoCard(UnoColor.blue, UnoKind.number, i));
      }
      expect(e.drawOne(), isTrue);
      expect(e.hand1.length, 8);
      expect(e.pile.length, 1);
    });
  });
}
