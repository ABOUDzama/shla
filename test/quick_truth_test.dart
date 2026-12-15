import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/quick_truth_logic.dart';

void main() {
  test('the statement bank is sane', () {
    expect(kTruthStatements.length, greaterThanOrEqualTo(18));
    final seen = <String>{};
    for (final s in kTruthStatements) {
      expect(s.text.trim(), isNotEmpty);
      expect(seen.add(s.text), isTrue, reason: 'no duplicate statements');
    }
    expect(kTruthStatements.any((s) => s.isTrue), isTrue);
    expect(kTruthStatements.any((s) => !s.isTrue), isTrue);
  });

  test('a wrong answer costs a life, a right one does not', () {
    final run = TruthRun(random: Random(1));
    final first = run.current;
    expect(run.livesLeft, 3);
    run.answer(first.isTrue);
    expect(run.correct, 1);
    expect(run.livesLeft, 3);
    final second = run.current;
    run.answer(!second.isTrue);
    expect(run.wrong, 1);
    expect(run.livesLeft, 2);
    expect(run.asked, 2);
  });

  test('the run ends when lives are gone', () {
    final run = TruthRun(random: Random(2));
    while (run.livesLeft > 0 && !run.isOver) {
      run.answer(!run.current.isTrue);
    }
    expect(run.isOver, isTrue);
    expect(run.livesLeft, 0);
    expect(run.correct, 0);
    final askedBefore = run.asked;
    run.answer(true);
    expect(run.asked, askedBefore, reason: 'no answers after the run ends');
  });

  test('answering everything ends the run and scores it', () {
    final run = TruthRun(random: Random(3));
    var guard = 0;
    while (!run.isOver && guard < 100) {
      guard += 1;
      run.answer(run.current.isTrue);
    }
    expect(run.isOver, isTrue);
    expect(run.correct, run.asked);
    expect(run.score, 100);
  });
}
