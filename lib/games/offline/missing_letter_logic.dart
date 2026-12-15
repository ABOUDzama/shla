import 'dart:math';

/// كلمة ناقصة حرف: الكلمة كاملة، مكان الحرف الناقص، والاختيارات.
class MissingWord {
  const MissingWord(this.full, this.index, this.options);

  final String full;
  final int index;
  final List<String> options;

  String get missing => full[index];
  String get shown => '${full.substring(0, index)}_${full.substring(index + 1)}';
  bool get isValid =>
      index >= 0 &&
      index < full.length &&
      options.length == 4 &&
      options.toSet().length == 4 &&
      options.contains(missing);
}

const List<MissingWord> kMissingWords = <MissingWord>[
  MissingWord('مدرس', 1, <String>['د', 'س', 'ر', 'ن']),
  MissingWord('كتاب', 1, <String>['ت', 'ب', 'م', 'ل']),
  MissingWord('شمس', 1, <String>['م', 'ن', 'ر', 'س']),
  MissingWord('قمر', 1, <String>['م', 'ب', 'ت', 'ر']),
  MissingWord('بيت', 1, <String>['ي', 'ا', 'و', 'ن']),
  MissingWord('سماء', 1, <String>['م', 'ن', 'ر', 'ب']),
  MissingWord('نجمة', 2, <String>['م', 'ن', 'ة', 'ب']),
  MissingWord('جبل', 1, <String>['ب', 'ج', 'ن', 'ل']),
  MissingWord('بحر', 1, <String>['ح', 'ج', 'خ', 'ر']),
  MissingWord('عين', 1, <String>['ي', 'ن', 'ب', 'ت']),
  MissingWord('كرسي', 2, <String>['س', 'ر', 'ش', 'ي']),
  MissingWord('مفتاح', 2, <String>['ت', 'ف', 'ق', 'ن']),
  MissingWord('طالب', 1, <String>['ا', 'و', 'ي', 'ب']),
  MissingWord('حديقة', 1, <String>['د', 'ذ', 'ر', 'ز']),
  MissingWord('مكتبة', 1, <String>['ك', 'ق', 'ب', 'ت']),
  MissingWord('سحابة', 1, <String>['ح', 'خ', 'ج', 'ع']),
];

/// جولة: ١٠ كلمات، ٣ أرواح.
class MissingLetterRun {
  MissingLetterRun({
    this.lives = 3,
    this.questions = 10,
    List<MissingWord>? words,
    Random? random,
  }) : _random = random ?? Random(),
       _deck = List<MissingWord>.from(words ?? kMissingWords) {
    _deck.shuffle(_random);
    livesLeft = lives;
  }

  final int lives;
  final int questions;
  final Random _random;
  final List<MissingWord> _deck;

  int livesLeft = 0;
  int correct = 0;
  int wrong = 0;
  int asked = 0;
  List<String> _options = <String>[];

  bool get isOver => livesLeft <= 0 || asked >= questions;

  /// الكلمة الحالية باختياراتها مخلوطة.
  MissingWord get current {
    final word = _deck[asked.clamp(0, _deck.length - 1)];
    if (_options.isEmpty) {
      _options = List<String>.from(word.options)..shuffle(_random);
    }
    return word;
  }

  List<String> get options => _options;

  /// بيسجل إجابة ويرجّع true لو صح.
  bool answer(String letter) {
    if (isOver) return false;
    final word = _deck[asked];
    asked += 1;
    _options = <String>[];
    final ok = letter == word.missing;
    if (ok) {
      correct += 1;
    } else {
      wrong += 1;
      livesLeft -= 1;
    }
    return ok;
  }

  int get score => asked == 0 ? 0 : (correct * 100 / asked).round();
}
