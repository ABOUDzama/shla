import 'dart:math';
import '../games/offline/never_have_i_game.dart';
import 'link_engine.dart';

/// أنا عمري ما over a link. Same rules as offline: statements come from a
/// shuffled order, the reader rotates, each person who did it confesses
/// (+1, tap again to take back), the game lasts 3 statements per player.
/// On a link each player can only confess for themselves.
class NeverHaveEngine implements LinkEngine {
  @override
  String get id => 'never_have_i';

  List<String> names = [];
  List<int> order = [];
  List<int> confessions = [];
  Set<int> confessedNow = {};
  int turn = 0;

  int get maxTurns => names.length * 3;
  int get reader => names.isEmpty ? 0 : turn % names.length;
  @override
  bool get over =>
      names.isNotEmpty && (turn >= maxTurns || turn >= order.length);

  String get statement =>
      NeverHaveIGame.statements[order[turn] % NeverHaveIGame.statements.length];

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    order = poolOrder ?? NeverHaveIGame.shuffledOrder(rng);
    confessions = List.filled(n.length, 0);
    confessedNow = {};
    turn = 0;
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (over || seat < 0 || seat >= names.length) return false;
    switch (a['a']) {
      case 'toggle':
        // A player may only confess for their own seat.
        if (confessedNow.contains(seat)) {
          confessedNow.remove(seat);
          confessions[seat] -= 1;
        } else {
          confessedNow.add(seat);
          confessions[seat] += 1;
        }
        return true;
      case 'next':
        // Stale guard: both phones may tap "next" at once.
        if (a['turn'] != turn) return false;
        turn++;
        confessedNow = {};
        return true;
    }
    return false;
  }

  List<int> get winners {
    if (confessions.isEmpty) return [];
    final best = confessions.reduce(max);
    return [
      for (var i = 0; i < confessions.length; i++)
        if (confessions[i] == best) i,
    ];
  }

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'order': order,
    'conf': confessions,
    'now': confessedNow.toList(),
    'turn': turn,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    order = asInts(v['order']);
    confessions = asInts(v['conf']);
    confessedNow = asInts(v['now']).toSet();
    turn = v['turn'] is int ? v['turn'] as int : 0;
  }
}
