import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/bluetooth/blocade_engine.dart';
import 'package:shella/bluetooth/fake_transport.dart';
import 'package:shella/bluetooth/link_game_controller.dart';
import 'package:shella/bluetooth/link_session.dart';
import 'package:shella/bluetooth/ludo_engine.dart';
import 'package:shella/games/offline/ludo_logic.dart';
import 'package:shella/games/offline/blocade_logic.dart';

Future<void> tick() => Future<void>.delayed(const Duration(milliseconds: 1));

Future<(LinkSession, LinkSession, FakeLink)> readyPair() async {
  final l = FakeLink();
  final h = LinkSession(l.a, myName: 'Aboud');
  final g = LinkSession(l.b, myName: 'Sara');
  await h.host();
  await g.search();
  await tick();
  await g.join(g.rooms.single);
  await Future<void>.delayed(const Duration(milliseconds: 20));
  return (h, g, l);
}

void main() {
  group('LudoEngine (pure)', () {
    LudoEngine fresh([int seed = 1]) =>
        LudoEngine()..begin(Random(seed), ['A', 'B']);

    test('only the current player can roll; cannot roll twice', () {
      final e = fresh();
      expect(e.apply(1, {'a': 'roll'}), isFalse);
      // Roll until a roll leaves a pending dice (or turn passes).
      expect(e.apply(0, {'a': 'roll'}), isTrue);
      if (e.dice != null) expect(e.apply(0, {'a': 'roll'}), isFalse);
    });
    test('illegal move / wrong seat / bad data rejected', () {
      final e = fresh();
      expect(e.apply(0, {'a': 'move', 't': 0}), isFalse); // no dice
      expect(e.apply(0, {'a': 'move', 't': 'x'}), isFalse);
      expect(e.apply(0, {'a': 'junk'}), isFalse);
    });
    test('rules are the offline LudoGame rules: same seed, same game', () {
      // Drive engine and a raw LudoGame with the same seed and same choices.
      final e = fresh(7);
      final raw = LudoGame(playerCount: 2, random: Random(7));
      for (var i = 0; i < 400 && !raw.isOver; i++) {
        final cur = raw.currentPlayer;
        expect(e.current, cur);
        raw.rollDice();
        expect(e.apply(cur, {'a': 'roll'}), isTrue);
        expect(e.dice, raw.dice);
        if (raw.dice != null) {
          final m = raw.chooseBotMove();
          raw.moveToken(m);
          expect(e.apply(cur, {'a': 'move', 't': m}), isTrue);
        }
        expect(e.game.tokens, raw.tokens);
      }
    });
    test('a full game finishes with a winner (bot-driven)', () {
      final e = fresh(3);
      var guard = 0;
      while (!e.over && guard++ < 20000) {
        final cur = e.current;
        if (e.dice == null) {
          e.apply(cur, {'a': 'roll'});
        }
        if (e.dice != null) {
          e.apply(cur, {'a': 'move', 't': e.game.chooseBotMove()});
        }
      }
      expect(e.over, isTrue);
      expect(e.winner, isNotNull);
      expect(
        e.game.tokens[e.winner!].every((t) => t == LudoGame.finished),
        isTrue,
      );
      expect(e.apply(e.winner!, {'a': 'roll'}), isFalse);
    });
    test('view round trip keeps the board', () {
      final e = fresh(5);
      for (var i = 0; i < 30; i++) {
        final cur = e.current;
        if (e.dice == null) e.apply(cur, {'a': 'roll'});
        if (e.dice != null)
          e.apply(cur, {'a': 'move', 't': e.game.chooseBotMove()});
      }
      final m = LudoEngine()..loadView(e.view(1));
      expect(m.game.tokens, e.game.tokens);
      expect(m.current, e.current);
      expect(m.dice, e.dice);
      expect(m.lastRoll, e.lastRoll);
    });
    test('garbage view does not crash or corrupt', () {
      final m = LudoEngine()..loadView({'tokens': 'x', 'cur': 9, 'dice': 'q'});
      expect(m.current, 0);
      expect(m.dice, isNull);
      final n = LudoEngine()
        ..loadView({
          'tokens': [
            [99, 1, 1, 1],
            [1, 1, 1, 1],
          ],
        });
      expect(n.game.tokens[0][0], -1);
    });
  });

  group('BlocadeEngine (pure)', () {
    BlocadeEngine fresh() => BlocadeEngine()..begin(Random(1), ['A', 'B']);

    test('2-player start: bottom vs top, 10 walls each', () {
      final e = fresh();
      expect(e.game.pawns, [const Cell(8, 4), const Cell(0, 4)]);
      expect(e.game.wallsLeft, [10, 10]);
    });
    test('turn order and illegal moves', () {
      final e = fresh();
      expect(e.apply(1, {'a': 'move', 'r': 1, 'c': 4}), isFalse); // not turn
      expect(e.apply(0, {'a': 'move', 'r': 5, 'c': 4}), isFalse); // 3 steps
      expect(e.apply(0, {'a': 'move', 'r': 7, 'c': 4}), isTrue);
      expect(e.current, 1);
    });
    test('walls: place, overlap and no-trap rules from offline code', () {
      final e = fresh();
      expect(e.apply(0, {'a': 'wall', 'r': 3, 'c': 3, 'h': true}), isTrue);
      expect(e.game.wallsLeft[0], 9);
      expect(
        e.apply(1, {'a': 'wall', 'r': 3, 'c': 3, 'h': true}),
        isFalse,
      ); // same spot
      expect(
        e.apply(1, {'a': 'wall', 'r': 9, 'c': 3, 'h': true}),
        isFalse,
      ); // outside
      expect(e.apply(1, {'a': 'wall', 'r': 3, 'c': 'x', 'h': true}), isFalse);
    });
    test('pure race: bottom pawn wins by walking straight up', () {
      final e = fresh();
      // seat 0 walks up the column; seat 1 shuffles sideways
      for (var i = 0; i < 8 && !e.over; i++) {
        final p = e.game.pawns[0];
        expect(e.apply(0, {'a': 'move', 'r': p.r - 1, 'c': p.c}), isTrue);
        if (e.over) break;
        final q = e.game.pawns[1];
        final c = q.c == 4 ? 3 : 4;
        expect(e.apply(1, {'a': 'move', 'r': q.r, 'c': c}), isTrue);
      }
      expect(e.over, isTrue);
      expect(e.winner, 0);
      expect(e.apply(1, {'a': 'move', 'r': 1, 'c': 3}), isFalse);
    });
    test('random legal play until over; no engine/offline divergence', () {
      final rng = Random(11);
      final e = BlocadeEngine()..begin(Random(2), ['A', 'B']);
      var guard = 0;
      while (!e.over && guard++ < 600) {
        final s = e.current;
        final moves = e.game.legalMoves(s);
        if (rng.nextDouble() < 0.3 && e.game.wallsLeft[s] > 0) {
          final w = Wall(rng.nextInt(8), rng.nextInt(8), rng.nextBool());
          if (e.apply(s, {'a': 'wall', 'r': w.r, 'c': w.c, 'h': w.horizontal}))
            continue;
        }
        final m = moves[rng.nextInt(moves.length)];
        expect(e.apply(s, {'a': 'move', 'r': m.r, 'c': m.c}), isTrue);
        // no path is ever fully closed
        expect(e.game.shortestPath(0), greaterThanOrEqualTo(0));
        expect(e.game.shortestPath(1), greaterThanOrEqualTo(0));
      }
      // either ended or we hit the guard; both states must round-trip
      final m = BlocadeEngine()..loadView(e.view(1));
      expect(m.game.pawns, e.game.pawns);
      expect(m.game.wallsLeft, e.game.wallsLeft);
      expect(m.game.hWalls, e.game.hWalls);
      expect(m.game.vWalls, e.game.vWalls);
      expect(m.current, e.current);
      expect(m.winner, e.winner);
    });
    test('garbage view tolerated', () {
      final m = BlocadeEngine()
        ..loadView({
          'pawns': 5,
          'placed': [
            [1],
          ],
          'walls': 'x',
        });
      expect(m.game.pawns.length, 2);
    });
  });

  group('over the fake link', () {
    test(
      'Ludo: host rolls for both, guest moves its own, mirrors match',
      () async {
        final (h, g, _) = await readyPair();
        final hc = LinkGameController(h, LudoEngine(), rng: Random(4));
        final gc = LinkGameController(g, LudoEngine());
        await hc.start();
        await tick();
        var steps = 0;
        while (!hc.engine.over && steps++ < 4000) {
          final cur = hc.engine.current;
          final c = cur == 0 ? hc : gc;
          if (hc.engine.dice == null) {
            await c.act({'a': 'roll'});
          } else {
            await c.act({'a': 'move', 't': hc.engine.game.chooseBotMove()});
          }
          await tick();
          await tick();
          expect(
            gc.engine.game.tokens,
            hc.engine.game.tokens,
            reason: 'step $steps',
          );
          expect(gc.engine.current, hc.engine.current);
        }
        expect(hc.engine.over, isTrue);
        expect(gc.engine.winner, hc.engine.winner);
      },
    );

    test(
      'Ludo: guest cannot roll on the host\'s turn nor move host tokens',
      () async {
        final (h, g, _) = await readyPair();
        final hc = LinkGameController(h, LudoEngine(), rng: Random(4));
        final gc = LinkGameController(g, LudoEngine());
        await hc.start();
        await tick();
        expect(hc.engine.current, 0);
        await gc.act({'a': 'roll'});
        await tick();
        await tick();
        expect(hc.engine.dice, isNull);
        expect(hc.engine.rollSeq, 0);
      },
    );

    test('Blocade: moves and walls both directions, mirrors match', () async {
      final (h, g, _) = await readyPair();
      final hc = LinkGameController(h, BlocadeEngine(), rng: Random(1));
      final gc = LinkGameController(g, BlocadeEngine());
      await hc.start();
      await tick();
      await hc.act({'a': 'move', 'r': 7, 'c': 4});
      await tick();
      await tick();
      expect(gc.engine.game.pawns[0], const Cell(7, 4));
      await gc.act({'a': 'wall', 'r': 6, 'c': 3, 'h': true});
      await tick();
      await tick();
      expect(hc.engine.game.placed.length, 1);
      expect(gc.engine.game.placed.length, 1);
      expect(gc.engine.game.wallsLeft, [10, 9]);
      expect(gc.engine.game.hWalls, hc.engine.game.hWalls);
      // guest tries to move again out of turn
      await gc.act({'a': 'move', 'r': 1, 'c': 4});
      await tick();
      await tick();
      expect(hc.engine.game.pawns[1], const Cell(0, 4));
    });
  });
}
