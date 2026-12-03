import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/coup_logic.dart';

CoupEngine engine(List<String> names) =>
    CoupEngine(seed: 4)..startGame(names);

void main() {
  group('setup', () {
    test('official 15 card deck, 3 of each role', () {
      final total = CoupRole.values.fold<int>(0, (s, r) => s + r.copies);
      expect(total, 15);
      for (final r in CoupRole.values) {
        expect(r.copies, 3);
      }
    });

    test('two influence cards and two coins each', () {
      final e = engine(['أ', 'ب', 'ج']);
      for (final p in e.players) {
        expect(p.hand.length, 2);
        expect(p.coins, 2);
        expect(p.out, isFalse);
      }
      expect(e.deck.length, 15 - 6);
    });
  });

  group('basic actions', () {
    test('income takes one coin and passes the turn', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.duke, CoupRole.captain],
        [CoupRole.assassin, CoupRole.contessa],
      ], deckCards: [CoupRole.ambassador]);
      e.chooseAction(CoupAction.income);
      expect(e.players[0].coins, 3);
      expect(e.actorName, 'ب');
      expect(e.phase, CoupPhase.action);
    });

    test('foreign aid takes two when nobody blocks', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.duke, CoupRole.captain],
        [CoupRole.assassin, CoupRole.contessa],
      ], deckCards: [CoupRole.ambassador]);
      e.chooseAction(CoupAction.foreignAid);
      expect(e.phase, CoupPhase.blockWindow);
      e.claimBlock();
      expect(e.players[0].coins, 4);
      expect(e.actorName, 'ب');
    });

    test('a duke can block foreign aid', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.captain, CoupRole.captain],
        [CoupRole.duke, CoupRole.contessa],
      ], deckCards: [CoupRole.ambassador]);
      e.chooseAction(CoupAction.foreignAid);
      e.claimBlock(by: 'ب', role: CoupRole.duke);
      e.passBlockChallenge();
      expect(e.players[0].coins, 2);
      expect(e.actorName, 'ب');
    });

    test('coup costs seven and removes an influence', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.duke, CoupRole.captain],
        [CoupRole.assassin, CoupRole.contessa],
      ], coins: [7, 2], deckCards: [CoupRole.ambassador]);
      e.chooseAction(CoupAction.coup, target: e.players[1]);
      expect(e.players[0].coins, 0);
      expect(e.phase, CoupPhase.chooseInfluence);
      e.reveal('ب', 0);
      expect(e.players[1].influence, 1);
      expect(e.actorName, 'ب');
    });

    test('ten coins force a coup', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.duke, CoupRole.captain],
        [CoupRole.assassin, CoupRole.contessa],
      ], coins: [10, 2], deckCards: [CoupRole.ambassador]);
      expect(e.mustCoup, isTrue);
      expect(e.legalActions, [CoupAction.coup]);
      expect(e.chooseAction(CoupAction.income), isFalse);
    });
  });

  group('claims and challenges', () {
    test('unchallenged tax takes three', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.duke, CoupRole.captain],
        [CoupRole.assassin, CoupRole.contessa],
      ], deckCards: [CoupRole.ambassador]);
      e.chooseAction(CoupAction.tax);
      expect(e.phase, CoupPhase.challengeAction);
      e.passChallenge();
      expect(e.players[0].coins, 5);
      expect(e.actorName, 'ب');
    });

    test('a true claim burns the challenger and still resolves', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.duke, CoupRole.captain],
        [CoupRole.assassin, CoupRole.contessa],
      ], deckCards: [CoupRole.ambassador]);
      e.chooseAction(CoupAction.tax);
      e.challenge('ب');
      expect(e.phase, CoupPhase.chooseInfluence);
      e.reveal('ب', 0);
      expect(e.players[0].coins, 5);
      expect(e.players[1].influence, 1);
    });

    test('a bluff costs the actor the influence and the action', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.captain, CoupRole.contessa],
        [CoupRole.assassin, CoupRole.contessa],
      ], deckCards: [CoupRole.ambassador]);
      e.chooseAction(CoupAction.tax);
      e.challenge('ب');
      expect(e.phase, CoupPhase.chooseInfluence);
      e.reveal('أ', 0);
      expect(e.players[0].coins, 2);
      expect(e.actorName, 'ب');
    });
  });

  group('blocks', () {
    test('a contessa blocks an assassination', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.assassin, CoupRole.duke],
        [CoupRole.contessa, CoupRole.captain],
      ], coins: [3, 2], deckCards: [CoupRole.ambassador]);
      e.chooseAction(CoupAction.assassinate, target: e.players[1]);
      e.passChallenge();
      expect(e.phase, CoupPhase.blockWindow);
      e.claimBlock(by: 'ب', role: CoupRole.contessa);
      e.passBlockChallenge();
      expect(e.players[1].influence, 2);
      expect(e.actorName, 'ب');
    });

    test('a bluff block loses the influence and the action lands', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.assassin, CoupRole.duke],
        [CoupRole.captain, CoupRole.captain],
      ], coins: [3, 2], deckCards: [CoupRole.ambassador]);
      e.chooseAction(CoupAction.assassinate, target: e.players[1]);
      e.passChallenge();
      e.claimBlock(by: 'ب', role: CoupRole.contessa);
      e.challengeBlock('أ');
      expect(e.phase, CoupPhase.chooseInfluence);
      e.reveal('ب', 0);
      // Block failed, so the assassination resolves: a second loss.
      expect(e.phase, CoupPhase.chooseInfluence);
      e.reveal('ب', 0);
      expect(e.players[1].out, isTrue);
    });

    test('steal takes at most two coins', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.captain, CoupRole.duke],
        [CoupRole.assassin, CoupRole.contessa],
      ], coins: [2, 1], deckCards: [CoupRole.ambassador]);
      e.chooseAction(CoupAction.steal, target: e.players[1]);
      e.passChallenge();
      e.claimBlock();
      expect(e.players[1].coins, 0);
      expect(e.players[0].coins, 3);
    });
  });

  group('exchange', () {
    test('draws two and keeps two', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.ambassador, CoupRole.duke],
        [CoupRole.assassin, CoupRole.contessa],
      ], deckCards: [CoupRole.captain, CoupRole.captain, CoupRole.duke]);
      final before = e.deck.length;
      e.chooseAction(CoupAction.exchange);
      e.passChallenge();
      expect(e.phase, CoupPhase.exchange);
      expect(e.exchangeDrawn.length, 2);
      // The deck draws from the end: duke then captain.
      expect(e.exchangeDrawn, [CoupRole.duke, CoupRole.captain]);
      expect(e.keepExchange([CoupRole.duke, CoupRole.captain]), isTrue);
      expect(e.players[0].hand, [CoupRole.duke, CoupRole.captain]);
      expect(e.deck.length, before);
    });
  });

  group('match end', () {
    test('losing both influences knocks a player out and ends the game', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.duke, CoupRole.captain],
        [CoupRole.assassin, CoupRole.contessa],
      ], coins: [14, 2], deckCards: [CoupRole.ambassador]);
      e.chooseAction(CoupAction.coup, target: e.players[1]);
      e.reveal('ب', 0);
      expect(e.actorName, 'ب');
      e.chooseAction(CoupAction.income); // ب passes the turn back
      e.chooseAction(CoupAction.coup, target: e.players[1]);
      e.reveal('ب', 0);
      expect(e.players[1].out, isTrue);
      expect(e.phase, CoupPhase.gameOver);
      expect(e.gameWinner, 'أ');
    });

    test('reveal rejects a bad index', () {
      final e = engine(['أ', 'ب']);
      e.debugSetup(hands: [
        [CoupRole.duke, CoupRole.captain],
        [CoupRole.assassin, CoupRole.contessa],
      ], coins: [7, 2], deckCards: [CoupRole.ambassador]);
      e.chooseAction(CoupAction.coup, target: e.players[1]);
      expect(e.reveal('ب', 5), isFalse);
    });
  });
}
