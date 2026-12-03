/// تليفون الرسم (Telestrations) rules and word bank, pure and testable.
///
/// One phone goes round the group: one player draws a secret word, the next
/// player guesses what the drawing is. A correct guess scores a point, then
/// the phone passes and the other player draws. Four rounds, most points wins.
library;

class TelestrationsEngine {
  TelestrationsEngine({int rounds = 4, int seed = 5}) {
    this.rounds = rounds;
    this.seed = seed;
    start();
  }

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

  late int rounds;
  late int seed;
  int round = 1;
  int turn = 1;
  int score1 = 0;
  int score2 = 0;
  String currentWord = '';
  List<String> currentChoices = const [];
  bool over = false;
  int? winner;
  int streakSeed = 0;

  void start() {
    round = 1;
    turn = 1;
    score1 = 0;
    score2 = 0;
    over = false;
    winner = null;
    streakSeed = seed;
    _newWord();
  }

  void _newWord() {
    final picks = <String>[];
    var s = streakSeed;
    final pool = List<String>.from(words);
    for (var i = 0; i < 3 && pool.isNotEmpty; i++) {
      s = (s * 1103515245 + 12345) & 0x7fffffff;
      final j = s % pool.length;
      picks.add(pool.removeAt(j));
    }
    streakSeed = s;
    currentChoices = picks;
    currentWord = picks.first;
  }

  /// The drawer picked one of the three offered words.
  void chooseWord(String word) {
    if (currentChoices.contains(word)) currentWord = word;
  }

  /// Player one is seats 1 and 2 (two people on one phone).
  int scoreOf(int player) => player == 1 ? score1 : score2;

  /// Normalises a word so spelling habits do not cost a point.
  static String normalize(String input) {
    var s = input.trim();
    const diacritics = ['\u064B', '\u064C', '\u064D', '\u064E', '\u064F',
      '\u0650', '\u0651', '\u0652', '\u0653', '\u0654', '\u0655'];
    for (final d in diacritics) {
      s = s.replaceAll(d, '');
    }
    s = s.replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا');
    s = s.replaceAll('ى', 'ي').replaceAll('ة', 'ه').replaceAll('ؤ', 'و');
    s = s.replaceAll('ئ', 'ي');
    if (s.startsWith('ال') && s.length > 2) s = s.substring(2);
    s = s.replaceAll(' ', '');
    s = s.replaceAll('ـ', '');
    return s;
  }

  /// Same as [normalize]; kept as an explicit name for tests.
  static String normalizeSafe(String input) => normalize(input);

  static bool isCorrect(String guess, String answer) {
    if (guess.trim().isEmpty) return false;
    return normalize(guess) == normalize(answer);
  }

  /// Records the guess for the player who is guessing (the one not drawing).
  bool submitGuess(String guess) {
    if (over) return false;
    final correct = isCorrect(guess, currentWord);
    if (correct) {
      if (turn == 1) {
        score2++;
      } else {
        score1++;
      }
    }
    return correct;
  }

  /// Moves to the next half round; ends the game after the last one.
  void nextRound() {
    if (over) return;
    if (turn == 1) {
      turn = 2;
    } else {
      turn = 1;
      round++;
    }
    if (round > rounds) {
      over = true;
      if (score1 > score2) {
        winner = 1;
      } else if (score2 > score1) {
        winner = 2;
      }
      return;
    }
    _newWord();
  }

  int get roundsPlayed => round > rounds ? rounds : round;
}
