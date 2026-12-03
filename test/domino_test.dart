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

  group('four players, two teams', () {
    test('28 tiles dealt seven each, no stock, partners across', () {
      final e = DominoEngine(players: 4);
      for (var seat = 1; seat <= 4; seat++) {
        expect(e.handOf(seat).length, 7);
      }
      expect(e.stock, isEmpty);
      final all = [for (var s = 1; s <= 4; s++) ...e.handOf(s)];
      expect(all.map((t) => t.toString()).toSet().length, 28);
      expect([for (var s = 1; s <= 4; s++) e.partnerOf(s)], [3, 4, 1, 2]);
      expect([for (var s = 1; s <= 4; s++) e.teamOf(s)], [0, 1, 0, 1]);
    });

    test('turns go 1,2,3,4 and back to 1', () {
      final e = DominoEngine(players: 4)..deal(forcedOrder: DominoEngine.fullSet());
      final seen = <int>[];
      for (var i = 0; i < 5; i++) {
        seen.add(e.turn);
        final hand = e.handOf(e.turn);
        final tile = hand.firstWhere(e.canPlay, orElse: () => hand.first);
        if (e.canPlay(tile)) {
          e.play(tile, e.sidesFor(tile).first);
        } else {
          e.pass();
        }
      }
      expect(seen, [1, 2, 3, 4, 1]);
    });

    test('emptying a hand wins for the team and scores the other team pips', () {
      final e = DominoEngine(players: 4)..deal(forcedOrder: DominoEngine.fullSet());
      e.hands[0]
        ..clear()
        ..add(const DominoTile(2, 2));
      e.play(const DominoTile(2, 2), DominoSide.right);
      expect(e.winner, 1);
      expect(e.winnerTeam, 0);
      expect(e.roundPoints, e.teamPips(1));
      expect(e.roundPoints, e.pipsIn(2) + e.pipsIn(4));
    });

    test('a blocked table goes to the team with fewer pips', () {
      final e = DominoEngine(players: 4)..deal(forcedOrder: DominoEngine.fullSet());
      e.chain
        ..clear()
        ..addAll(const [DominoTile(0, 0)]);
      for (final h in e.hands) {
        h.clear();
      }
      e.hands[0].add(const DominoTile(1, 1));
      e.hands[2].add(const DominoTile(1, 2));
      e.hands[1].add(const DominoTile(6, 6));
      e.hands[3].add(const DominoTile(5, 5));
      expect(e.isBlocked, isTrue);
      e.pass();
      expect(e.winnerTeam, 0);
      expect(e.roundPoints, 22);
    });

    test('a player with no tile passes to the next seat', () {
      final e = DominoEngine(players: 4)..deal(forcedOrder: DominoEngine.fullSet());
      e.chain
        ..clear()
        ..add(const DominoTile(0, 0));
      for (final h in e.hands) {
        h.clear();
      }
      e.hands[0].add(const DominoTile(3, 4));
      e.hands[1].add(const DominoTile(0, 5));
      expect(e.hasPlay(1), isFalse);
      e.pass();
      expect(e.turn, 2);
    });

    test('two players still behave as before', () {
      final e = DominoEngine();
      expect(e.players, 2);
      expect(e.stock.length, 14);
      expect(e.hands[2], isEmpty);
    });
  });
}
