import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/love_letter_logic.dart';

LoveLetterEngine engine(List<String> names) =>
    LoveLetterEngine(seed: 3)..startGame(names);

void main() {
  group('deck', () {
    test('official 16 card deck composition', () {
      final total = LlCard.values.fold<int>(0, (s, c) => s + c.copies);
      expect(total, 16);
      expect(LlCard.guard.copies, 5);
      expect(LlCard.priest.copies, 2);
      expect(LlCard.baron.copies, 2);
      expect(LlCard.handmaid.copies, 2);
      expect(LlCard.prince.copies, 2);
      expect(LlCard.king.copies, 1);
      expect(LlCard.countess.copies, 1);
      expect(LlCard.princess.copies, 1);
    });

    test('two players: 3 cards set aside, 11 left in the deck', () {
      final e = engine(['أ', 'ب']);
      expect(e.setAside.length, 3);
      expect(e.deck.length, 11);
      expect(e.players.every((p) => p.hand.length == 1), isTrue);
      expect(e.deck.length + e.setAside.length + 2, 16);
    });

    test('three players: 1 card set aside', () {
      final e = engine(['أ', 'ب', 'ج']);
      expect(e.setAside.length, 1);
      expect(e.deck.length, 12);
    });

    test('four players: nothing set aside', () {
      final e = engine(['أ', 'ب', 'ج', 'د']);
      expect(e.setAside.length, 0);
      expect(e.deck.length, 12);
    });

    test('tokens to win: 7 / 5 / 4', () {
      expect(engine(['أ', 'ب']).tokensToWin, 7);
      expect(engine(['أ', 'ب', 'ج']).tokensToWin, 5);
      expect(engine(['أ', 'ب', 'ج', 'د']).tokensToWin, 4);
    });
  });

  group('guard', () {
    test('correct guess knocks the target out and wins the round', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.guard],
        [LlCard.princess]
      ], deckCards: [LlCard.king]);
      expect(e.needsDraw, isTrue);
      e.draw();
      expect(e.play(LlCard.guard, target: e.players[1], guess: LlCard.princess),
          isTrue);
      expect(e.players[1].out, isTrue);
      expect(e.roundOver, isTrue);
      expect(e.roundWinner, 'أ');
      expect(e.players[0].tokens, 1);
    });

    test('wrong guess changes nothing', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.guard],
        [LlCard.king]
      ], deckCards: [LlCard.king, LlCard.priest]);
      e.draw();
      e.play(LlCard.guard, target: e.players[1], guess: LlCard.princess);
      expect(e.players[1].out, isFalse);
      expect(e.roundOver, isFalse);
      expect(e.current!.name, 'ب');
    });

    test('cannot guess the guard itself', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.guard],
        [LlCard.king]
      ], deckCards: [LlCard.priest]);
      e.draw();
      expect(e.play(LlCard.guard, target: e.players[1], guess: LlCard.guard),
          isFalse);
    });

    test('needs a target', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.guard],
        [LlCard.king]
      ], deckCards: [LlCard.priest]);
      e.draw();
      expect(e.play(LlCard.guard, guess: LlCard.king), isFalse);
    });
  });

  group('handmaid', () {
    test('shields the player until their next turn', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.handmaid],
        [LlCard.guard]
      ], deckCards: [LlCard.king, LlCard.priest]);
      e.draw();
      expect(e.play(LlCard.handmaid), isTrue);
      expect(e.players[0].shielded, isTrue);
      // ب's turn: أ cannot be chosen.
      expect(e.current!.name, 'ب');
      expect(e.targetsFor(LlCard.guard).contains(e.players[0]), isFalse);
      // Back to أ: protection is gone.
      e.draw();
      e.play(LlCard.guard, target: e.players[0], guess: LlCard.king);
      expect(e.players[0].shielded, isFalse);
    });
  });

  group('baron', () {
    test('lower card leaves the round', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.baron],
        [LlCard.priest]
      ], deckCards: [LlCard.king]);
      e.draw();
      e.play(LlCard.baron, target: e.players[1]);
      expect(e.players[1].out, isTrue);
      expect(e.roundWinner, 'أ');
    });

    test('equal cards leave both in', () {
      final e = engine(['أ', 'ب', 'ج']);
      e.debugDeal(hands: [
        [LlCard.baron],
        [LlCard.priest],
        [LlCard.guard]
      ], deckCards: [LlCard.king, LlCard.priest]);
      e.draw();
      e.play(LlCard.baron, target: e.players[1]);
      expect(e.players[0].out, isFalse);
      expect(e.players[1].out, isFalse);
    });
  });

  group('prince', () {
    test('forces a discard and a redraw', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.prince],
        [LlCard.king]
      ], deckCards: [LlCard.guard, LlCard.priest]);
      e.draw();
      e.play(LlCard.prince, target: e.players[1]);
      expect(e.players[1].discard, contains(LlCard.king));
      expect(e.players[1].hand.single, LlCard.guard);
    });

    test('a discarded princess knocks the target out', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.prince],
        [LlCard.princess]
      ], deckCards: [LlCard.guard, LlCard.priest]);
      e.draw();
      e.play(LlCard.prince, target: e.players[1]);
      expect(e.players[1].out, isTrue);
      expect(e.roundWinner, 'أ');
    });
  });

  group('king', () {
    test('swaps the two hands', () {
      final e = engine(['أ', 'ب', 'ج']);
      e.debugDeal(hands: [
        [LlCard.king],
        [LlCard.priest],
        [LlCard.guard]
      ], deckCards: [LlCard.prince, LlCard.guard]);
      e.draw();
      e.play(LlCard.king, target: e.players[1]);
      expect(e.players[0].card, LlCard.priest);
      expect(e.players[1].card, LlCard.guard);
    });
  });

  group('countess', () {
    test('must be discarded when holding the king', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.countess, LlCard.king],
        [LlCard.guard]
      ], deckCards: [LlCard.prince]);
      expect(e.canPlay(LlCard.king), isFalse);
      expect(e.canPlay(LlCard.countess), isTrue);
    });

    test('must be discarded when holding the prince', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.countess, LlCard.prince],
        [LlCard.guard]
      ], deckCards: [LlCard.king]);
      expect(e.canPlay(LlCard.prince), isFalse);
      expect(e.canPlay(LlCard.countess), isTrue);
    });

    test('free to play another card without king or prince', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.countess, LlCard.guard],
        [LlCard.king]
      ], deckCards: [LlCard.priest]);
      expect(e.canPlay(LlCard.guard), isTrue);
    });
  });

  group('princess', () {
    test('discarding her knocks you out', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.princess, LlCard.guard],
        [LlCard.king]
      ], deckCards: [LlCard.priest]);
      e.play(LlCard.princess);
      expect(e.players[0].out, isTrue);
      expect(e.roundWinner, 'ب');
    });
  });

  group('round end', () {
    test('empty deck ends the round and the highest hand wins', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.priest],
        [LlCard.countess]
      ]);
      e.play(LlCard.priest, target: e.players[1]);
      expect(e.peekCard, LlCard.countess);
      expect(e.roundOver, isTrue);
      expect(e.roundWinner, 'ب');
    });

    test('a round win hands out a token, and the match ends at the target', () {
      final e = engine(['أ', 'ب']);
      e.players[0].tokens = 6;
      e.debugDeal(hands: [
        [LlCard.guard],
        [LlCard.princess]
      ], deckCards: [LlCard.king]);
      e.draw();
      e.play(LlCard.guard, target: e.players[1], guess: LlCard.princess);
      expect(e.players[0].tokens, 7);
      expect(e.gameOver, isTrue);
      expect(e.gameWinner, 'أ');
    });

    test('next round keeps tokens and deals fresh hands', () {
      final e = engine(['أ', 'ب']);
      e.debugDeal(hands: [
        [LlCard.guard],
        [LlCard.princess]
      ], deckCards: [LlCard.king]);
      e.draw();
      e.play(LlCard.guard, target: e.players[1], guess: LlCard.princess);
      e.nextRound();
      expect(e.roundNumber, 2);
      expect(e.players[0].tokens, 1);
      expect(e.deck.length, 11);
      expect(e.players[1].out, isFalse);
      // The round winner starts the next round.
      expect(e.current!.name, 'أ');
    });
  });
}
