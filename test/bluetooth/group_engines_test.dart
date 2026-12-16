import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/bluetooth/bus_complete_engine.dart';
import 'package:shella/bluetooth/checkers_link_engine.dart';
import 'package:shella/bluetooth/connect4_link_engine.dart';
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
import 'package:shella/bluetooth/link_engine.dart';

/// What a guest would hold: an engine loaded only from its seat's view.
E mirror<E extends LinkEngine>(E host, E fresh, int seat) {
  fresh.loadView(host.view(seat));
  return fresh;
}

void main() {
  for (final n in [2, 3, 4]) {
    final names = [for (var i = 0; i < n; i++) 'P$i'];

    test('bus complete $n players: hidden answers, scoring, 3 rounds', () {
      final e = BusCompleteEngine()..begin(Random(1), names);
      expect(e.cats.length, 6);
      expect(e.letters.toSet().length, 3);
      Map<String, String> ans(String w) => {for (final c in e.cats) c: w};
      for (var r = 0; r < 3; r++) {
        final l = e.letter;
        // Seat 0 submits; nobody else sees it.
        expect(
          e.apply(0, {'a': 'submit', 'round': r, 'answers': ans('${l}ب')}),
          isTrue,
        );
        // A second submit from the same seat is refused.
        expect(
          e.apply(0, {'a': 'submit', 'round': r, 'answers': ans('x')}),
          isFalse,
        );
        for (var s = 1; s < n; s++) {
          final g = mirror(e, BusCompleteEngine(), s);
          expect(g.answers[0], isEmpty, reason: 'guest must not see seat 0');
          expect(g.done[0], isTrue);
          expect(g.phase, 'play');
        }
        for (var s = 1; s < n; s++) {
          expect(
            e.apply(s, {'a': 'submit', 'round': r, 'answers': ans('${l}ب')}),
            isTrue,
          );
        }
        expect(e.phase, 'results');
        // Everyone wrote the same word in every category: 5 each x 6 = 30
        // (alone with 2+ players they all share). With one player it would be 10.
        expect(e.roundPts, List.filled(n, 30));
        final g = mirror(e, BusCompleteEngine(), n - 1);
        expect(g.answers[0].values.first, '${l}ب', reason: 'revealed');
        expect(e.apply(0, {'a': 'next', 'round': r}), isTrue);
      }
      expect(e.over, isTrue);
      expect(e.totals, List.filled(n, 90));
      expect(e.winners.length, n);
    });

    test('ranking $n players: truth hidden until close, scored', () {
      final e = RankingEngine()..begin(Random(2), names);
      for (var r = 0; r < 3; r++) {
        final truth = List.of(e.truth);
        for (var s = 0; s < n; s++) {
          final g = mirror(e, RankingEngine(), s);
          expect(g.truth, isEmpty, reason: 'guest must not get the answer');
          expect(g.shuffled.toSet(), truth.toSet());
        }
        // Seat 0 guesses perfectly, others submit the shuffled order.
        expect(e.apply(0, {'a': 'submit', 'round': r, 'order': truth}), isTrue);
        // Wrong items are refused.
        expect(
          e.apply(1, {
            'a': 'submit',
            'round': r,
            'order': ['x'],
          }),
          isFalse,
        );
        for (var s = 1; s < n; s++) {
          expect(
            e.apply(s, {'a': 'submit', 'round': r, 'order': e.shuffled}),
            isTrue,
          );
        }
        expect(e.phase, 'results');
        expect(e.roundPts[0], truth.length * 3);
        expect(e.roundPts[0], greaterThan(e.roundPts[n - 1]));
        final g = mirror(e, RankingEngine(), n - 1);
        expect(g.truth, truth);
        expect(g.guesses[0], truth);
        expect(e.apply(0, {'a': 'next', 'round': r}), isTrue);
      }
      expect(e.over, isTrue);
      expect(e.winners, [0]);
    });

    test('would rather $n players: votes hidden until all voted', () {
      final e = WouldRatherEngine()..begin(Random(3), names);
      for (var r = 0; r < WouldRatherEngine.rounds; r++) {
        for (var s = 0; s < n - 1; s++) {
          expect(e.apply(s, {'a': 'vote', 'round': r, 'pick': s % 2}), isTrue);
          expect(e.apply(s, {'a': 'vote', 'round': r, 'pick': 0}), isFalse);
        }
        final g = mirror(e, WouldRatherEngine(), n - 1);
        expect(g.revealed, isFalse);
        expect(g.votes[0], -3, reason: 'someone voted, choice hidden');
        expect(g.votes[n - 1], -1);
        expect(e.apply(n - 1, {'a': 'vote', 'round': r, 'pick': 1}), isTrue);
        expect(e.revealed, isTrue);
        final g2 = mirror(e, WouldRatherEngine(), 0);
        expect(g2.votes[n - 1], 1);
        expect(e.apply(0, {'a': 'next', 'round': r}), isTrue);
      }
      expect(e.over, isTrue);
    });

    test(
      'most likely $n players: picks hidden until all voted, tally at reveal',
      () {
        final e = MostLikelyEngine()..begin(Random(5), names);
        for (var r = 0; r < MostLikelyEngine.rounds; r++) {
          for (var s = 0; s < n - 1; s++) {
            expect(e.apply(s, {'a': 'vote', 'round': r, 'pick': s}), isTrue);
            // One vote per seat, and only for the round on screen.
            expect(e.apply(s, {'a': 'vote', 'round': r, 'pick': 0}), isFalse);
            expect(
              e.apply(s, {'a': 'vote', 'round': r + 1, 'pick': 0}),
              isFalse,
            );
          }
          final g = mirror(e, MostLikelyEngine(), n - 1);
          expect(g.revealed, isFalse);
          expect(g.votes[0], -3, reason: 'someone voted, pick hidden');
          expect(g.votes[n - 1], -1);
          expect(e.apply(n - 1, {'a': 'vote', 'round': r, 'pick': 0}), isTrue);
          expect(e.revealed, isTrue, reason: 'everyone voted');
          final g2 = mirror(e, MostLikelyEngine(), 0);
          expect(g2.votes[n - 1], 0);
          expect(g2.tally.reduce((a, b) => a + b), n);
          expect(e.apply(0, {'a': 'next', 'round': r}), isTrue);
        }
        expect(e.over, isTrue);
      },
    );

    test(
      'word story $n players: only the seat on turn writes, twelve words end it',
      () {
        final e = WordStoryEngine()..begin(Random(11), names);
        // Out of turn, and more than one word, are both refused.
        expect(e.apply(1, {'a': 'word', 'word': 'كان'}), isFalse);
        expect(e.apply(0, {'a': 'word', 'word': 'كان فيه'}), isFalse);
        expect(e.apply(0, {'a': 'word', 'word': '  '}), isFalse);
        for (var i = 0; i < WordStoryEngine.wordsPerStory; i++) {
          final seat = i % n;
          expect(e.seatOnTurn, seat);
          expect(e.apply(seat, {'a': 'word', 'word': 'كلمة$i'}), isTrue);
          // The story grows on every phone, not only on the writer's.
          final g = mirror(e, WordStoryEngine(), (seat + 1) % n);
          expect(g.words.length, i + 1);
          expect(g.seatOnTurn, (i + 1) % n);
        }
        expect(e.over, isTrue);
        expect(e.words.length, WordStoryEngine.wordsPerStory);
        expect(e.apply(0, {'a': 'word', 'word': 'بعد'}), isFalse);
      },
    );

    test(
      'word chain $n players: the letter, a repeat and the turn are enforced',
      () {
        final e = WordChainEngine()..begin(Random(4), names);
        expect(e.chain.length, 1, reason: 'a starting word is on the table');
        String mk(int k) => e.need + String.fromCharCode(0x0628 + k);
        // Out of turn, a word on the wrong letter, and a word already said.
        expect(e.apply(1, {'a': 'word', 'word': mk(0)}), isFalse);
        final other = FirstLetterEngine.letters.firstWhere((l) => l != e.need);
        expect(e.apply(0, {'a': 'word', 'word': other + other}), isFalse);
        final first = mk(0);
        expect(e.apply(0, {'a': 'word', 'word': first}), isTrue);
        expect(
          e.apply(1, {'a': 'word', 'word': first}),
          isFalse,
          reason: 'already on the table',
        );
        for (var i = 1; i < n * WordChainEngine.turnsEach; i++) {
          expect(
            e.apply(i % n, {'a': 'word', 'word': mk(i)}),
            isTrue,
            reason: 'word $i',
          );
          final g = mirror(e, WordChainEngine(), (i + 1) % n);
          expect(g.chain.length, i + 2);
        }
        expect(e.over, isTrue);
        expect(e.scores.reduce((a, b) => a + b), n * WordChainEngine.turnsEach);
      },
    );

    test('first letter $n players: the drawn letter is the rule', () {
      final e = FirstLetterEngine()..begin(Random(6), names);
      expect(e.letter.isNotEmpty, isTrue);
      expect(e.category.isNotEmpty, isTrue);
      final wrong = FirstLetterEngine.letters.firstWhere((l) => l != e.letter);
      expect(
        e.apply(1, {'a': 'word', 'word': '${e.letter}ب'}),
        isFalse,
        reason: 'out of turn',
      );
      expect(
        e.apply(0, {'a': 'word', 'word': wrong + wrong}),
        isFalse,
        reason: 'wrong letter',
      );
      var k = 0;
      for (var r = 0; r < FirstLetterEngine.roundsEach; r++) {
        for (var s = 0; s < n; s++) {
          final w = e.letter + String.fromCharCode(0x0628 + k++);
          expect(
            e.apply(s, {'a': 'word', 'word': w}),
            isTrue,
            reason: 'round $r seat $s',
          );
        }
        final g = mirror(e, FirstLetterEngine(), n - 1);
        expect(g.letter, e.letter);
        expect(g.category, e.category);
      }
      expect(e.over, isTrue);
      expect(e.scores.every((v) => v == FirstLetterEngine.roundsEach), isTrue);
    });

    test('travel bag $n players: the bag is hidden from the phone on turn', () {
      final e = TravelBagEngine()..begin(Random(7), names);
      expect(e.bag.length, 1);
      for (var s = 0; s < n; s++) {
        final g = mirror(e, TravelBagEngine(), s);
        expect(g.hidden, s == e.seatOnTurn, reason: 'seat $s');
        if (s == e.seatOnTurn) {
          expect(g.bag, isNotEmpty, reason: 'the list itself is still carried');
        }
      }
      // A wrong recall is refused and nothing moves.
      expect(e.apply(0, {'a': 'recall', 'text': 'مفتاح'}), isFalse);
      expect(e.bag.length, 1);
      // Out of turn is refused too.
      expect(
        e.apply(1, {'a': 'recall', 'text': '${e.bag.single}، جديد'}),
        isFalse,
      );
      var added = 0;
      while (!e.over) {
        final seat = e.seatOnTurn;
        final text = [...e.bag, 'حاجة$added'].join('، ');
        expect(
          e.apply(seat, {'a': 'recall', 'text': text}),
          isTrue,
          reason: 'turn $added',
        );
        added++;
      }
      expect(e.bag.length, 1 + n * TravelBagEngine.turnsEach);
      expect(e.scores.reduce((a, b) => a + b), n * TravelBagEngine.turnsEach);
    });

    test('secret number $n players: the number stays with the picker', () {
      final e = SecretNumberEngine()..begin(Random(6), names);
      expect(e.phase, 'set');
      expect(e.pickerSeat, 0);
      expect(
        e.apply(1, {'a': 'set', 'round': 0, 'value': 50}),
        isFalse,
        reason: 'picker only',
      );
      expect(e.apply(0, {'a': 'set', 'round': 0, 'value': 500}), isFalse);
      expect(e.apply(0, {'a': 'set', 'round': 0, 'value': 50}), isTrue);
      expect(e.view(0)['secret'], 50);
      expect(e.view(1)['secret'], 0, reason: 'never leaves the picker');
      expect(e.seatOnTurn, isNot(0), reason: 'the picker never guesses');
      final first = e.seatOnTurn;
      expect(e.apply(first, {'a': 'guess', 'round': 0, 'value': 10}), isTrue);
      expect(e.low, 11);
      expect(e.scores[0], 1, reason: 'a wrong guess pays the picker');
      expect(e.seatOnTurn, isNot(0));
      final second = e.seatOnTurn;
      expect(e.apply(second, {'a': 'guess', 'round': 0, 'value': 50}), isTrue);
      expect(e.phase, 'results');
      expect(e.scores[second], 5);
      expect(e.view(1)['secret'], 50, reason: 'revealed once the round ends');
      expect(e.apply(0, {'a': 'next', 'round': 0}), isTrue);
      expect(e.round, 1);
      expect(e.pickerSeat, 1);
      expect(e.low, 1);
      expect(e.high, 100);
    });

    test('truth or lie $n players: the answer only travels after the vote', () {
      final e = TruthOrLieEngine()..begin(Random(2), names);
      expect(e.statementText.isNotEmpty, isTrue);
      final before = mirror(e, TruthOrLieEngine(), n - 1);
      expect(before.revealed, isFalse);
      expect(before.explainText, isEmpty, reason: 'no answer before the vote');
      expect(e.apply(0, {'a': 'vote', 'round': 0, 'pick': 2}), isFalse);
      for (var s = 0; s < n - 1; s++) {
        expect(e.apply(s, {'a': 'vote', 'round': 0, 'pick': 1}), isTrue);
        expect(
          e.apply(s, {'a': 'vote', 'round': 0, 'pick': 0}),
          isFalse,
          reason: 'one vote per seat',
        );
      }
      final mid = mirror(e, TruthOrLieEngine(), n - 1);
      expect(mid.revealed, isFalse);
      expect(mid.votes[0], -3, reason: 'voted, choice hidden');
      final right = e.answerTrue ? 1 : 0;
      expect(e.apply(n - 1, {'a': 'vote', 'round': 0, 'pick': right}), isTrue);
      expect(e.revealed, isTrue);
      expect(e.roundPts[n - 1], 1);
      final after = mirror(e, TruthOrLieEngine(), 0);
      expect(after.explainText, isNotEmpty);
      expect(after.answerTrue, e.answerTrue);
      expect(e.apply(0, {'a': 'next', 'round': 0}), isTrue);
      expect(e.round, 1);
    });

    test(
      'auction $n players: bids and the worth stay secret until the hammer',
      () {
        final e = AuctionEngine()..begin(Random(3), names);
        expect(e.phase, 'bid');
        expect(e.value, inInclusiveRange(1, 10));
        final before = mirror(e, AuctionEngine(), n - 1);
        expect(before.value, lessThanOrEqualTo(0), reason: 'worth hidden');
        expect(
          before.bids.every((b) => b < 0),
          isTrue,
          reason: 'nobody sees a bid yet',
        );
        expect(e.apply(0, {'a': 'bid', 'round': 0, 'bid': 9}), isFalse);
        for (var s = 0; s < n; s++) {
          expect(e.apply(s, {'a': 'bid', 'round': 0, 'bid': s}), isTrue);
          if (s < n - 1) {
            final mid = mirror(e, AuctionEngine(), 0);
            expect(mid.bids.every((b) => b < 0), isTrue);
            expect(mid.phase, 'bid');
          }
        }
        expect(e.phase, 'results');
        expect(e.winner, n - 1, reason: 'the highest bid takes it');
        expect(e.roundPts[n - 1], e.value - (n - 1));
        expect(e.apply(0, {'a': 'next', 'round': 0}), isTrue);
        expect(e.round, 1);
      },
    );

    test('bluff $n players: lies stay hidden, the truth is scored', () {
      final e = BluffEngine()..begin(Random(8), names);
      expect(e.phase, 'write');
      for (var s = 0; s < n; s++) {
        expect(e.apply(s, {'a': 'fake', 'round': 0, 'text': 'خدعة$s'}), isTrue);
        if (s < n - 1) {
          final g = mirror(e, BluffEngine(), n - 1);
          expect(
            g.options,
            isEmpty,
            reason: 'no options before everyone wrote',
          );
        }
      }
      expect(e.phase, 'vote');
      expect(e.options.length, n + 1, reason: 'the lies and the truth');
      // A phone sees the mixed options but never the answer itself.
      final g = mirror(e, BluffEngine(), n - 1);
      expect(g.truthText, isEmpty);
      expect(g.options.length, n + 1);
      final ti = e.options.indexOf(e.truthText);
      expect(ti, greaterThanOrEqualTo(0));
      // Nobody can vote their own lie.
      final ownLie = e.options.indexOf('خدعة1');
      expect(e.apply(1, {'a': 'vote', 'round': 0, 'pick': ownLie}), isFalse);
      for (var s = 0; s < n; s++) {
        expect(e.apply(s, {'a': 'vote', 'round': 0, 'pick': ti}), isTrue);
      }
      expect(e.phase, 'results');
      expect(
        e.scores.every((v) => v == 2),
        isTrue,
        reason: 'everyone found it',
      );
      expect(
        e.apply(1, {'a': 'next', 'round': 0}),
        isFalse,
        reason: 'host only',
      );
      expect(e.apply(0, {'a': 'next', 'round': 0}), isTrue);
      expect(e.round, 1);
      expect(e.phase, 'write');
    });
  }

  for (final n in [3, 4]) {
    test('spy $n players: only the spy lacks the word, the vote decides', () {
      final names = [for (var i = 0; i < n; i++) 'P$i'];
      final e = SpyEngine()..begin(Random(5), names);
      expect(e.spySeat, inInclusiveRange(0, n - 1));
      expect(e.wordText.isNotEmpty, isTrue);
      for (var s = 0; s < n; s++) {
        final g = mirror(e, SpyEngine(), s);
        expect(g.isSpy, s == e.spySeat);
        expect(
          g.word,
          s == e.spySeat ? '' : e.wordText,
          reason: 'the spy must not hold the word',
        );
        expect(g.spySeat, -1, reason: 'nobody is told the spy before the vote');
      }
      // Clues go in turn order, one word each.
      expect(e.apply(1, {'a': 'clue', 'round': 0, 'text': 'كلمة'}), isFalse);
      for (var s = 0; s < n; s++) {
        expect(e.apply(s, {'a': 'clue', 'round': 0, 'text': 'كلمة$s'}), isTrue);
      }
      expect(e.phase, 'vote');
      // No self-votes.
      expect(e.apply(0, {'a': 'vote', 'round': 0, 'pick': 0}), isFalse);
      // The room votes the spy out.
      for (var s = 0; s < n; s++) {
        final pick = s == e.spySeat ? (e.spySeat + 1) % n : e.spySeat;
        expect(e.apply(s, {'a': 'vote', 'round': 0, 'pick': pick}), isTrue);
      }
      expect(e.phase, 'results');
      expect(e.spyCaught, 1);
      for (var s = 0; s < n; s++) {
        expect(e.scores[s], s == e.spySeat ? 0 : 2);
      }
      expect(e.apply(0, {'a': 'next', 'round': 0}), isTrue);
      expect(e.round, 1);
      expect(e.phase, 'clues');
    });
  }

  test('spy: a split vote lets the spy run away with three points', () {
    final e = SpyEngine()..begin(Random(11), ['A', 'B', 'C']);
    for (var s = 0; s < 3; s++) {
      e.apply(s, {'a': 'clue', 'round': 0, 'text': 'كلمة$s'});
    }
    final spy = e.spySeat;
    // Three seats, three different picks: nobody is singled out, so the spy
    // walks away with the points.
    final non = [
      for (var i = 0; i < 3; i++)
        if (i != spy) i,
    ];
    e.apply(spy, {'a': 'vote', 'round': 0, 'pick': non[0]});
    e.apply(non[0], {'a': 'vote', 'round': 0, 'pick': non[1]});
    e.apply(non[1], {'a': 'vote', 'round': 0, 'pick': spy});
    expect(e.phase, 'results');
    expect(e.spyCaught, 0);
    expect(e.scores[spy], 3);
  });

  test('auction: a tie means nobody wins the prize', () {
    final e = AuctionEngine()..begin(Random(4), ['A', 'B', 'C']);
    for (var s = 0; s < 3; s++) {
      expect(e.apply(s, {'a': 'bid', 'round': 0, 'bid': 2}), isTrue);
    }
    expect(e.phase, 'results');
    expect(e.winner, -1);
    expect(e.scores, [0, 0, 0]);
  });

  test('bluff: a lie that fools people scores its author', () {
    final e = BluffEngine()..begin(Random(3), ['A', 'B', 'C']);
    e.apply(0, {'a': 'fake', 'round': 0, 'text': 'خدعة ألف'});
    e.apply(1, {'a': 'fake', 'round': 0, 'text': 'خدعة باء'});
    e.apply(2, {'a': 'fake', 'round': 0, 'text': 'خدعة جيم'});
    final ti = e.options.indexOf(e.truthText);
    final lie = e.options.indexOf('خدعة باء');
    e.apply(0, {'a': 'vote', 'round': 0, 'pick': lie});
    e.apply(1, {'a': 'vote', 'round': 0, 'pick': ti});
    e.apply(2, {'a': 'vote', 'round': 0, 'pick': lie});
    expect(e.phase, 'results');
    expect(
      e.scores[1],
      4,
      reason: 'found the truth +2, and two players voted the lie +2',
    );
    expect(e.scores[0], 0);
    // The answer itself cannot be typed in as a lie.
    final f = BluffEngine()..begin(Random(3), ['A', 'B']);
    expect(f.apply(0, {'a': 'fake', 'round': 0, 'text': f.truthText}), isFalse);
  });

  test('word story: the host can take back the last word, a guest cannot', () {
    final e = WordStoryEngine()..begin(Random(2), ['A', 'B', 'C']);
    expect(e.apply(0, {'a': 'word', 'word': 'كان'}), isTrue);
    expect(e.apply(1, {'a': 'word', 'word': 'فيه'}), isTrue);
    expect(e.apply(1, {'a': 'undo'}), isFalse, reason: 'host only');
    expect(e.apply(0, {'a': 'undo'}), isTrue);
    expect(e.words, ['كان']);
    expect(e.seatOnTurn, 1, reason: 'the turn comes back to whoever wrote it');
  });

  test('most likely: host can reveal early, out-of-range pick refused', () {
    final e = MostLikelyEngine()..begin(Random(9), ['A', 'B', 'C']);
    expect(
      e.apply(1, {'a': 'reveal', 'round': 0}),
      isFalse,
      reason: 'host only',
    );
    expect(e.apply(0, {'a': 'vote', 'round': 0, 'pick': 7}), isFalse);
    expect(e.apply(0, {'a': 'vote', 'round': 0, 'pick': 2}), isTrue);
    final g = mirror(e, MostLikelyEngine(), 2);
    expect(g.votes[0], -3);
    expect(e.apply(0, {'a': 'reveal', 'round': 0}), isTrue);
    expect(e.votes[0], 2);
    expect(e.apply(0, {'a': 'next', 'round': 0}), isTrue);
    expect(e.round, 1);
  });

  test(
    'bus complete: host can close, late submit refused, stale next refused',
    () {
      final e = BusCompleteEngine()..begin(Random(4), ['A', 'B', 'C']);
      final l = e.letter;
      e.apply(1, {
        'a': 'submit',
        'round': 0,
        'answers': {for (final c in e.cats) c: '${l}x'},
      });
      expect(
        e.apply(2, {'a': 'close', 'round': 0}),
        isFalse,
        reason: 'host only',
      );
      expect(e.apply(0, {'a': 'close', 'round': 0}), isTrue);
      expect(e.roundPts[1], 60, reason: 'alone with a valid answer: 10 x 6');
      expect(e.roundPts[0], 0);
      expect(e.apply(2, {'a': 'submit', 'round': 0, 'answers': {}}), isFalse);
      expect(e.apply(0, {'a': 'next', 'round': 5}), isFalse);
    },
  );

  test('connect4 two players: turn order, win, view round trip', () {
    final e = Connect4LinkEngine()..begin(Random(5), ['A', 'B']);
    expect(
      e.apply(1, {'a': 'drop', 'col': 0}),
      isFalse,
      reason: 'not your turn',
    );
    for (var i = 0; i < 3; i++) {
      expect(e.apply(0, {'a': 'drop', 'col': 0}), isTrue);
      expect(e.apply(1, {'a': 'drop', 'col': 1}), isTrue);
    }
    expect(e.apply(0, {'a': 'drop', 'col': 0}), isTrue);
    expect(e.over, isTrue);
    expect(e.game.winner, 1);
    expect(e.wins0, 1);
    expect(e.apply(1, {'a': 'drop', 'col': 2}), isFalse);
    final g = mirror(e, Connect4LinkEngine(), 1);
    expect(g.game.winner, 1);
    expect(g.game.winningLine.length, 4);
    expect(g.game.board[0][0], 1);
    expect(g.over, isTrue);
    expect(e.apply(0, {'a': 'drop', 'col': 'x'}), isFalse);
  });

  test('checkers two players: turn order, forced capture, view round trip', () {
    final e = CheckersLinkEngine()..begin(Random(6), ['A', 'B']);
    Map<String, dynamic> mv(int fr, int fc, int tr, int tc) => {
      'a': 'move',
      'fr': fr,
      'fc': fc,
      'tr': tr,
      'tc': tc,
    };
    expect(e.apply(1, mv(2, 1, 3, 2)), isFalse, reason: 'not your turn');
    expect(
      e.apply(0, mv(5, 0, 3, 2)),
      isFalse,
      reason: 'two squares is not a step',
    );
    expect(e.apply(0, mv(2, 1, 3, 0)), isFalse, reason: 'not your piece');
    expect(e.apply(0, mv(5, 2, 4, 3)), isTrue);
    expect(e.apply(1, mv(2, 5, 3, 4)), isTrue);
    // seat 0 now has a capture, so a quiet move is refused.
    expect(
      e.apply(0, mv(5, 4, 4, 5)),
      isFalse,
      reason: 'capturing is compulsory',
    );
    expect(e.apply(0, mv(4, 3, 2, 5)), isTrue);
    expect(e.game.board[3][4], 0, reason: 'the jumped piece is gone');
    final g = mirror(e, CheckersLinkEngine(), 1);
    expect(g.game.board[2][5], 1);
    expect(g.turnSeat, 1);
    expect(g.game.moves, 3);
    expect(
      e.apply(0, {'a': 'move', 'fr': 'x', 'fc': 0, 'tr': 0, 'tc': 0}),
      isFalse,
    );
  });
}
