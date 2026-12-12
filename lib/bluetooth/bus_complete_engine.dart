import 'dart:math';
import '../games/offline/bus_complete_game.dart';
import 'link_engine.dart';

/// أتوبيس كومبليت over a link, two to four phones. Everyone gets the same
/// letter and the same categories and fills their own answers at the same
/// time. Nobody sees anybody else's answers until the round is closed, which
/// happens when every seat has submitted (or the host closes it). Scoring is
/// the same as offline: a valid answer nobody else wrote is 10, a shared one
/// is 5.
class BusCompleteEngine implements LinkEngine {
  static const int rounds = 3;
  static const int maxLen = 30;

  @override
  String get id => 'bus_complete';

  List<String> names = [];
  List<String> letters = [];
  List<String> cats = [];
  int round = 0;

  /// 'play', 'results' or 'over'.
  String phase = 'play';
  List<Map<String, String>> answers = [];
  List<bool> done = [];
  List<int> totals = [];
  List<int> roundPts = [];

  String get letter => letters.isEmpty ? '' : letters[round];

  @override
  bool get over => phase == 'over';

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    letters = (List.of(BusCompleteGame.letters)..shuffle(rng))
        .take(rounds)
        .toList();
    cats = (List.of(BusCompleteGame.allCategories)..shuffle(rng))
        .take(6)
        .toList();
    round = 0;
    totals = List.filled(n.length, 0);
    _openRound();
  }

  void _openRound() {
    phase = 'play';
    answers = [for (var i = 0; i < names.length; i++) <String, String>{}];
    done = List.filled(names.length, false);
    roundPts = List.filled(names.length, 0);
  }

  void _score() {
    final keys = [for (var i = 0; i < names.length; i++) '$i'];
    final byKey = {for (var i = 0; i < names.length; i++) '$i': answers[i]};
    final s = BusCompleteGame.scoreRound(keys, cats, letter, byKey);
    for (var i = 0; i < names.length; i++) {
      roundPts[i] = s['$i'] ?? 0;
      totals[i] += roundPts[i];
    }
    phase = 'results';
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.isEmpty || seat < 0 || seat >= names.length) return false;
    switch (a['a']) {
      case 'submit':
        if (phase != 'play' || done[seat] || a['round'] != round) return false;
        final raw = a['answers'];
        final mine = <String, String>{};
        if (raw is Map) {
          for (final c in cats) {
            final v = raw[c];
            if (v is String) {
              final t = v.trim();
              mine[c] = t.length > maxLen ? t.substring(0, maxLen) : t;
            }
          }
        }
        answers[seat] = mine;
        done[seat] = true;
        if (done.every((d) => d)) _score();
        return true;
      case 'close':
        if (seat != 0 || phase != 'play' || a['round'] != round) return false;
        for (var i = 0; i < done.length; i++) {
          done[i] = true;
        }
        _score();
        return true;
      case 'next':
        if (phase != 'results' || a['round'] != round) return false;
        if (round + 1 >= rounds) {
          phase = 'over';
        } else {
          round++;
          _openRound();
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
      'letters': letters,
      'cats': cats,
      'round': round,
      'phase': phase,
      'done': done,
      'totals': totals,
      'pts': roundPts,
      // Answers: your own while playing, everyone's once the round is closed.
      'answers': [
        for (var i = 0; i < answers.length; i++)
          (reveal || i == seat) ? answers[i] : <String, String>{},
      ],
    };
  }

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    letters = asNames(v['letters']);
    cats = asNames(v['cats']);
    round = v['round'] is int ? v['round'] as int : 0;
    phase = v['phase'] is String ? v['phase'] as String : 'play';
    done = v['done'] is List
        ? (v['done'] as List).map((e) => e == true).toList()
        : [];
    totals = asInts(v['totals']);
    roundPts = asInts(v['pts']);
    answers = [];
    final a = v['answers'];
    if (a is List) {
      for (final m in a) {
        answers.add({
          if (m is Map)
            for (final e in m.entries) '${e.key}': '${e.value}',
        });
      }
    }
  }
}
