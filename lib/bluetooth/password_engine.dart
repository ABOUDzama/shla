import 'dart:math';
import '../games/offline/password_game.dart';
import 'link_engine.dart';

/// كلمة السر over a link. Same rules as the offline game: every player is
/// the clue-giver once (rounds = players); only the giver sees the word;
/// a correct guess scores the guesser +2 and the giver +1.
/// Better than offline: the word is physically only on the giver's phone.
class PasswordEngine implements LinkEngine {
  @override
  String get id => 'password';

  List<String> names = [];
  List<int> scores = [];
  List<int> order = [];
  int round = 0; // rounds played
  bool wordSeen = false;
  bool done = false;
  List<String> get pool => PasswordGame.words;

  int get totalRounds => names.length;
  int get giver => names.isEmpty ? 0 : round % names.length;
  @override
  bool get over => done;

  int _wordIndex = 0; // index into pool for the current round

  /// The secret word as [seat] may see it (null unless seat is the giver).
  String? wordFor(int seat) =>
      (!done && seat == giver && _wordIndex >= 0 && _wordIndex < pool.length)
      ? pool[_wordIndex]
      : null;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    scores = List.filled(n.length, 0);
    order = poolOrder ?? (List.generate(pool.length, (i) => i)..shuffle(rng));
    round = 0;
    done = false;
    _pick();
  }

  void _pick() {
    wordSeen = false;
    _wordIndex = order.isEmpty ? 0 : order[round % order.length] % pool.length;
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (done || seat != giver) return false; // only the clue-giver acts
    switch (a['a']) {
      case 'seen':
        wordSeen = true;
        return true;
      case 'guessed':
        final by = a['by'];
        if (!wordSeen || by is! int || by == giver) return false;
        if (by < 0 || by >= names.length) return false;
        scores[by] += 2;
        scores[giver] += 1;
        _advance();
        return true;
      case 'none':
        if (!wordSeen) return false;
        _advance();
        return true;
    }
    return false;
  }

  void _advance() {
    round++;
    if (round >= totalRounds) {
      done = true;
    } else {
      _pick();
    }
  }

  List<int> get winners {
    if (scores.isEmpty) return [];
    final top = scores.reduce(max);
    return [
      for (var i = 0; i < scores.length; i++)
        if (scores[i] == top) i,
    ];
  }

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'scores': scores,
    'round': round,
    'seen': wordSeen,
    'done': done,
    'word': wordFor(seat),
  };

  /// Guest mirror: the word the host sent for this seat.
  String? mirrorWord;
  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    scores = asInts(v['scores']);
    round = v['round'] is int ? v['round'] as int : 0;
    wordSeen = v['seen'] == true;
    done = v['done'] == true;
    mirrorWord = v['word'] is String ? v['word'] as String : null;
  }
}
