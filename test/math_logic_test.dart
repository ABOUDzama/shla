import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/math_logic.dart';

void main() {
  test('generated questions are well formed', () {
    final r = Random(11);
    for (var i = 0; i < 300; i++) {
      final q = makeQuestion(r);
      expect(q.isValid, isTrue, reason: q.text);
      expect(q.options.length, 4);
      expect(q.options.toSet().length, 4, reason: 'no duplicate options');
      expect(q.options.contains(q.answer), isTrue);
    }
  });

  test('the answer matches the printed question', () {
    final r = Random(5);
    for (var i = 0; i < 200; i++) {
      final q = makeQuestion(r);
      final parts = q.text.split(' ');
      final a = int.parse(parts[0]);
      final b = int.parse(parts[2]);
      final expected = switch (parts[1]) {
        '+' => a + b,
        '−' => a - b,
        _ => a * b,
      };
      expect(q.answer, expected, reason: q.text);
      expect(q.answer, greaterThanOrEqualTo(0));
    }
  });

  test('a run counts right and wrong and stops at the total', () {
    final run = MathRun(total: 3);
    const q = MathQuestion(text: '2 + 2', answer: 4, options: [4, 5, 6, 7]);
    expect(run.answer(q, 4), isTrue);
    expect(run.answer(q, 6), isFalse);
    expect(run.answer(q, 4), isTrue);
    expect(run.correct, 2);
    expect(run.isOver, isTrue);
    expect(run.answer(q, 4), isFalse);
    expect(run.asked, 3);
  });

  test('reset clears the run', () {
    final run = MathRun(total: 2);
    const q = MathQuestion(text: '1 + 1', answer: 2, options: [2, 3, 4, 5]);
    run.answer(q, 2);
    run.reset();
    expect(run.asked, 0);
    expect(run.correct, 0);
    expect(run.isOver, isFalse);
  });
}
