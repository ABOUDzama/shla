import 'dart:math';
import '../games/offline/would_rather_game.dart';
import 'link_engine.dart';

/// لو خيروك over a link, two to four phones. Each phone shows the same
/// question; everybody votes in secret on their own phone. Only when every
/// seat has voted (or the host reveals) does anyone see who chose what.
/// There are no points, it is a talking game: eight questions, then it ends.
class WouldRatherEngine implements LinkEngine {
  static const int rounds = 8;

  @override
  String get id => 'would_rather';

  List<String> names = [];
  List<int> order = [];
  int round = 0;
  bool revealed = false;

  /// votes[seat]: 0 or 1, or -1 when not voted. A guest only ever holds its
  /// own vote until the reveal.
  List<int> votes = [];

  static int _q(int i) => WouldRatherGame.questions.length;

  String get optionA =>
      WouldRatherGame.questions[order[round] % _q(0)].a;
  String get optionB =>
      WouldRatherGame.questions[order[round] % _q(0)].b;

  List<bool> get voted => [for (final v in votes) v >= 0];

  @override
  bool get over => names.isNotEmpty && round >= rounds;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    order = List<int>.generate(WouldRatherGame.questions.length, (i) => i)
      ..shuffle(rng);
    round = 0;
    _open();
  }

  void _open() {
    revealed = false;
    votes = List.filled(names.length, -1);
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.isEmpty || over || seat < 0 || seat >= names.length) return false;
    switch (a['a']) {
      case 'vote':
        final pick = a['pick'];
        if (revealed || votes[seat] >= 0 || a['round'] != round) return false;
        if (pick != 0 && pick != 1) return false;
        votes[seat] = pick as int;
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
        (revealed || i == seat) ? votes[i] : -2,
    ],
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    order = asInts(v['order']);
    round = v['round'] is int ? v['round'] as int : 0;
    revealed = v['revealed'] == true;
    final voted = v['voted'] is List
        ? (v['voted'] as List).map((e) => e == true).toList()
        : <bool>[];
    final raw = asInts(v['votes']);
    // -2 means "hidden from you": keep it as "voted" without the choice.
    votes = [
      for (var i = 0; i < raw.length; i++)
        raw[i] == -2 ? (i < voted.length && voted[i] ? -3 : -1) : raw[i],
    ];
  }
}
