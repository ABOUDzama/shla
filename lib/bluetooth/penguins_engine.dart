import 'dart:math';
import '../games/offline/penguins_logic.dart';
import 'link_engine.dart';

/// حرب البطاريق over a link: the offline [PenguinDuel] physics unchanged.
/// The shooter sends angle and power; the host simulates the whole flight
/// (fixed 1/60 s steps), decides hit, berg block or miss, passes the turn and
/// broadcasts the result together with the shot so both phones animate the
/// same throw. Seat 0 = left penguin.
class PenguinsEngine implements LinkEngine {
  @override
  String get id => 'penguins';

  static const double dt = 1 / 60;

  List<String> names = [];
  PenguinDuel duel = PenguinDuel();

  // Last shot, for the animation on both phones.
  int shotSeq = 0;
  int shotSeat = 0;
  double shotAngle = 0;
  double shotPower = 0;
  String shotOutcome = '';

  @override
  bool get over => duel.winner != null;
  int get turn => duel.turn;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    duel = PenguinDuel();
    shotSeq = 0;
    shotOutcome = '';
  }

  /// Runs a shot on a scratch duel to completion; returns the outcome.
  static String simulate(PenguinDuel d, double angle, double power) {
    d.shoot(angle, power);
    for (var i = 0; i < 4000; i++) {
      final o = d.step(dt);
      if (o != null) return o;
    }
    d.flying = false;
    d.turn = 1 - d.turn;
    return 'miss';
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (over || seat != duel.turn || a['a'] != 'shoot') return false;
    final ang = a['ang'], pow = a['pow'];
    if (ang is! num || pow is! num) return false;
    final angle = ang.toDouble().clamp(-90.0, 90.0);
    final power = pow.toDouble().clamp(0.1, 1.0);
    shotSeat = seat;
    shotAngle = angle;
    shotPower = power;
    shotOutcome = simulate(duel, angle, power);
    shotSeq++;
    return true;
  }

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'turn': duel.turn,
    'win': duel.winner,
    'seq': shotSeq,
    'sSeat': shotSeat,
    'sAng': shotAngle,
    'sPow': shotPower,
    'sOut': shotOutcome,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    duel.turn = v['turn'] == 1 ? 1 : 0;
    duel.winner = v['win'] is int ? v['win'] as int : null;
    duel.flying = false;
    shotSeq = v['seq'] is int ? v['seq'] as int : 0;
    shotSeat = v['sSeat'] == 1 ? 1 : 0;
    shotAngle = v['sAng'] is num ? (v['sAng'] as num).toDouble() : 0;
    shotPower = v['sPow'] is num ? (v['sPow'] as num).toDouble() : 0;
    shotOutcome = v['sOut'] is String ? v['sOut'] as String : '';
  }
}
