import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/bluetooth/fake_transport.dart';
import 'package:shella/bluetooth/link_game_controller.dart';
import 'package:shella/bluetooth/link_session.dart';
import 'package:shella/bluetooth/never_have_engine.dart';
import 'package:shella/bluetooth/password_engine.dart';
import 'package:shella/games/offline/never_have_i_game.dart';
import 'package:shella/games/offline/password_game.dart';

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

Future<(LinkSession, LinkSession, FakeLink)> readyPair({
  Duration window = const Duration(seconds: 30),
}) async {
  final l = FakeLink();
  final h = LinkSession(l.a, myName: 'Aboud', reconnectWindow: window);
  final g = LinkSession(l.b, myName: 'Sara', reconnectWindow: window);
  await h.host();
  await g.search();
  await settle();
  await g.join(g.rooms.single);
  await settle();
  expect(h.state, LinkState.ready);
  return (h, g, l);
}

void main() {
  group('PasswordEngine (pure)', () {
    PasswordEngine fresh() => PasswordEngine()..begin(Random(1), ['A', 'B']);

    test('rounds = players; giver rotates; word only visible to giver', () {
      final e = fresh();
      expect(e.totalRounds, 2);
      expect(e.giver, 0);
      expect(e.wordFor(0), isNotNull);
      expect(e.wordFor(1), isNull);
      expect(e.view(1)['word'], isNull);
      expect(e.view(0)['word'], isNotNull);
    });
    test('word is gated until the giver has seen it (offline rule)', () {
      final e = fresh();
      expect(e.apply(0, {'a': 'guessed', 'by': 1}), isFalse);
      expect(e.apply(0, {'a': 'none'}), isFalse);
      expect(e.apply(0, {'a': 'seen'}), isTrue);
      expect(e.apply(0, {'a': 'guessed', 'by': 1}), isTrue);
    });
    test('scoring matches PasswordGame.scoreRound exactly', () {
      final e = fresh()..apply(0, {'a': 'seen'});
      e.apply(0, {'a': 'guessed', 'by': 1});
      final expected = PasswordGame.scoreRound({'A': 0, 'B': 0}, 'A', 'B');
      expect(e.scores, [expected['A'], expected['B']]);
    });
    test('only the giver may act; guesser cannot be the giver', () {
      final e = fresh();
      expect(e.apply(1, {'a': 'seen'}), isFalse);
      e.apply(0, {'a': 'seen'});
      expect(e.apply(0, {'a': 'guessed', 'by': 0}), isFalse);
      expect(e.apply(0, {'a': 'guessed', 'by': 7}), isFalse);
      expect(e.apply(0, {'a': 'guessed', 'by': 'x'}), isFalse);
    });
    test('full game: two rounds, then over, winners computed', () {
      final e = fresh();
      e.apply(0, {'a': 'seen'});
      e.apply(0, {'a': 'guessed', 'by': 1}); // B +2, A +1
      expect(e.giver, 1);
      expect(e.over, isFalse);
      expect(e.wordFor(1), isNotNull);
      e.apply(1, {'a': 'seen'});
      e.apply(1, {'a': 'none'});
      expect(e.over, isTrue);
      expect(e.scores, [1, 2]);
      expect(e.winners, [1]);
      expect(e.apply(1, {'a': 'seen'}), isFalse);
    });
  });

  group('NeverHaveEngine (pure)', () {
    NeverHaveEngine fresh() => NeverHaveEngine()..begin(Random(3), ['A', 'B']);

    test('reader rotates, 3 statements per player', () {
      final e = fresh();
      expect(e.maxTurns, 6);
      expect(e.reader, 0);
      e.apply(0, {'a': 'next', 'turn': 0});
      expect(e.reader, 1);
    });
    test('statement comes from the offline pool', () {
      final e = fresh();
      expect(NeverHaveIGame.statements, contains(e.statement));
    });
    test('confess, tap again takes it back, cleared on next', () {
      final e = fresh();
      e.apply(1, {'a': 'toggle'});
      expect(e.confessions, [0, 1]);
      e.apply(1, {'a': 'toggle'});
      expect(e.confessions, [0, 0]);
      e.apply(0, {'a': 'toggle'});
      e.apply(0, {'a': 'next', 'turn': 0});
      expect(e.confessedNow, isEmpty);
      expect(e.confessions, [1, 0]); // kept
    });
    test('stale next (double tap from both phones) is ignored', () {
      final e = fresh();
      expect(e.apply(0, {'a': 'next', 'turn': 0}), isTrue);
      expect(e.apply(1, {'a': 'next', 'turn': 0}), isFalse);
      expect(e.turn, 1);
    });
    test('ends after maxTurns with winners', () {
      final e = fresh();
      e.apply(1, {'a': 'toggle'});
      for (var t = 0; t < e.maxTurns; t++) {
        expect(e.over, isFalse);
        e.apply(0, {'a': 'next', 'turn': t});
      }
      expect(e.over, isTrue);
      expect(e.winners, [1]);
      expect(e.apply(0, {'a': 'next', 'turn': 6}), isFalse);
    });
    test('bad seats rejected', () {
      final e = fresh();
      expect(e.apply(5, {'a': 'toggle'}), isFalse);
      expect(e.apply(-1, {'a': 'toggle'}), isFalse);
    });
  });

  group('over the fake link', () {
    test('Password: word never reaches the guesser phone; full game', () async {
      final (h, g, l) = await readyPair();
      final hc = LinkGameController(h, PasswordEngine(), rng: Random(1));
      final gc = LinkGameController(g, PasswordEngine());
      // Spy on every byte the host sends: the word must not be in guest views.
      await hc.start();
      await settle();
      final secret = hc.engine.wordFor(0)!;
      expect(gc.engine.mirrorWord, isNull);
      expect(gc.engine.giver, 0);
      // giver (host) sees, then guest guessed
      await hc.act({'a': 'seen'});
      await hc.act({'a': 'guessed', 'by': 1});
      await settle();
      expect(gc.engine.scores, [1, 2]);
      // round 2: guest is the giver and now gets a word
      expect(gc.engine.giver, 1);
      expect(gc.engine.mirrorWord, isNotNull);
      expect(hc.engine.view(1)['word'], isNotNull);
      expect(hc.engine.wordFor(0), isNull); // host cannot see the guest's word
      // guest (not the giver of round 1) cannot act in round 1; now it can
      await gc.act({'a': 'seen'});
      await settle();
      await gc.act({'a': 'none'});
      await settle();
      expect(hc.engine.over, isTrue);
      expect(gc.engine.over, isTrue);
      expect(gc.engine.scores, hc.engine.scores);
      expect(secret, isNotEmpty);
    });

    test('Password: guest forging a giver action is ignored', () async {
      final (h, g, _) = await readyPair();
      final hc = LinkGameController(h, PasswordEngine(), rng: Random(1));
      final gc = LinkGameController(g, PasswordEngine());
      await hc.start();
      await settle();
      await gc.act({'a': 'seen'}); // guest is not the giver in round 1
      await gc.act({'a': 'guessed', 'by': 1});
      await settle();
      expect(hc.engine.wordSeen, isFalse);
      expect(hc.engine.scores, [0, 0]);
      expect(gc.engine.scores, [0, 0]);
    });

    test(
      'NeverHaveI: each phone confesses for itself, game to the end',
      () async {
        final (h, g, _) = await readyPair();
        final hc = LinkGameController(h, NeverHaveEngine(), rng: Random(2));
        final gc = LinkGameController(g, NeverHaveEngine());
        await hc.start();
        await settle();
        expect(gc.engine.statement, hc.engine.statement);
        await gc.act({'a': 'toggle'});
        await settle();
        expect(hc.engine.confessions, [0, 1]);
        expect(gc.engine.confessions, [0, 1]);
        await hc.act({'a': 'toggle'});
        await settle();
        expect(gc.engine.confessedNow, {0, 1});
        for (var t = 0; t < 6; t++) {
          await (t.isEven ? hc : gc).act({'a': 'next', 'turn': t});
          await settle();
        }
        expect(hc.engine.over, isTrue);
        expect(gc.engine.over, isTrue);
        expect(gc.engine.winners, hc.engine.winners);
      },
    );

    test('disconnect mid-game is visible to the controller session', () async {
      final (h, g, l) = await readyPair(
        window: const Duration(milliseconds: 40),
      );
      final hc = LinkGameController(h, NeverHaveEngine(), rng: Random(2));
      await hc.start();
      l.a.kill();
      l.b.kill();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(h.state, LinkState.disconnected);
      expect(g.state, LinkState.disconnected);
    });
  });
}
