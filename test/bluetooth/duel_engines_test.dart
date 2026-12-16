import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/bluetooth/croc_engine.dart';
import 'package:shella/bluetooth/fake_transport.dart';
import 'package:shella/bluetooth/gobblet_engine.dart';
import 'package:shella/bluetooth/link_game_controller.dart';
import 'package:shella/bluetooth/link_session.dart';
import 'package:shella/bluetooth/memory_engine.dart';
import 'package:shella/bluetooth/penguins_engine.dart';
import 'package:shella/bluetooth/seega_engine.dart';
import 'package:shella/games/offline/pass_rule.dart';
import 'package:shella/games/offline/penguins_logic.dart';

Future<void> tick() => Future<void>.delayed(const Duration(milliseconds: 2));

Future<(LinkSession, LinkSession)> pair() async {
  final l = FakeLink();
  final h = LinkSession(l.a, myName: 'Aboud');
  final g = LinkSession(l.b, myName: 'Sara');
  await h.host();
  await g.search();
  await tick();
  await g.join(g.rooms.single);
  await Future<void>.delayed(const Duration(milliseconds: 20));
  return (h, g);
}

void main() {
  group('Gobblet', () {
    GobbletEngine f() => GobbletEngine()..begin(Random(1), ['A', 'B']);
    bool put(GobbletEngine e, int seat, int size, int r, int c) =>
        e.apply(seat, {'a': 'pick', 's': size}) &&
        e.apply(seat, {'a': 'tap', 'r': r, 'c': c});

    test('turns, hand counts, cannot place without picking', () {
      final e = f();
      expect(e.apply(0, {'a': 'tap', 'r': 0, 'c': 0}), isFalse);
      expect(e.apply(1, {'a': 'pick', 's': 0}), isFalse);
      expect(put(e, 0, 0, 0, 0), isTrue);
      expect(e.inventory[0], [2, 3, 3]);
      expect(e.currentSeat, 1);
    });
    test('bigger covers smaller, equal or smaller cannot', () {
      final e = f();
      put(e, 0, 1, 1, 1); // red medium centre
      e.apply(1, {'a': 'pick', 's': 1});
      e.apply(1, {'a': 'tap', 'r': 1, 'c': 1}); // equal: dropped
      expect(e.board[1][1], [12]);
      expect(e.currentSeat, 1); // still blue's turn
      expect(put(e, 1, 2, 1, 1), isTrue); // large covers medium
      expect(e.board[1][1], [12, 23]);
    });
    test('covering breaks a line; only tops count', () {
      final e = f();
      put(e, 0, 0, 0, 0);
      put(e, 1, 0, 1, 0);
      put(e, 0, 0, 0, 1);
      put(e, 1, 1, 0, 2); // blue medium on the top row
      put(e, 0, 1, 1, 1);
      put(e, 1, 1, 1, 2);
      expect(e.over, isFalse);
    });
    test('win on a line of tops; no moves after', () {
      final e = f();
      put(e, 0, 0, 0, 0);
      put(e, 1, 0, 1, 0);
      put(e, 0, 0, 0, 1);
      put(e, 1, 0, 1, 1);
      put(e, 0, 0, 0, 2);
      expect(e.over, isTrue);
      expect(e.winnerPlayer, 1);
      expect(e.apply(1, {'a': 'pick', 's': 1}), isFalse);
    });
    test('view round trip', () {
      final e = f();
      put(e, 0, 2, 2, 2);
      final m = GobbletEngine()..loadView(e.view(1));
      expect(m.board[2][2], [13]);
      expect(m.current, 2);
      expect(m.inventory[0], [3, 3, 2]);
    });
    test('random games always end, the mover is never stuck (pass rule)', () {
      final rng = Random(5);
      var stuck = 0;
      for (var g = 0; g < 200; g++) {
        final e = GobbletEngine()..begin(rng, ['A', 'B']);
        var n = 0;
        while (!e.over && n++ < 400) {
          final s = e.currentSeat;
          final legal = <(int, int, int)>[];
          for (var z = 0; z < 3; z++) {
            if (e.inventory[s][z] == 0) continue;
            for (var r = 0; r < 3; r++) {
              for (var c = 0; c < 3; c++) {
                final t = e.top(r, c);
                if (t == null || z + 1 > t % 10) legal.add((z, r, c));
              }
            }
          }
          if (legal.isEmpty) {
            stuck++;
            break;
          }
          final m = legal[rng.nextInt(legal.length)];
          expect(e.apply(s, {'a': 'pick', 's': m.$1}), isTrue);
          expect(e.apply(s, {'a': 'tap', 'r': m.$2, 'c': m.$3}), isTrue);
        }
        expect(e.over, isTrue);
      }
      expect(
        stuck,
        0,
        reason: 'pass rule: a mover is never left without a legal move',
      );
    });
  });

  group('Seega', () {
    SeegaEngine f() => SeegaEngine()..begin(Random(1), ['A', 'B']);
    test('placement alternates, occupied cell rejected, then sliding', () {
      final e = f();
      expect(e.apply(0, {'a': 'tap', 'i': 0}), isTrue);
      expect(e.apply(1, {'a': 'tap', 'i': 0}), isFalse);
      expect(e.apply(0, {'a': 'tap', 'i': 1}), isFalse); // not turn
      for (final (s, i) in [(1, 8), (0, 2), (1, 7), (0, 5), (1, 6)]) {
        expect(e.apply(s, {'a': 'tap', 'i': i}), isTrue);
      }
      // 0,2,5 red; 8,7,6 blue. Bottom row blue = win at the 6th placement.
      expect(e.winnerPlayer, 2);
    });
    test('win by line during placement for red', () {
      final e = f();
      for (final (s, i) in [(0, 0), (1, 3), (0, 1), (1, 4), (0, 2)]) {
        e.apply(s, {'a': 'tap', 'i': i});
      }
      expect(e.winnerPlayer, 1);
    });
    test('movement: select own stone, slide to adjacent empty only', () {
      final e = f();
      for (final (s, i) in [(0, 0), (1, 1), (0, 5), (1, 3), (0, 7), (1, 8)]) {
        e.apply(s, {'a': 'tap', 'i': i});
      }
      expect(e.placement, isFalse);
      expect(e.apply(0, {'a': 'tap', 'i': 1}), isFalse); // not own
      expect(e.apply(0, {'a': 'tap', 'i': 0}), isTrue); // select
      expect(e.selected, 0);
      expect(
        e.apply(0, {'a': 'tap', 'i': 4}),
        isFalse,
      ); // diagonal, not adjacent
      expect(e.apply(0, {'a': 'tap', 'i': 6}), isFalse); // far
      expect(e.board[0], 1);
    });
    test('view round trip', () {
      final e = f();
      e.apply(0, {'a': 'tap', 'i': 4});
      final m = SeegaEngine()..loadView(e.view(1));
      expect(m.board, e.board);
      expect(m.current, 2);
    });
  });

  group('Memory', () {
    MemoryEngine f([int seed = 1]) =>
        MemoryEngine()..begin(Random(seed), ['A', 'B']);
    test('guest view never contains hidden faces', () {
      final e = f();
      final v = e.view(1);
      expect((v['shown'] as List).every((x) => x == null), isTrue);
      expect(v.toString().contains('🍕'), isFalse);
      e.apply(0, {'a': 'flip', 'i': 3});
      expect((e.view(1)['shown'] as List).where((x) => x != null).length, 1);
    });
    test('match scores and keeps the turn; mismatch waits then passes', () {
      final e = f();
      final faces = e.debugFaces;
      int pairOf(int i) => [
        for (var j = 0; j < 16; j++)
          if (j != i && faces[j] == faces[i]) j,
      ].single;
      e.apply(0, {'a': 'flip', 'i': 0});
      e.apply(0, {'a': 'flip', 'i': pairOf(0)});
      expect(e.scores, [1, 0]);
      expect(e.turn, 0);
      final other = [
        for (var j = 0; j < 16; j++)
          if (!e.matched[j]) j,
      ];
      final a = other.first;
      final b = other.firstWhere((j) => faces[j] != faces[a]);
      e.apply(0, {'a': 'flip', 'i': a});
      e.apply(0, {'a': 'flip', 'i': b});
      expect(e.busy, isTrue);
      expect(e.apply(0, {'a': 'flip', 'i': other.last}), isFalse); // locked
      expect(e.apply(1, {'a': 'flip', 'i': other.last}), isFalse);
      expect(e.apply(1, {'a': 'hide'}), isTrue);
      expect(e.turn, 1);
      expect(e.shown[a], isNull);
    });
    test('full game ends, scores add up to 8', () {
      final e = f(3);
      final faces = e.debugFaces;
      var guard = 0;
      while (!e.over && guard++ < 100) {
        final i = e.matched.indexOf(false);
        final j = [
          for (var k = 0; k < 16; k++)
            if (k != i && faces[k] == faces[i]) k,
        ].single;
        e.apply(e.turn, {'a': 'flip', 'i': i});
        e.apply(e.turn, {'a': 'flip', 'i': j});
      }
      expect(e.over, isTrue);
      expect(e.scores.reduce((a, b) => a + b), 8);
    });
    test('flipping a face-up or out-of-range card is rejected', () {
      final e = f();
      e.apply(0, {'a': 'flip', 'i': 2});
      expect(e.apply(0, {'a': 'flip', 'i': 2}), isFalse);
      expect(e.apply(0, {'a': 'flip', 'i': 99}), isFalse);
    });
  });

  group('Croc', () {
    test('only current seat pulls a standing tooth; chomp ends the match', () {
      final e = CrocEngine()..begin(Random(2), ['A', 'B']);
      expect(e.apply(1, {'a': 'pull', 't': 0}), isFalse);
      expect(e.apply(0, {'a': 'pull', 't': 99}), isFalse);
      var guard = 0;
      while (!e.over && guard++ < 50) {
        final t = e.game.standing.first;
        expect(e.apply(e.current, {'a': 'pull', 't': t}), isTrue);
      }
      expect(e.over, isTrue);
      expect(e.game.winner, isNotNull);
      expect(e.game.eliminated.length, 1);
    });
    test('view never carries the sore tooth; mirror matches', () {
      final e = CrocEngine()..begin(Random(2), ['A', 'B']);
      expect(e.view(1).containsKey('sore'), isFalse);
      e.apply(0, {
        'a': 'pull',
        't': e.game.standing.firstWhere((t) => t != e.game.soreTooth),
      });
      final m = CrocEngine()..loadView(e.view(1));
      expect(m.game.pulled, e.game.pulled);
      expect(m.current, e.current);
    });
  });

  group('Penguins', () {
    test('host simulation equals the offline PenguinDuel physics', () {
      final e = PenguinsEngine()..begin(Random(1), ['A', 'B']);
      final ref = PenguinDuel();
      final out = PenguinsEngine.simulate(ref, 45, 0.7);
      expect(e.apply(0, {'a': 'shoot', 'ang': 45.0, 'pow': 0.7}), isTrue);
      expect(e.shotOutcome, out);
      expect(e.duel.turn, ref.turn);
      expect(e.duel.winner, ref.winner);
    });
    test('wrong seat and bad numbers rejected; berg blocks a flat shot', () {
      final e = PenguinsEngine()..begin(Random(1), ['A', 'B']);
      expect(e.apply(1, {'a': 'shoot', 'ang': 45, 'pow': 0.5}), isFalse);
      expect(e.apply(0, {'a': 'shoot', 'ang': 'x', 'pow': 0.5}), isFalse);
      expect(e.apply(0, {'a': 'shoot', 'ang': 0.0, 'pow': 1.0}), isTrue);
      expect(e.shotOutcome, 'berg');
      expect(e.turn, 1);
    });
    test('a full match ends when someone hits (perfect aim exists)', () {
      final e = PenguinsEngine()..begin(Random(1), ['A', 'B']);
      var guard = 0;
      while (!e.over && guard++ < 300) {
        final d = PenguinDuel()..turn = e.turn;
        // sweep powers at 45 degrees and take a hit if one exists
        double best = 0.5;
        for (var p = 0.15; p <= 1.0; p += 0.01) {
          final s = PenguinDuel()..turn = e.turn;
          if (PenguinsEngine.simulate(s, 45, p) == 'hit') {
            best = p;
            break;
          }
        }
        expect(d.winner, isNull);
        e.apply(e.turn, {'a': 'shoot', 'ang': 45.0, 'pow': best});
      }
      expect(e.over, isTrue);
    });
    test('view round trip', () {
      final e = PenguinsEngine()..begin(Random(1), ['A', 'B']);
      e.apply(0, {'a': 'shoot', 'ang': 40.0, 'pow': 0.6});
      final m = PenguinsEngine()..loadView(e.view(1));
      expect(m.turn, e.turn);
      expect(m.shotSeq, 1);
      expect(m.shotOutcome, e.shotOutcome);
    });
  });

  group('over the fake link', () {
    test('Gobblet full game with mirror equality', () async {
      final (h, g) = await pair();
      final hc = LinkGameController(h, GobbletEngine(), rng: Random(1));
      final gc = LinkGameController(g, GobbletEngine());
      await hc.start();
      await tick();
      final moves = [
        (0, 0, 0, 0),
        (1, 0, 1, 0),
        (0, 0, 0, 1),
        (1, 0, 1, 1),
        (0, 0, 0, 2),
      ];
      for (final (seat, size, r, c) in moves) {
        final ctl = seat == 0 ? hc : gc;
        await ctl.act({'a': 'pick', 's': size});
        await tick();
        await tick();
        await ctl.act({'a': 'tap', 'r': r, 'c': c});
        await tick();
        await tick();
        expect(gc.engine.board, hc.engine.board);
      }
      expect(gc.engine.over, isTrue);
      expect(gc.engine.winnerPlayer, 1);
    });

    test('Memory: guest never learns hidden faces, full game scores', () async {
      final (h, g) = await pair();
      final hc = LinkGameController(h, MemoryEngine(), rng: Random(7));
      final gc = LinkGameController(g, MemoryEngine());
      await hc.start();
      await tick();
      expect(gc.engine.shown.every((x) => x == null), isTrue);
      final faces = hc.engine.debugFaces;
      var guard = 0;
      while (!hc.engine.over && guard++ < 50) {
        final i = hc.engine.matched.indexOf(false);
        final j = [
          for (var k = 0; k < 16; k++)
            if (k != i && faces[k] == faces[i]) k,
        ].single;
        final ctl = hc.engine.turn == 0 ? hc : gc;
        await ctl.act({'a': 'flip', 'i': i});
        await tick();
        await tick();
        await ctl.act({'a': 'flip', 'i': j});
        await tick();
        await tick();
      }
      expect(gc.engine.over, isTrue);
      expect(gc.engine.scores, hc.engine.scores);
      expect(gc.engine.scores.reduce((a, b) => a + b), 8);
    });

    test('Penguins: guest shoots on its turn, both mirrors agree', () async {
      final (h, g) = await pair();
      final hc = LinkGameController(h, PenguinsEngine(), rng: Random(1));
      final gc = LinkGameController(g, PenguinsEngine());
      await hc.start();
      await tick();
      await gc.act({'a': 'shoot', 'ang': 45.0, 'pow': 0.5}); // not guest's turn
      await tick();
      await tick();
      expect(hc.engine.shotSeq, 0);
      await hc.act({'a': 'shoot', 'ang': 0.0, 'pow': 1.0});
      await tick();
      await tick();
      expect(gc.engine.shotSeq, 1);
      expect(gc.engine.turn, hc.engine.turn);
      await gc.act({'a': 'shoot', 'ang': 45.0, 'pow': 0.6});
      await tick();
      await tick();
      expect(hc.engine.shotSeq, 2);
      expect(gc.engine.shotSeq, 2);
    });

    test('Croc and Seega over the link', () async {
      final (h, g) = await pair();
      final hc = LinkGameController(h, CrocEngine(), rng: Random(2));
      final gc = LinkGameController(g, CrocEngine());
      await hc.start();
      await tick();
      var guard = 0;
      while (!hc.engine.over && guard++ < 30) {
        final ctl = hc.engine.current == 0 ? hc : gc;
        await ctl.act({'a': 'pull', 't': hc.engine.game.standing.first});
        await tick();
        await tick();
        expect(gc.engine.game.pulled, hc.engine.game.pulled);
      }
      expect(gc.engine.over, isTrue);
      expect(gc.engine.game.winner, hc.engine.game.winner);

      final (h2, g2) = await pair();
      final sh = LinkGameController(h2, SeegaEngine(), rng: Random(1));
      final sg = LinkGameController(g2, SeegaEngine());
      await sh.start();
      await tick();
      for (final (s, i) in [(0, 0), (1, 3), (0, 1), (1, 4), (0, 2)]) {
        await (s == 0 ? sh : sg).act({'a': 'tap', 'i': i});
        await tick();
        await tick();
      }
      expect(sg.engine.winnerPlayer, 1);
    });
  });

  group('Pass rule (shared with offline)', () {
    test('PassRule gobblet', () {
      expect(PassRule.gobbletCanMove([1, 0, 0], List.filled(9, 1)), isFalse);
      expect(PassRule.gobbletCanMove([0, 0, 1], List.filled(9, 1)), isTrue);
      expect(
        PassRule.gobbletCanMove([1, 0, 0], [1, 1, 1, 1, 1, 1, 1, 1, 0]),
        isTrue,
      );
    });
    test('PassRule seega', () {
      expect(
        PassRule.seegaCanMove([2, 2, 1, 1, 0, 1, 0, 0, 0], 2, false),
        isTrue,
      );
      expect(
        PassRule.seegaCanMove([2, 2, 1, 1, 1, 1, 0, 0, 0], 2, false),
        isFalse,
      );
      expect(
        PassRule.seegaCanMove([2, 2, 1, 1, 1, 1, 0, 0, 0], 1, false),
        isTrue,
      );
      expect(PassRule.seegaCanMove(List.filled(9, 1), 1, true), isFalse);
    });
    test('gobblet: stuck opponent is skipped and the view carries it', () {
      final e = GobbletEngine()..begin(Random(1), ['A', 'B']);
      e.board = [
        for (var r = 0; r < 3; r++)
          [
            for (var c = 0; c < 3; c++)
              <int>[
                ([1, 3, 4, 6].contains(r * 3 + c) ? 10 : 20) + 1,
              ],
          ],
      ];
      e.board[2][2] = <int>[];
      e.inventory = [
        [1, 0, 1],
        [2, 0, 0],
      ];
      expect(e.apply(0, {'a': 'pick', 's': 0}), isTrue);
      expect(e.apply(0, {'a': 'tap', 'r': 2, 'c': 2}), isTrue);
      expect(e.over, isFalse);
      expect(e.current, 1, reason: 'blue has no move, red plays again');
      expect(e.passedSeat, 1);
      final g = GobbletEngine()..loadView(e.view(1));
      expect(g.passedSeat, 1);
      // red's next real move clears the notice
      expect(e.apply(0, {'a': 'pick', 's': 2}), isTrue);
      expect(e.apply(0, {'a': 'tap', 'r': 0, 'c': 0}), isTrue);
    });
    test('gobblet: both stuck is a draw', () {
      final e = GobbletEngine()..begin(Random(1), ['A', 'B']);
      e.board = [
        for (var r = 0; r < 3; r++)
          [
            for (var c = 0; c < 3; c++)
              <int>[
                ([1, 3, 4, 6].contains(r * 3 + c) ? 10 : 20) + 1,
              ],
          ],
      ];
      e.board[2][2] = <int>[];
      e.inventory = [
        [1, 0, 0],
        [2, 0, 0],
      ];
      e.apply(0, {'a': 'pick', 's': 0});
      e.apply(0, {'a': 'tap', 'r': 2, 'c': 2});
      expect(e.over, isTrue);
      expect(e.winnerPlayer, isNull);
    });
    test('seega: stuck slider is skipped', () {
      final e = SeegaEngine()..begin(Random(1), ['A', 'B']);
      e.board = [2, 2, 1, 1, 0, 1, 0, 0, 0];
      e.placement = false;
      e.current = 1;
      expect(e.apply(0, {'a': 'tap', 'i': 5}), isTrue);
      expect(e.apply(0, {'a': 'tap', 'i': 4}), isTrue);
      expect(e.over, isFalse);
      expect(e.passedSeat, 1);
      expect(e.current, 1);
      final g = SeegaEngine()..loadView(e.view(0));
      expect(g.passedSeat, 1);
    });
    test('seega: nobody can move is a draw', () {
      final e = SeegaEngine()..begin(Random(1), ['A', 'B']);
      e.board = [2, 1, 2, 1, 1, 2, 1, 2, 0];
      e.placement = true;
      e.placed1 = 2;
      e.placed2 = 3;
      e.current = 1;
      expect(e.apply(0, {'a': 'tap', 'i': 8}), isTrue);
      expect(e.drawn, isTrue);
      expect(e.over, isTrue);
      expect(SeegaEngine()..loadView(e.view(0)), isA<SeegaEngine>());
      expect((SeegaEngine()..loadView(e.view(0))).drawn, isTrue);
    });
  });
}
