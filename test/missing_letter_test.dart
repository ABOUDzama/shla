import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/missing_letter_logic.dart';

void main() {
  test('every word is well formed', () {
    expect(kMissingWords.length, greaterThanOrEqualTo(12));
    for (final w in kMissingWords) {
      expect(w.isValid, isTrue, reason: '${w.full} / ${w.options}');
      expect(w.missing, w.full[w.index]);
      expect(w.shown.contains('_'), isTrue);
      expect(w.shown.length, w.full.length);
      expect(w.shown.replaceAll('_', w.missing), w.full);
      expect(w.options.contains(w.missing), isTrue);
      expect(w.options.toSet().length, 4);
    }
  });

  test('no duplicate words', () {
    final seen = <String>{};
    for (final w in kMissingWords) {
      expect(seen.add(w.full), isTrue, reason: w.full);
    }
  });

  test('answering right keeps lives, wrong costs one', () {
    final run = MissingLetterRun(random: Random(1));
    final first = run.current;
    expect(run.livesLeft, 3);
    expect(run.answer(first.missing), isTrue);
    expect(run.correct, 1);
    expect(run.livesLeft, 3);
    final second = run.current;
    final wrong = second.options.firstWhere((o) => o != second.missing);
    expect(run.answer(wrong), isFalse);
    expect(run.wrong, 1);
    expect(run.livesLeft, 2);
  });

  test('the run ends after ten questions or when lives are gone', () {
    final run = MissingLetterRun(random: Random(2));
    var guard = 0;
    while (!run.isOver && guard < 50) {
      guard += 1;
      run.answer(run.current.missing);
    }
    expect(run.isOver, isTrue);
    expect(run.asked, 10);
    expect(run.correct, 10);
    expect(run.score, 100);
  });

  test('options are shuffled but always contain the answer', () {
    final run = MissingLetterRun(random: Random(3));
    for (var i = 0; i < 10 && !run.isOver; i++) {
      final word = run.current;
      expect(run.options.length, 4);
      expect(run.options.contains(word.missing), isTrue);
      run.answer(word.missing);
    }
  });
}
