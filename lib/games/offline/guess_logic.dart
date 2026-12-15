import 'dart:math';

/// نوع التلميح اللي فرفوش بيرجّعه بعد كل تخمين.
enum GuessHint { tooLow, tooHigh, correct }

/// تخمين رقم من ١ لـ [max]: أعلى/أوطى/صح.
GuessHint hintFor(int target, int guess) {
  if (guess == target) return GuessHint.correct;
  return guess < target ? GuessHint.tooLow : GuessHint.tooHigh;
}

extension GuessHintX on GuessHint {
  String get message => switch (this) {
    GuessHint.tooLow => 'أعلى من كده',
    GuessHint.tooHigh => 'أوطى من كده',
    GuessHint.correct => 'هو ده الرقم!',
  };
}

/// جولة تخمين: بتحفظ المدى اللي ضاق وعدد المحاولات.
class GuessRound {
  GuessRound({required this.target, this.max = 100}) : low = 1, high = max;

  final int target;
  final int max;
  int low;
  int high;
  int attempts = 0;
  bool solved = false;

  /// بيسجل تخمين، بيضيّق المدى، ويرجّع التلميح.
  GuessHint guess(int value) {
    if (solved) return GuessHint.correct;
    attempts += 1;
    final hint = hintFor(target, value);
    if (hint == GuessHint.correct) {
      solved = true;
      return hint;
    }
    if (hint == GuessHint.tooLow && value >= low) low = value + 1;
    if (hint == GuessHint.tooHigh && value <= high) high = value - 1;
    return hint;
  }

  /// أقل عدد محاولات ممكن لو لعب بذكاء (للمقارنة في السجل).
  int get perfectAttempts => (log(max) / ln2).ceil();

  /// درجة من ١٠٠: أول محاولة ١٠٠، وكل محاولة زيادة بتخصم ١٠، والأرضية ١٠.
  int get score {
    if (!solved) return 0;
    final value = 100 - (attempts - 1) * 10;
    return value < 10 ? 10 : value;
  }
}

/// رقم عشوائي في المدى.
int newTarget(Random random, {int max = 100}) => 1 + random.nextInt(max);
