import 'dart:math';

/// كلمة مخفية (hangman) rules, pure and testable.
///
/// Classic hangman: one player sets a secret word, the other guesses letters.
/// Six wrong letters and the guesser is out. Matching ignores the Arabic
/// letter variants people type interchangeably (أ/إ/آ/ا, ى/ي, ة/ه, ؤ/و, ئ/ي)
/// and strips diacritics, so a guess never fails on spelling style alone.
class HangmanEngine {
  HangmanEngine({required String word, this.maxWrong = 6})
    : word = normalize(word);

  final String word;
  final int maxWrong;

  final Set<String> _guessed = <String>{};
  final List<String> _wrong = <String>[];

  static const int defaultMaxWrong = 6;

  /// Arabic letters the on-screen keyboard offers, in alphabet order.
  static const List<String> letters = [
    'ا',
    'ب',
    'ت',
    'ث',
    'ج',
    'ح',
    'خ',
    'د',
    'ذ',
    'ر',
    'ز',
    'س',
    'ش',
    'ص',
    'ض',
    'ط',
    'ظ',
    'ع',
    'غ',
    'ف',
    'ق',
    'ك',
    'ل',
    'م',
    'ن',
    'ه',
    'و',
    'ي',
  ];

  /// Normalizes a word to the form the engine compares against.
  static String normalize(String input) {
    const diacritics =
        '\u064B\u064C\u064D\u064E\u064F\u0650\u0651\u0652\u0653\u0654\u0655\u0640';
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      if (diacritics.contains(ch)) continue;
      buffer.write(switch (ch) {
        'أ' || 'إ' || 'آ' || 'ٱ' => 'ا',
        'ى' => 'ي',
        'ة' => 'ه',
        'ؤ' => 'و',
        'ئ' => 'ي',
        _ => ch,
      });
    }
    return buffer.toString();
  }

  Set<String> get guessed => Set.unmodifiable(_guessed);
  List<String> get wrongLetters => List.unmodifiable(_wrong);

  int get wrongCount => _wrong.length;
  int get heartsLeft => maxWrong - _wrong.length;

  bool get isLost => _wrong.length >= maxWrong;

  bool get isWon {
    for (final rune in word.runes) {
      final ch = String.fromCharCode(rune);
      if (ch == ' ') continue;
      if (!_guessed.contains(ch)) return false;
    }
    return word.replaceAll(' ', '').isNotEmpty;
  }

  bool get isOver => isWon || isLost;

  bool alreadyGuessed(String letter) => _guessed.contains(normalize(letter));

  /// Plays one letter. Returns true when it counted (a new letter), false when
  /// the letter was already used or the round is over.
  bool guess(String letter) {
    if (isOver) return false;
    final ch = normalize(letter);
    if (ch.isEmpty || ch.length > 2) return false;
    if (_guessed.contains(ch)) return false;
    _guessed.add(ch);
    if (!word.contains(ch)) _wrong.add(ch);
    return true;
  }

  /// The word as the guesser sees it: letters stand, the rest are dashes.
  String get masked {
    final parts = <String>[];
    for (final rune in word.runes) {
      final ch = String.fromCharCode(rune);
      if (ch == ' ') {
        parts.add('/');
      } else if (_guessed.contains(ch)) {
        parts.add(ch);
      } else {
        parts.add('_');
      }
    }
    return parts.join(' ');
  }

  String get revealed => word;
}

/// Word pool for the setter to choose from: Egyptian everyday words with the
/// category shown above them.
class HangmanWord {
  const HangmanWord(this.word, this.category);
  final String word;
  final String category;
}

class HangmanWords {
  static const List<HangmanWord> all = [
    HangmanWord('كشري', 'أكل'),
    HangmanWord('ملوخية', 'أكل'),
    HangmanWord('فطير', 'أكل'),
    HangmanWord('بامية', 'أكل'),
    HangmanWord('كنافة', 'أكل'),
    HangmanWord('شاورما', 'أكل'),
    HangmanWord('بطاطس', 'أكل'),
    HangmanWord('عصير', 'أكل'),
    HangmanWord('مكرونة', 'أكل'),
    HangmanWord('بيتزا', 'أكل'),
    HangmanWord('تمساح', 'حيوانات'),
    HangmanWord('زرافة', 'حيوانات'),
    HangmanWord('عصفور', 'حيوانات'),
    HangmanWord('فراشة', 'حيوانات'),
    HangmanWord('أرنب', 'حيوانات'),
    HangmanWord('نملة', 'حيوانات'),
    HangmanWord('حصان', 'حيوانات'),
    HangmanWord('بطريق', 'حيوانات'),
    HangmanWord('دولفين', 'حيوانات'),
    HangmanWord('قرش', 'حيوانات'),
    HangmanWord('الهرم', 'أماكن'),
    HangmanWord('المتحف', 'أماكن'),
    HangmanWord('الإسكندرية', 'أماكن'),
    HangmanWord('أسوان', 'أماكن'),
    HangmanWord('الجيزة', 'أماكن'),
    HangmanWord('المطار', 'أماكن'),
    HangmanWord('المدرسة', 'أماكن'),
    HangmanWord('السينما', 'أماكن'),
    HangmanWord('الشاطئ', 'أماكن'),
    HangmanWord('السوق', 'أماكن'),
    HangmanWord('مباراة', 'رياضة'),
    HangmanWord('ملعب', 'رياضة'),
    HangmanWord('سباحة', 'رياضة'),
    HangmanWord('جولف', 'رياضة'),
    HangmanWord('ملاكمة', 'رياضة'),
    HangmanWord('تنس', 'رياضة'),
    HangmanWord('دراجة', 'رياضة'),
    HangmanWord('حكم', 'رياضة'),
    HangmanWord('تليفون', 'حاجات'),
    HangmanWord('ساعة', 'حاجات'),
    HangmanWord('شنطة', 'حاجات'),
    HangmanWord('مرايا', 'حاجات'),
    HangmanWord('مفتاح', 'حاجات'),
    HangmanWord('نظارة', 'حاجات'),
    HangmanWord('مكنسة', 'حاجات'),
    HangmanWord('مروحة', 'حاجات'),
    HangmanWord('كرسي', 'حاجات'),
    HangmanWord('شباك', 'حاجات'),
  ];

  /// Three different words for the setter to choose from.
  static List<HangmanWord> pickThree(Random random) {
    final pool = List<HangmanWord>.from(all)..shuffle(random);
    return pool.take(3).toList();
  }
}
