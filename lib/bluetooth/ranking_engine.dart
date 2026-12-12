import 'dart:math';
import '../data/ranking_challenge_data.dart';
import '../games/offline/ranking_challenge_game.dart';
import 'link_engine.dart';

/// تحدي الترتيب over a link, two to four phones. Everyone sees the same
/// shuffled items and arranges them privately; when every seat has locked in
/// (or the host closes the round) the true order and every arrangement are
/// shown and scored: 3 for the exact place, 1 for one place off. The true
/// order is never sent to a guest before the round is closed.
class RankingEngine implements LinkEngine {
  static const int rounds = 3;

  @override
  String get id => 'ranking';

  List<String> names = [];
  List<int> deckOrder = []; // host only: which deck each round uses
  List<List<String>> shuffles = []; // the start order of each round
  List<String> topics = [];
  int round = 0;
  String phase = 'play'; // play, results, over

  /// The true order of the current round: empty on a guest while playing.
  List<String> truth = [];
  List<List<String>?> guesses = [];
  List<int> totals = [];
  List<int> roundPts = [];

  List<String> get shuffled => shuffles.isEmpty ? [] : shuffles[round];
  String get topic => topics.isEmpty ? '' : topics[round];
  bool get isHostCopy => deckOrder.isNotEmpty;

  @override
  bool get over => phase == 'over';

  List<bool> get done => [for (final g in guesses) g != null];

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    final idx = List<int>.generate(rankingChallengeDecks.length, (i) => i)
      ..shuffle(rng);
    deckOrder = idx.take(rounds).toList();
    topics = [
      for (final d in deckOrder)
        rankingChallengeDecks[d]['topic'] as String,
    ];
    shuffles = [
      for (final d in deckOrder)
        (List<String>.from(rankingChallengeDecks[d]['items'] as List)
          ..shuffle(rng)),
    ];
    round = 0;
    totals = List.filled(n.length, 0);
    _open();
  }

  List<String> _truthOf(int r) =>
      List<String>.from(rankingChallengeDecks[deckOrder[r]]['items'] as List);

  void _open() {
    phase = 'play';
    truth = _truthOf(round);
    guesses = List.filled(names.length, null);
    roundPts = List.filled(names.length, 0);
  }

  void _score() {
    for (var i = 0; i < names.length; i++) {
      final g = guesses[i];
      roundPts[i] = g == null ? 0 : RankingChallengeGame.scoreGuess(g, truth);
      totals[i] += roundPts[i];
    }
    phase = 'results';
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.isEmpty || seat < 0 || seat >= names.length) return false;
    switch (a['a']) {
      case 'submit':
        if (phase != 'play' || guesses[seat] != null || a['round'] != round) {
          return false;
        }
        final raw = a['order'];
        if (raw is! List) return false;
        final g = raw.map((e) => '$e').toList();
        final want = List.of(truth)..sort();
        final got = List.of(g)..sort();
        if (g.length != truth.length || want.join('|') != got.join('|')) {
          return false; // must be exactly the same items
        }
        guesses[seat] = g;
        if (guesses.every((x) => x != null)) _score();
        return true;
      case 'close':
        if (seat != 0 || phase != 'play' || a['round'] != round) return false;
        _score();
        return true;
      case 'next':
        if (phase != 'results' || a['round'] != round) return false;
        if (round + 1 >= rounds) {
          phase = 'over';
        } else {
          round++;
          _open();
        }
        return true;
    }
    return false;
  }

  List<int> get winners {
    if (totals.isEmpty) return [];
    final best = totals.reduce(max);
    return [
      for (var i = 0; i < totals.length; i++)
        if (totals[i] == best) i,
    ];
  }

  @override
  Map<String, dynamic> view(int seat) {
    final reveal = phase != 'play';
    return {
      'names': names,
      'topics': topics,
      'shuffles': shuffles,
      'round': round,
      'phase': phase,
      'totals': totals,
      'pts': roundPts,
      'done': done,
      if (reveal) 'truth': truth,
      'guesses': [
        for (var i = 0; i < guesses.length; i++)
          (reveal || i == seat) ? guesses[i] : null,
      ],
      // Which seats have locked in, without saying how.
      'has': [for (final g in guesses) g != null],
    };
  }

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    topics = asNames(v['topics']);
    shuffles = v['shuffles'] is List
        ? (v['shuffles'] as List).map((e) => asNames(e)).toList()
        : [];
    round = v['round'] is int ? v['round'] as int : 0;
    phase = v['phase'] is String ? v['phase'] as String : 'play';
    totals = asInts(v['totals']);
    roundPts = asInts(v['pts']);
    truth = v['truth'] is List ? asNames(v['truth']) : [];
    final has = v['has'] is List
        ? (v['has'] as List).map((e) => e == true).toList()
        : <bool>[];
    final g = v['guesses'];
    guesses = [
      for (var i = 0; i < names.length; i++)
        (g is List && i < g.length && g[i] is List)
            ? asNames(g[i])
            : (i < has.length && has[i] ? <String>[] : null),
    ];
    deckOrder = [];
  }
}
