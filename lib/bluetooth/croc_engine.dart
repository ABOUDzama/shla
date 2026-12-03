import 'dart:math';
import '../games/offline/croc_logic.dart';
import 'link_engine.dart';

/// تمساح الشلة over a link: wraps the offline [CrocGame] unchanged. Two
/// phones = two players; whoever pulls the sore tooth is out, so the other
/// wins. The sore tooth stays on the host and is never sent.
class CrocEngine implements LinkEngine {
  @override
  String get id => 'croc';

  List<String> names = [];
  CrocGame game = CrocGame(playerCount: 2);

  @override
  bool get over => game.isOver;
  int get current => game.currentPlayer;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    game = CrocGame(playerCount: 2, random: rng);
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (over || seat != game.currentPlayer || a['a'] != 'pull') return false;
    final t = a['t'];
    if (t is! int || !game.standing.contains(t)) return false;
    game.pull(t);
    return true;
  }

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'pulled': game.pulled.toList(),
    'out': game.eliminated.toList(),
    'cur': game.currentPlayer,
    'chomp': game.lastChomped,
    'win': game.winner,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    game.pulled
      ..clear()
      ..addAll(asInts(v['pulled']).where((t) => t >= 0 && t < game.toothCount));
    game.eliminated
      ..clear()
      ..addAll(asInts(v['out']).where((p) => p == 0 || p == 1));
    game.currentPlayer = v['cur'] == 1 ? 1 : 0;
    game.lastChomped = v['chomp'] is int ? v['chomp'] as int : null;
    game.winner = v['win'] is int ? v['win'] as int : null;
  }
}
