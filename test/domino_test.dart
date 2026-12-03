import 'package:flutter_test/flutter_test.dart';

import 'package:shella/games/offline/domino_logic.dart';

void main() {
  group('dealing', () {
    test('twenty eight tiles, seven each, fourteen in the stock', () {
      final e = DominoEngine();
      expect(DominoEngine.fullSet().length, 28);
      expect(DominoEngine.fullSet().toSet().length, 28);
      expect(e.hand1.length, 7);
      expect(e.hand2.length, 7);
      expect(e.stock.length, 14);
      expect(e.chain, isEmpty);
      expect(e.turn, 1);
    });

    test('the same seed deals the same hand', () {
      final a = DominoEngine()..deal(seed: 42);
      final b = DominoEngine()..deal(seed: 42);
      expect(a.hand1.map((t) => t.toString()).join(), b.hand1.map((t) => t.toString()).join());
    });
  });

  group('playing', () {
    test('any tile opens the chain and sets both ends', () {
      final e = DominoEngine();
      e.deal(forcedOrder: DominoEngine.fullSet());
      final first = e.hand1.first;
      expect(e.canPlay(first), isTrue);
      expect(e.play(first, DominoSide.right), isTrue);
      expect(e.chain.length, 1);
      expect(e.leftEnd, first.a);
      expect(e.rightEnd, first.b);
      expect(e.turn, 2);
    });

    test('a tile must match an open end', () {
      final e = DominoEngine();
      e.deal(forcedOrder: DominoEngine.fullSet());
      e.play(e.hand1.first, DominoSide.right);
      final left = e.leftEnd;
      final right = e.rightEnd;
      for (final t in e.hand2) {
        expect(e.canPlay(t), t.matches(left) || t.matches(right));
      }
    });

    test('the chain stays consistent when playing on the left', () {
      final e = DominoEngine();
      e.deal(forcedOrder: DominoEngine.fullSet());
      // Player one opens with [0|0] (the first tile of the fixed set).
      e.play(const DominoTile(0, 0), DominoSide.right);
      // Player two has no zero at the top of its hand, so build a position.
      final e2 = DominoEngine();
      e2.deal(forcedOrder: [
        ...DominoEngine.fullSet()
            .where((t) => !(t.a == 3 && t.b == 5) && !(t.a == 1 && t.b == 3)),
        const DominoTile(1, 3), // dealt to player two
        const DominoTile(3, 5), // dealt to player one
      ]);
      expect(e2.play(const DominoTile(3, 5), DominoSide.right), isTrue);
      final three = e2.hand2.firstWhere((t) => t.matches(3));
      final side = e2.sidesFor(three).first;
      expect(e2.play(three, side), isTrue);
      for (var i = 0; i < e2.chain.length - 1; i++) {
        expect(e2.chain[i].b, e2.chain[i + 1].a);
      }
    });

    test('playing a tile the player does not hold is refused', () {
      final e = DominoEngine();
      e.deal(forcedOrder: DominoEngine.fullSet());
      final notMine = e.hand2.firstWhere((t) => !e.hand1.contains(t));
      expect(e.play(notMine, DominoSide.right), isFalse);
      expect(e.chain, isEmpty);
    });
  });

  group('drawing and passing', () {
    test('drawing takes one from the stock', () {
      final e = DominoEngine();
      final before = e.hand1.length;
      expect(e.drawTile(), isTrue);
      expect(e.hand1.length, before + 1);
      expect(e.stock.length, 13);
    });

    test('passing hands the turn over', () {
      final e = DominoEngine();
      expect(e.turn, 1);
      e.pass();
      expect(e.turn, 2);
    });

    test('an empty stock cannot be drawn from', () {
      final e = DominoEngine();
      e.stock.clear();
      expect(e.drawTile(), isFalse);
    });
  });

  group('ending', () {
    test('an empty hand wins', () {
      final e = DominoEngine();
      e.deal(forcedOrder: [
        const DominoTile(1, 1),
        ...DominoEngine.fullSet().where((t) => !(t.a == 1 && t.b == 1)),
      ]);
      e.hand1
        ..clear()
        ..add(const DominoTile(1, 1));
      expect(e.play(const DominoTile(1, 1), DominoSide.right), isTrue);
      expect(e.winner, 1);
      expect(e.isOver, isTrue);
    });

    test('a blocked round goes to the lower pip total', () {
      final e = DominoEngine();
      e.deal(forcedOrder: DominoEngine.fullSet());
      e.stock.clear();
      e.chain.add(const DominoTile(2, 2));
      e.hand1
        ..clear()
        ..add(const DominoTile(5, 6));
      e.hand2
        ..clear()
        ..add(const DominoTile(1, 1));
      expect(e.isBlocked, isTrue);
      e.pass();
      expect(e.winner, 2);
      expect(e.isOver, isTrue);
    });

    test('equal totals are a draw', () {
      final e = DominoEngine();
      e.deal(forcedOrder: DominoEngine.fullSet());
      e.stock.clear();
      e.chain.add(const DominoTile(2, 2));
      e.hand1
        ..clear()
        ..add(const DominoTile(3, 4));
      e.hand2
        ..clear()
        ..add(const DominoTile(1, 6));
      e.pass();
      expect(e.draw, isTrue);
      expect(e.winner, isNull);
    });
  });
}
