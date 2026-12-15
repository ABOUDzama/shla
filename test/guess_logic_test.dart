import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/guess_logic.dart';

void main() {
  test('hints point the right way', () {
    expect(hintFor(50, 50), GuessHint.correct);
    expect(hintFor(50, 10), GuessHint.tooLow);
    expect(hintFor(50, 90), GuessHint.tooHigh);
  });

  test('the range narrows with every guess', () {
    final r = GuessRound(target: 42);
    expect(r.low, 1);
    expect(r.high, 100);
    r.guess(30);
    expect(r.low, 31);
    r.guess(70);
    expect(r.high, 69);
    expect(r.low, 31);
    expect(r.attempts, 2);
  });

  test('solving stops the round and counts the try', () {
    final r = GuessRound(target: 42);
    r.guess(42);
    expect(r.solved, isTrue);
    expect(r.attempts, 1);
    r.guess(10);
    expect(r.attempts, 1);
    expect(r.low, 1);
  });

  test('a smarter player scores higher', () {
    final quick = GuessRound(target: 42)..guess(42);
    final slow = GuessRound(target: 42);
    for (var i = 1; i <= 6; i++) {
      slow.guess(i);
    }
    slow.guess(42);
    expect(quick.score, greaterThan(slow.score));
    expect(slow.score, greaterThanOrEqualTo(10));
    expect(GuessRound(target: 42).score, 0, reason: 'unsolved scores zero');
  });

  test('perfect play for 1..100 is seven guesses', () {
    expect(GuessRound(target: 100).perfectAttempts, 7);
  });

  test('new targets stay inside the range', () {
    final r = Random(3);
    for (var i = 0; i < 300; i++) {
      final t = newTarget(r);
      expect(t, inInclusiveRange(1, 100));
    }
  });
}
