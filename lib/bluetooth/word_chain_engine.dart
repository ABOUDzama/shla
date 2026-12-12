import 'dart:math';
import 'link_engine.dart';

/// سلسلة الكلمات over a link, two to four phones. A word is on the table;
/// each player in turn adds a word that starts with the last letter of the
/// one before it. A word already used is refused. Three words each, then the
/// highest score wins.
class WordChainEngine implements LinkEngine {
  static const int turnsEach = 3;
  static const List<String> starters = [
    'تفاح',
    'قمر',
    'بحر',
    'شمس',
    'ليمون',
    'كتاب',
    'نور',
    'رمان',
  ];

  @override
  String get id => 'word_chain';

  List<String> names = [];
  List<String> chain = [];
  List<int> by = [];
  List<int> scores = [];
  int turn = 0;

  @override
  bool get over => names.isNotEmpty && chain.length > names.length * turnsEach;

  int get seatOnTurn => names.isEmpty ? 0 : turn % names.length;

  static String norm(String w) => w
      .trim()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('\u0640', '');

  /// The letter the next word has to start with.
  String get need {
    if (chain.isEmpty) return '';
    final r = norm(chain.last).runes.toList();
    return r.isEmpty ? '' : String.fromCharCode(r.last);
  }

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    final start = starters[rng.nextInt(starters.length)];
    chain = [start];
    by = [-1];
    scores = List.filled(names.length, 0);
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
    if (chain.map(norm).contains(n)) return false; // already on the table
    if (!n.startsWith(need)) return false;
    chain.add(w);
    by.add(seat);
    scores[seat]++;
    turn = (turn + 1) % names.length;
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
    'chain': chain,
    'by': by,
    'scores': scores,
    'turn': turn,
    'need': need,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    chain = v['chain'] is List
        ? (v['chain'] as List).map((e) => '$e').toList()
        : <String>[];
    by = asInts(v['by']);
    scores = asInts(v['scores']);
    turn = v['turn'] is int ? v['turn'] as int : 0;
  }
}
