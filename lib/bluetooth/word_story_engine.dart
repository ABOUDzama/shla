import 'dart:math';
import 'link_engine.dart';

/// كلمة بكلمة over a link, two to four phones. The group writes one story a
/// word at a time, in turn order: every phone sees the story as it grows, and
/// only the seat on turn may add a word. Twelve words, then the whole story is
/// read back. The host can take back the last word when it came out wrong.
class WordStoryEngine implements LinkEngine {
  static const int wordsPerStory = 12;

  @override
  String get id => 'word_story';

  List<String> names = [];
  List<String> words = [];
  List<int> by = []; // the seat that wrote each word
  int turn = 0;

  @override
  bool get over => names.isNotEmpty && words.length >= wordsPerStory;

  int get seatOnTurn => names.isEmpty ? 0 : turn % names.length;

  String get story => words.join(' ');

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    words = [];
    by = [];
    turn = 0;
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.isEmpty || seat < 0 || seat >= names.length) return false;
    switch (a['a']) {
      case 'word':
        if (over || seat != seatOnTurn) return false;
        final raw = a['word'];
        if (raw is! String) return false;
        final w = raw.trim();
        // One word, no spaces, like the game on one phone.
        if (w.isEmpty || w.length > 24 || w.contains(' ')) return false;
        words.add(w);
        by.add(seat);
        turn = (turn + 1) % names.length;
        return true;
      case 'undo':
        if (seat != 0 || words.isEmpty) return false;
        words.removeLast();
        by.removeLast();
        turn = (turn + names.length - 1) % names.length;
        return true;
    }
    return false;
  }

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'words': words,
    'by': by,
    'turn': turn,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    words = v['words'] is List
        ? (v['words'] as List).map((e) => '$e').toList()
        : <String>[];
    by = asInts(v['by']);
    turn = v['turn'] is int ? v['turn'] as int : 0;
  }
}
