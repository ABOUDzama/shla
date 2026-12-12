import 'dart:math';
import 'link_engine.dart';

/// أول حرف over a link, two to four phones. Each round draws a letter and a
/// category; the players take turns naming something in that category that
/// starts with the letter. A word already said is refused. Two rounds each,
/// then the highest score wins.
class FirstLetterEngine implements LinkEngine {
  static const int roundsEach = 2;

  static const List<String> categories = [
    'فواكه',
    'حيوانات',
    'بلاد',
    'أكلات',
    'حاجات في المطبخ',
    'ماركات',
    'أفلام',
    'ملابس',
  ];

  static const List<String> letters = [
    'ا',
    'ب',
    'ت',
    'ج',
    'ح',
    'خ',
    'د',
    'ر',
    'ز',
    'س',
    'ش',
    'ص',
    'ط',
    'ع',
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

  @override
  String get id => 'first_letter';

  List<String> names = [];
  List<String> said = [];
  List<int> by = [];
  List<int> scores = [];
  List<int> letterOrder = [];
  List<int> catOrder = [];
  int round = 0;
  int turn = 0;

  @override
  bool get over => names.isNotEmpty && said.length >= names.length * roundsEach;

  int get seatOnTurn => names.isEmpty ? 0 : turn % names.length;

  String get letter => letterOrder.isEmpty
      ? ''
      : letters[letterOrder[round % letterOrder.length]];

  String get category => catOrder.isEmpty
      ? ''
      : categories[catOrder[round % catOrder.length]];

  /// The words said in the round on screen only.
  List<String> get roundWords {
    final per = names.length;
    final start = (round * per).clamp(0, said.length);
    final end = ((round + 1) * per).clamp(0, said.length);
    return said.sublist(start, end);
  }

  static String norm(String w) => w
      .trim()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('\u0640', '');

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    said = [];
    by = [];
    scores = List.filled(names.length, 0);
    letterOrder = List<int>.generate(letters.length, (i) => i)
      ..shuffle(rng);
    catOrder = List<int>.generate(categories.length, (i) => i)..shuffle(rng);
    round = 0;
    turn = 0;
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.isEmpty || over || seat < 0 || seat >= names.length) return false;
    if (a['a'] != 'word' || seat != seatOnTurn) return false;
    final raw = a['word'];
    if (raw is! String) return false;
    final w = raw.trim();
    if (w.length < 2 || w.length > 24 || w.contains(' ')) return false;
    final n = norm(w);
    if (!n.startsWith(letter)) return false;
    if (said.map(norm).contains(n)) return false; // already said this game
    said.add(w);
    by.add(seat);
    scores[seat]++;
    turn = (turn + 1) % names.length;
    if (said.length % names.length == 0 && !over) round++;
    return true;
  }

  List<int> get winners {
    if (!over) return const [];
    final top = scores.reduce(max);
    return [
      for (var i = 0; i < scores.length; i++)
        if (scores[i] == top) i,
    ];
  }

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'said': said,
    'by': by,
    'scores': scores,
    'turn': turn,
    'round': round,
    'letter': letter,
    'cat': category,
    'roundWords': roundWords,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    said = v['said'] is List
        ? (v['said'] as List).map((e) => '$e').toList()
        : <String>[];
    by = asInts(v['by']);
    scores = asInts(v['scores']);
    turn = v['turn'] is int ? v['turn'] as int : 0;
    round = v['round'] is int ? v['round'] as int : 0;
    // A guest holds no pools; the host sends the drawn letter and category
    // through a one-item order so both phones agree without the full lists.
    final l = v['letter'];
    final c = v['cat'];
    if (l is String && l.isNotEmpty) {
      final i = letters.indexOf(l);
      letterOrder = [i < 0 ? 0 : i];
    }
    if (c is String && c.isNotEmpty) {
      final i = categories.indexOf(c);
      catOrder = [i < 0 ? 0 : i];
    }
  }
}
