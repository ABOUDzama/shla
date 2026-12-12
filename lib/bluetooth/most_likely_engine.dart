import 'dart:math';
import '../data/most_likely_data.dart';
import 'link_engine.dart';

/// مين فينا؟ over a link, two to four phones. A question like "who is most
/// likely to..." comes up, everybody secretly picks one player (themselves
/// included) on their own phone, and the votes show together once everyone
/// has voted or the host reveals. Talking game: eight questions, no points.
class MostLikelyEngine implements LinkEngine {
  static const int rounds = 8;

  @override
  String get id => 'most_likely';

  List<String> names = [];
  List<int> order = [];
  int round = 0;
  bool revealed = false;

  /// votes[seat] = the seat voted for, -1 none; -3 on a phone that may not
  /// see it yet (voted, choice hidden).
  List<int> votes = [];

  String get prompt => mostLikelyPrompts[order[round] % mostLikelyPrompts.length];

  List<bool> get voted => [for (final v in votes) v >= 0 || v == -3];

  @override
  bool get over => names.isNotEmpty && round >= rounds;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    order = List<int>.generate(mostLikelyPrompts.length, (i) => i)
      ..shuffle(rng);
    round = 0;
    _open();
  }

  void _open() {
    revealed = false;
    votes = List.filled(names.length, -1);
  }

  /// How many votes each seat got (valid once revealed).
  List<int> get tally {
    final t = List.filled(names.length, 0);
    for (final v in votes) {
      if (v >= 0 && v < t.length) t[v]++;
    }
    return t;
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.isEmpty || over || seat < 0 || seat >= names.length) return false;
    switch (a['a']) {
      case 'vote':
        final pick = a['pick'];
        if (revealed || votes[seat] != -1 || a['round'] != round) return false;
        if (pick is! int || pick < 0 || pick >= names.length) return false;
        votes[seat] = pick;
        if (votes.every((v) => v >= 0)) revealed = true;
        return true;
      case 'reveal':
        if (seat != 0 || revealed || a['round'] != round) return false;
        revealed = true;
        return true;
      case 'next':
        if (!revealed || a['round'] != round) return false;
        round++;
        if (!over) _open();
        return true;
    }
    return false;
  }

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'order': order,
    'round': round,
    'revealed': revealed,
    'voted': voted,
    'votes': [
      for (var i = 0; i < votes.length; i++)
        (revealed || i == seat) ? votes[i] : (votes[i] >= 0 ? -3 : -1),
    ],
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    order = asInts(v['order']);
    round = v['round'] is int ? v['round'] as int : 0;
    revealed = v['revealed'] == true;
    votes = asInts(v['votes']);
  }
}
