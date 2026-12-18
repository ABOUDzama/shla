/// تليفون الرسم (Telestrations) word bank and matching, pure and testable.
///
/// The game itself is a chain: the first player draws a secret word, the next
/// player writes what they think it is from the drawing only, the next player
/// draws that guess from the words only, and so on. Only the final reveal
/// shows the whole chain, original word to last guess.
library;

class TelestrationsWords {
  static const List<String> words = [
    'شمس',
    'قمر',
    'بيت',
    'سيارة',
    'قطة',
    'كلب',
    'شجرة',
    'موبايل',
    'قهوة',
    'بيتزا',
    'طايرة',
    'مركب',
    'مفتاح',
    'نظارة',
    'ساعة',
    'كتاب',
    'قلم',
    'كورة',
    'مظلة',
    'تلاجة',
    'سلم',
    'حمار',
    'فيل',
    'سمكة',
    'فراولة',
    'بطيخ',
    'شاي',
    'كوباية',
    'كرسي',
    'باب',
    'شباك',
    'جزمة',
    'قبعة',
    'شنطة',
    'مقص',
    'مروحة',
    'لمبة',
    'صبار',
    'جبل',
    'بحر',
  ];

  /// Three different words to pick the secret one from. [seed] keeps it
  /// repeatable in tests.
  static List<String> choices({int seed = 5, int count = 3}) {
    final pool = List<String>.from(words);
    final picks = <String>[];
    var s = seed;
    for (var i = 0; i < count && pool.isNotEmpty; i++) {
      s = (s * 1103515245 + 12345) & 0x7fffffff;
      picks.add(pool.removeAt(s % pool.length));
    }
    return picks;
  }

  /// Normalises a word so spelling habits do not change the reveal.
  static String normalize(String input) {
    var s = input.trim();
    const diacritics = [
      '\u064B',
      '\u064C',
      '\u064D',
      '\u064E',
      '\u064F',
      '\u0650',
      '\u0651',
      '\u0652',
      '\u0653',
      '\u0654',
      '\u0655',
    ];
    for (final d in diacritics) {
      s = s.replaceAll(d, '');
    }
    s = s.replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا');
    s = s.replaceAll('ى', 'ي').replaceAll('ة', 'ه').replaceAll('ؤ', 'و');
    s = s.replaceAll('ئ', 'ي');
    if (s.startsWith('ال') && s.length > 2) s = s.substring(2);
    s = s.replaceAll(' ', '').replaceAll('ـ', '');
    return s;
  }

  static bool isCorrect(String guess, String answer) {
    if (guess.trim().isEmpty) return false;
    return normalize(guess) == normalize(answer);
  }
}

/// حساب الجولات: السلسلة بتطول بعدد الجولات، مش بعدد اللاعبين.
/// [rounds] = 0 يعني «لحد ما تخرجوا».
class TelestrationsRounds {
  const TelestrationsRounds._();

  static int? totalSteps(int players, int rounds) =>
      rounds == 0 ? null : players * rounds;

  static int roundNumber(int step, int players) => step ~/ players + 1;

  static int playerIndex(int step, int players) => step % players;

  /// آخر خطوة في السلسلة؟ (بيتحسب على الخطوة اللي لسه خلصت)
  static bool endsChain(int step, int players, int rounds) {
    final total = totalSteps(players, rounds);
    return total != null && step + 1 >= total;
  }

  /// في وضع «لحد ما تخرجوا»: وقفة بعد كل لفة كاملة.
  static bool breaksRound(int step, int players, int rounds) =>
      rounds == 0 && (step + 1) % players == 0;
}
