import 'dart:math';

/// سؤال حساب سريع: نص السؤال، الإجابة، و٤ اختيارات واحد منهم صح.
class MathQuestion {
  const MathQuestion({
    required this.text,
    required this.answer,
    required this.options,
  });

  final String text;
  final int answer;
  final List<int> options;

  bool get isValid =>
      options.length == 4 &&
      options.toSet().length == 4 &&
      options.contains(answer) &&
      options.every((o) => o >= 0);
}

/// بيولّد سؤال من الجمع والطرح والضرب بأرقام صغيرة تناسب اللعب السريع.
MathQuestion makeQuestion(Random random, {int maxFactor = 12}) {
  final op = random.nextInt(3);
  late final int a;
  late final int b;
  late final int answer;
  late final String symbol;
  switch (op) {
    case 0:
      a = 1 + random.nextInt(maxFactor * 2);
      b = 1 + random.nextInt(maxFactor * 2);
      answer = a + b;
      symbol = '+';
    case 1:
      a = 2 + random.nextInt(maxFactor * 2);
      b = 1 + random.nextInt(a - 1);
      answer = a - b;
      symbol = '−';
    default:
      a = 2 + random.nextInt(maxFactor);
      b = 2 + random.nextInt(maxFactor);
      answer = a * b;
      symbol = '×';
  }

  final options = <int>{answer};
  var guard = 0;
  while (options.length < 4 && guard < 60) {
    guard += 1;
    final delta = <int>[
      1,
      -1,
      2,
      -2,
      3,
      -3,
      10,
      -10,
      a,
      -b,
    ][random.nextInt(10)];
    final candidate = answer + delta;
    if (candidate >= 0) options.add(candidate);
  }
  while (options.length < 4) {
    options.add(answer + options.length * 7);
  }
  final list = options.toList()..shuffle(random);
  return MathQuestion(text: '$a $symbol $b', answer: answer, options: list);
}

/// مباراة من [total] سؤال: بتسجل الصح والغلط.
class MathRun {
  MathRun({this.total = 10});

  final int total;
  int asked = 0;
  int correct = 0;

  bool get isOver => asked >= total;

  /// بيسجل إجابة ويرجّع true لو صح. بعد نهاية المباراة مش بيسجل.
  bool answer(MathQuestion q, int picked) {
    if (isOver) return false;
    asked += 1;
    final ok = picked == q.answer;
    if (ok) correct += 1;
    return ok;
  }

  void reset() {
    asked = 0;
    correct = 0;
  }
}
