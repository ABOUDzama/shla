import 'dart:math';
import '../games/offline/blocade_logic.dart';
import 'link_engine.dart';

/// بلوكيد over a link. Wraps the offline [BlocadeGame] unchanged (Quoridor
/// rules: step or place a wall, jumps, walls may never close the last path).
/// Two phones = 2-player Blocade, 10 walls each. The host validates every
/// move and wall with the offline code.
class BlocadeEngine implements LinkEngine {
  @override
  String get id => 'blocade';

  List<String> names = [];
  BlocadeGame game = BlocadeGame(playerCount: 2);

  @override
  bool get over => game.winner != null;
  int get current => game.current;
  int? get winner => game.winner;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    game = BlocadeGame(playerCount: 2, random: rng);
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (over || seat != game.current) return false;
    switch (a['a']) {
      case 'move':
        final r = a['r'], c = a['c'];
        if (r is! int || c is! int) return false;
        return game.move(seat, Cell(r, c));
      case 'wall':
        final r = a['r'], c = a['c'], h = a['h'];
        if (r is! int || c is! int || h is! bool) return false;
        return game.placeWall(Wall(r, c, h));
    }
    return false;
  }

  static int _k(int r, int c) => r * 8 + c;

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'pawns': [
      for (final p in game.pawns) [p.r, p.c],
    ],
    'walls': game.wallsLeft,
    'placed': [
      for (final w in game.placed) [w.r, w.c, w.horizontal, w.owner],
    ],
    'cur': game.current,
    'win': game.winner,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    final p = v['pawns'];
    if (p is List && p.length == 2) {
      game.pawns = [
        for (final e in p)
          (e is List && e.length == 2 && e[0] is int && e[1] is int)
              ? Cell(e[0] as int, e[1] as int)
              : const Cell(0, 0),
      ];
    }
    final wl = asInts(v['walls']);
    if (wl.length == 2) game.wallsLeft = wl;
    game.hWalls.clear();
    game.vWalls.clear();
    game.placed.clear();
    final pl = v['placed'];
    if (pl is List) {
      for (final e in pl) {
        if (e is List &&
            e.length == 4 &&
            e[0] is int &&
            e[1] is int &&
            e[2] is bool) {
          final r = e[0] as int, c = e[1] as int, h = e[2] as bool;
          (h ? game.hWalls : game.vWalls).add(_k(r, c));
          game.placed.add(Wall(r, c, h, e[3] is int ? e[3] as int : -1));
        }
      }
    }
    game.current = v['cur'] == 1 ? 1 : 0;
    game.winner = v['win'] is int ? v['win'] as int : null;
  }
}
