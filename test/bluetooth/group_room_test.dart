import 'dart:async';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/bluetooth/bus_complete_engine.dart';
import 'package:shella/bluetooth/link_engine.dart';
import 'package:shella/bluetooth/link_game_controller.dart';
import 'package:shella/bluetooth/link_hub.dart';
import 'package:shella/bluetooth/link_hub_controller.dart';
import 'package:shella/bluetooth/link_session.dart';
import 'package:shella/bluetooth/most_likely_engine.dart';
import 'package:shella/bluetooth/ranking_engine.dart';
import 'package:shella/bluetooth/auction_engine.dart';
import 'package:shella/bluetooth/bluff_engine.dart';
import 'package:shella/bluetooth/first_letter_engine.dart';
import 'package:shella/bluetooth/secret_number_engine.dart';
import 'package:shella/bluetooth/spy_engine.dart';
import 'package:shella/bluetooth/travel_bag_engine.dart';
import 'package:shella/bluetooth/truth_or_lie_engine.dart';
import 'package:shella/bluetooth/word_chain_engine.dart';
import 'package:shella/bluetooth/word_story_engine.dart';
import 'package:shella/bluetooth/would_rather_engine.dart';

import 'star_fake.dart';

Future<void> settle() async {
  for (var i = 0; i < 8; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// A group room over the in-memory star, for any engine. Simulation only.
class Room<E extends LinkEngine> {
  Room(this.make, {this.min = 2, this.max = 4});
  final E Function() make;
  final int min;
  final int max;
  final net = StarNet();
  late final LinkHub hub;
  late final LinkHubController<E> host;
  final sessions = <LinkSession>[];
  final guests = <LinkGameController<E>>[];
  final nodes = <StarNode>[];

  Future<void> open(int guestCount) async {
    hub = LinkHub(net.node('H'), myName: 'هوست', maxGuests: max - 1);
    host = LinkHubController(hub, make(), rng: Random(7))..minPlayers = min;
    await hub.host();
    for (var i = 1; i <= guestCount; i++) {
      await add('ضيف$i', 'G$i');
    }
  }

  Future<LinkGameController<E>> add(String name, String nodeId) async {
    final node = net.node(nodeId);
    nodes.add(node);
    final s = LinkSession(node, myName: name);
    sessions.add(s);
    final c = LinkGameController(s, make());
    guests.add(c);
    await s.search();
    await s.join(s.rooms.first);
    await settle();
    return c;
  }

  SeatedLinkGame<E> phone(int seat) => seat == 0 ? host : guests[seat - 1];
  int get n => guests.length + 1;
}

void main() {
  for (final guestCount in [1, 3]) {
    final n = guestCount + 1;

    test(
      'bus complete, $n phones: start, hidden answers, three rounds',
      () async {
        final r = Room(BusCompleteEngine.new);
        await r.open(guestCount);
        expect(r.host.canStart, isTrue);
        await r.host.start();
        await settle();
        for (final g in r.guests) {
          expect(g.started, isTrue);
        }
        for (var round = 0; round < 3; round++) {
          final e0 = r.host.engine;
          Map<String, String> words(String w) => {
            for (final c in e0.cats) c: w,
          };
          final l = e0.letter;
          await r.phone(1).act({
            'a': 'submit',
            'round': round,
            'answers': words('${l}س'),
          });
          await settle();
          // Phone 2..n-1 must not see seat 1's answers; seat 0's host engine
          // holds them (it is the referee) but the guests never get them.
          for (var s = 2; s < n; s++) {
            expect(r.phone(s).engine.answers[1], isEmpty);
            expect(r.phone(s).engine.done[1], isTrue);
          }
          for (var s = 0; s < n; s++) {
            if (s == 1) continue;
            await r.phone(s).act({
              'a': 'submit',
              'round': round,
              'answers': words('${l}ص'),
            });
            await settle();
          }
          for (var s = 0; s < n; s++) {
            expect(r.phone(s).engine.phase, 'results', reason: 'seat $s');
          }
          // Everyone sees seat 1's answer after the round closed.
          expect(r.phone(n - 1).engine.answers[1].values.first, '${l}س');
          await r.host.act({'a': 'next', 'round': round});
          await settle();
        }
        for (var s = 0; s < n; s++) {
          expect(r.phone(s).engine.over, isTrue);
        }
        // with two phones both words are unique; with four, three share one
        if (n == 2) {
          expect(r.host.engine.totals, [180, 180]);
        } else {
          expect(r.host.engine.totals[1], 180);
          expect(r.host.engine.totals[0], 90);
        }
      },
    );

    test(
      'ranking, $n phones: the answer never reaches a guest early',
      () async {
        final r = Room(RankingEngine.new);
        await r.open(guestCount);
        await r.host.start();
        await settle();
        for (var round = 0; round < 3; round++) {
          for (final g in r.guests) {
            expect(g.engine.truth, isEmpty, reason: 'no answer before close');
          }
          final truth = List.of(r.host.engine.truth);
          await r.host.act({'a': 'submit', 'round': round, 'order': truth});
          for (var s = 1; s < n; s++) {
            await r.phone(s).act({
              'a': 'submit',
              'round': round,
              'order': r.phone(s).engine.shuffled,
            });
          }
          await settle();
          for (var s = 0; s < n; s++) {
            expect(r.phone(s).engine.phase, 'results');
            expect(r.phone(s).engine.truth, truth);
          }
          expect(
            r.host.engine.roundPts[0],
            greaterThan(r.host.engine.roundPts[n - 1]),
          );
          await r.host.act({'a': 'next', 'round': round});
          await settle();
        }
        for (var s = 0; s < n; s++) {
          expect(r.phone(s).engine.over, isTrue);
        }
        expect(r.guests.last.engine.winners, [0]);
      },
    );

    test(
      'would you rather, $n phones: choices hidden until everyone voted',
      () async {
        final r = Room(WouldRatherEngine.new);
        await r.open(guestCount);
        await r.host.start();
        await settle();
        for (var round = 0; round < WouldRatherEngine.rounds; round++) {
          await r.host.act({'a': 'vote', 'round': round, 'pick': 0});
          await settle();
          for (var s = 1; s < n; s++) {
            expect(r.phone(s).engine.revealed, isFalse);
            expect(r.phone(s).engine.votes[0], -3);
          }
          for (var s = 1; s < n; s++) {
            await r.phone(s).act({'a': 'vote', 'round': round, 'pick': 1});
            await settle();
          }
          for (var s = 0; s < n; s++) {
            expect(r.phone(s).engine.revealed, isTrue);
            expect(r.phone(s).engine.votes[0], 0);
          }
          await r.host.act({'a': 'next', 'round': round});
          await settle();
        }
        expect(r.guests.last.engine.over, isTrue);
      },
    );

    test('most likely, $n phones: picks hidden until everyone voted', () async {
      final r = Room(MostLikelyEngine.new);
      await r.open(guestCount);
      await r.host.start();
      await settle();
      for (var round = 0; round < MostLikelyEngine.rounds; round++) {
        await r.host.act({'a': 'vote', 'round': round, 'pick': 1});
        await settle();
        for (var s = 1; s < n; s++) {
          expect(r.phone(s).engine.revealed, isFalse);
          expect(r.phone(s).engine.votes[0], -3);
        }
        for (var s = 1; s < n; s++) {
          await r.phone(s).act({'a': 'vote', 'round': round, 'pick': 0});
          await settle();
        }
        for (var s = 0; s < n; s++) {
          expect(r.phone(s).engine.revealed, isTrue, reason: 'seat $s');
          expect(r.phone(s).engine.votes[0], 1);
          expect(r.phone(s).engine.tally[1], 1);
        }
        await r.host.act({'a': 'next', 'round': round});
        await settle();
      }
      expect(r.guests.last.engine.over, isTrue);
    });

    test(
      'word story, $n phones: turns pass and the story grows everywhere',
      () async {
        final r = Room(WordStoryEngine.new);
        await r.open(guestCount);
        await r.host.start();
        await settle();
        for (var i = 0; i < 5; i++) {
          final seat = i % n;
          await r.phone(seat).act({'a': 'word', 'word': 'كلمة$i'});
          await settle();
          for (var s = 0; s < n; s++) {
            expect(r.phone(s).engine.words.length, i + 1, reason: 'seat $s');
            expect(r.phone(s).engine.seatOnTurn, (i + 1) % n);
          }
        }
        // A phone that is not on turn cannot push a word into the room.
        final off = (5 % n + 1) % n;
        await r.phone(off).act({'a': 'word', 'word': 'غرغ'});
        await settle();
        expect(r.host.engine.words.length, 5);
      },
    );

    test(
      'word chain, $n phones: the chain is identical on every phone',
      () async {
        final r = Room(WordChainEngine.new);
        await r.open(guestCount);
        await r.host.start();
        await settle();
        for (var i = 0; i < n * WordChainEngine.turnsEach; i++) {
          final w = r.host.engine.need + String.fromCharCode(0x0628 + i);
          await r.phone(i % n).act({'a': 'word', 'word': w});
          await settle();
          for (var s = 0; s < n; s++) {
            expect(r.phone(s).engine.chain.length, i + 2, reason: 'seat $s');
            expect(r.phone(s).engine.chain.last, w);
          }
        }
        for (var s = 0; s < n; s++) {
          expect(r.phone(s).engine.over, isTrue);
        }
      },
    );

    test(
      'first letter, $n phones: the drawn letter reaches every phone',
      () async {
        final r = Room(FirstLetterEngine.new);
        await r.open(guestCount);
        await r.host.start();
        await settle();
        var k = 0;
        for (var round = 0; round < FirstLetterEngine.roundsEach; round++) {
          for (var s = 0; s < n; s++) {
            expect(r.phone(s).engine.letter, r.host.engine.letter);
            final w = r.host.engine.letter + String.fromCharCode(0x0628 + k++);
            await r.phone(s).act({'a': 'word', 'word': w});
            await settle();
            for (var g = 0; g < n; g++) {
              expect(
                r.phone(g).engine.said.contains(w),
                isTrue,
                reason: 'seat $g',
              );
            }
          }
        }
        for (var s = 0; s < n; s++) {
          expect(r.phone(s).engine.over, isTrue);
        }
      },
    );

    test(
      'bluff, $n phones: nobody sees the truth before the vote closes',
      () async {
        final r = Room(BluffEngine.new);
        await r.open(guestCount);
        await r.host.start();
        await settle();
        for (var s = 0; s < n; s++) {
          await r.phone(s).act({'a': 'fake', 'round': 0, 'text': 'خدعة$s'});
          await settle();
          for (var g = 1; g < n; g++) {
            expect(r.phone(g).engine.truthText, isEmpty);
            if (s < n - 1) expect(r.phone(g).engine.options, isEmpty);
          }
        }
        final ti = r.host.engine.options.indexOf(r.host.engine.truthText);
        expect(ti, greaterThanOrEqualTo(0));
        for (var g = 1; g < n; g++) {
          expect(r.phone(g).engine.options.length, n + 1);
          expect(r.phone(g).engine.truthText, isEmpty);
        }
        for (var s = 0; s < n; s++) {
          await r.phone(s).act({'a': 'vote', 'round': 0, 'pick': ti});
          await settle();
        }
        for (var s = 0; s < n; s++) {
          expect(r.phone(s).engine.phase, 'results');
          expect(r.phone(s).engine.scores[s], 2);
          expect(r.phone(s).engine.truthText, r.host.engine.truthText);
        }
      },
    );

    test(
      'travel bag, $n phones: the bag hides on the phone on turn only',
      () async {
        final r = Room(TravelBagEngine.new);
        await r.open(guestCount);
        await r.host.start();
        await settle();
        for (var t = 0; t < n * TravelBagEngine.turnsEach; t++) {
          final seat = r.host.engine.seatOnTurn;
          // The host holds the real bag and is the referee; what matters is
          // what each phone is allowed to see, and that comes from the view.
          expect(r.host.engine.view(0)['hidden'], seat == 0, reason: 'turn $t');
          for (var s = 1; s < n; s++) {
            expect(
              r.phone(s).engine.hidden,
              s == seat,
              reason: 'seat $s on turn $t',
            );
          }
          final text = [...r.host.engine.bag, 'حاجة$t'].join('، ');
          await r.phone(seat).act({'a': 'recall', 'text': text});
          await settle();
          for (var s = 0; s < n; s++) {
            expect(r.phone(s).engine.bag.length, t + 2, reason: 'seat $s');
          }
        }
        for (var s = 0; s < n; s++) {
          expect(r.phone(s).engine.over, isTrue);
        }
      },
    );

    test(
      'secret number, $n phones: the number stays on the picker phone',
      () async {
        final r = Room(SecretNumberEngine.new);
        await r.open(guestCount);
        await r.host.start();
        await settle();
        await r.host.act({'a': 'set', 'round': 0, 'value': 42});
        await settle();
        expect(r.host.engine.secret, 42);
        for (var s = 1; s < n; s++) {
          expect(r.phone(s).engine.secret, 0, reason: 'seat $s');
          expect(r.phone(s).engine.phase, 'guess');
        }
        final seat = r.host.engine.seatOnTurn;
        await r.phone(seat).act({'a': 'guess', 'round': 0, 'value': 10});
        await settle();
        for (var s = 0; s < n; s++) {
          expect(r.phone(s).engine.low, 11, reason: 'seat $s');
        }
        await r.phone(r.host.engine.seatOnTurn).act({
          'a': 'guess',
          'round': 0,
          'value': 42,
        });
        await settle();
        for (var s = 0; s < n; s++) {
          expect(r.phone(s).engine.phase, 'results');
          expect(r.phone(s).engine.secret, 42, reason: 'seat $s at the end');
        }
      },
    );

    test(
      'truth or lie, $n phones: no answer reaches a phone before the vote',
      () async {
        final r = Room(TruthOrLieEngine.new);
        await r.open(guestCount);
        await r.host.start();
        await settle();
        for (var s = 1; s < n; s++) {
          expect(r.phone(s).engine.explainText, isEmpty);
          expect(r.phone(s).engine.revealed, isFalse);
        }
        for (var s = 0; s < n; s++) {
          await r.phone(s).act({'a': 'vote', 'round': 0, 'pick': 1});
          await settle();
          if (s < n - 1) {
            for (var g = 1; g < n; g++) {
              expect(r.phone(g).engine.revealed, isFalse, reason: 'seat $g');
            }
          }
        }
        expect(r.host.engine.revealed, isTrue);
        expect(r.host.engine.explainText, isNotEmpty);
        for (var s = 1; s < n; s++) {
          // The explanation is the answer: it only exists on a phone after the
          // vote closed.
          expect(r.phone(s).engine.revealed, isTrue);
          expect(r.phone(s).engine.explainText, isNotEmpty);
        }
      },
    );

    test(
      'auction, $n phones: worth and bids land together at the hammer',
      () async {
        final r = Room(AuctionEngine.new);
        await r.open(guestCount);
        await r.host.start();
        await settle();
        for (var s = 0; s < n; s++) {
          await r.phone(s).act({'a': 'bid', 'round': 0, 'bid': s});
          await settle();
          if (s < n - 1) {
            for (var g = 1; g < n; g++) {
              expect(
                r.phone(g).engine.bids.every((b) => b < 0),
                isTrue,
                reason: 'seat $g',
              );
              expect(r.phone(g).engine.phase, 'bid');
            }
          }
        }
        for (var s = 0; s < n; s++) {
          expect(r.phone(s).engine.phase, 'results');
          expect(r.phone(s).engine.value, r.host.engine.value);
          expect(r.phone(s).engine.bids.length, n);
        }
        expect(r.guests.last.engine.winner, n - 1);
      },
    );

    if (n >= 3) {
      test(
        'spy, $n phones: the word reaches every phone except the spy',
        () async {
          final r = Room(SpyEngine.new, min: 3);
          await r.open(guestCount);
          await r.host.start();
          await settle();
          final spy = r.host.engine.spySeat;
          for (var s = 0; s < n; s++) {
            expect(r.phone(s).engine.isSpy, s == spy, reason: 'seat $s');
            expect(
              r.phone(s).engine.word,
              s == spy ? '' : r.host.engine.wordText,
            );
          }
          for (var s = 0; s < n; s++) {
            await r.phone(s).act({'a': 'clue', 'round': 0, 'text': 'كلمة$s'});
            await settle();
          }
          expect(r.host.engine.phase, 'vote');
          for (var s = 1; s < n; s++) {
            // The host is the referee and holds the truth; no guest does.
            expect(
              r.phone(s).engine.spySeat,
              -1,
              reason: 'still secret on seat $s',
            );
          }
          for (var s = 0; s < n; s++) {
            final pick = s == spy ? (spy + 1) % n : spy;
            await r.phone(s).act({'a': 'vote', 'round': 0, 'pick': pick});
            await settle();
          }
          for (var s = 0; s < n; s++) {
            expect(r.phone(s).engine.phase, 'results');
            expect(r.phone(s).engine.spyCaught, 1);
            expect(r.phone(s).engine.spySeat, spy);
          }
        },
      );
    }
  }

  test(
    'a room of three can start with two phones in and refuses a gap',
    () async {
      final r = Room(BusCompleteEngine.new);
      await r.open(2);
      expect(r.host.canStart, isTrue);
      r.nodes[0].gone(); // seat 1 leaves for good before the start
      await settle();
      expect(
        r.host.canStart,
        isFalse,
        reason: 'seat 1 is empty, seat 2 is not',
      );
      await r.host.start();
      expect(r.host.started, isFalse);
      // The same friend comes back and the room can start again.
      await r.add('ضيف1', 'G1b');
      expect(r.host.canStart, isTrue);
    },
  );

  test('الخط قطع: الضيف بيرجع لوحده على نفس الكرسي بنفس إجاباته', () async {
    final r = Room(BusCompleteEngine.new);
    await r.open(3);
    await r.host.start();
    await settle();
    final cats = r.host.engine.cats;
    final l = r.host.engine.letter;
    await r.phone(2).act({
      'a': 'submit',
      'round': 0,
      'answers': {for (final c in cats) c: '${l}م'},
    });
    await settle();

    r.nodes[1].drop(); // قطع خط عادي، التطبيق لسه مفتوح
    await settle();
    await settle();

    // رجع لوحده: نفس الكرسي، ونفس الإجابات، ومفيش كرسي فاضي.
    expect(r.hub.guests.map((g) => (g.seat, g.name)).toList(), [
      (1, 'ضيف1'),
      (2, 'ضيف2'),
      (3, 'ضيف3'),
    ]);
    expect(r.hub.vacant, isEmpty);
    expect(r.guests[1].mySeat, 2);
    expect(r.guests[1].engine.done[2], isTrue);
    expect(r.guests[1].engine.answers[2].values.first, '${l}م');
  });

  test(
    'bus complete: a guest drops mid-round and comes back to the same seat',
    () async {
      final r = Room(BusCompleteEngine.new);
      await r.open(3);
      await r.host.start();
      await settle();
      final cats = r.host.engine.cats;
      final l = r.host.engine.letter;
      await r.phone(2).act({
        'a': 'submit',
        'round': 0,
        'answers': {for (final c in cats) c: '${l}م'},
      });
      await settle();
      r.nodes[1].gone(); // seat 2 closes the app
      await settle();
      expect(r.hub.vacant, {2: 'ضيف2'});
      // A stranger cannot take the seat.
      final xs = LinkSession(r.net.node('X'), myName: 'غريب');
      await xs.search();
      await xs.join(xs.rooms.first);
      await settle();
      expect(r.hub.guests.map((g) => g.seat).toList(), [1, 3]);
      // The same friend comes back and is told what the table looks like.
      final back = await r.add('ضيف2', 'G2b');
      expect(back.started, isTrue);
      expect(back.mySeat, 2);
      expect(back.engine.done[2], isTrue, reason: 'their answer survived');
      expect(back.engine.answers[2].values.first, '${l}م');
      expect(r.hub.vacant, isEmpty);
      // Nobody else's answers came with it.
      expect(back.engine.answers[1], isEmpty);
      // And the round still finishes.
      for (final s in [0, 1, 3]) {
        await r.phone(s).act({
          'a': 'submit',
          'round': 0,
          'answers': {for (final c in cats) c: '${l}ك'},
        });
        await settle();
      }
      expect(back.engine.phase, 'results');
    },
  );
}
