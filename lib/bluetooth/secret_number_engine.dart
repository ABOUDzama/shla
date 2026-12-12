import 'dart:math';
import 'link_engine.dart';

/// الرقم السري: a game for phones in the same room. One seat picks a number
/// between 1 and 100 and keeps it on their own phone; the others take turns
/// guessing and the range narrows with every miss. Guess it and you take five
/// points; every wrong guess pays the picker one. Everybody picks once.
class SecretNumberEngine implements LinkEngine {
  static const int lowest = 1;
  static const int highest = 100;

  @override
  String get id => 'secret_number';

  List<String> names = [];
  List<int> scores = [];
  List<int> roundPts = [];
  int round = 0;

  /// set -> guess -> results
  String phase = 'set';
  int secret = 0;
  int low = lowest;
  int high = highest;
  int turn = 0;
  List<int> guesses = [];
  List<int> guessBy = [];
  int guesser = -1;

  @override
  bool get over => names.isNotEmpty && round >= names.length;

  /// The seat picking this round.
  int get pickerSeat => names.isEmpty ? 0 : round % names.length;

  int get seatOnTurn => names.isEmpty ? 0 : turn % names.length;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    scores = List.filled(names.length, 0);
    roundPts = List.filled(names.length, 0);
    round = 0;
    _open();
  }

  void _open() {
    phase = 'set';
    secret = 0;
    low = lowest;
    high = highest;
    guesses = [];
    guessBy = [];
    guesser = -1;
    roundPts = List.filled(names.length, 0);
    turn = (pickerSeat + 1) % (names.isEmpty ? 1 : names.length);
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.isEmpty || over || seat < 0 || seat >= names.length) return false;
    if (a['round'] != round) return false;
    switch (a['a']) {
      case 'set':
        if (phase != 'set' || seat != pickerSeat) return false;
        final v = a['value'];
        if (v is! int || v < lowest || v > highest) return false;
        secret = v;
        phase = 'guess';
        return true;
      case 'guess':
        if (phase != 'guess' || seat != seatOnTurn) return false;
        final v = a['value'];
        if (v is! int || v < lowest || v > highest) return false;
        guesses.add(v);
        guessBy.add(seat);
        if (v == secret) {
          guesser = seat;
          roundPts[seat] = 5;
          scores[seat] += 5;
          phase = 'results';
          return true;
        }
        if (v < secret) {
          if (v + 1 > low) low = v + 1;
        } else {
          if (v - 1 < high) high = v - 1;
        }
        roundPts[pickerSeat] = roundPts[pickerSeat] + 1;
        scores[pickerSeat] += 1;
        _advanceTurn();
        return true;
      case 'next':
        if (seat != 0 || phase != 'results') return false;
        round++;
        if (!over) _open();
        return true;
    }
    return false;
  }

  void _advanceTurn() {
    for (var i = 1; i <= names.length; i++) {
      final next = (turn + i) % names.length;
      if (next != pickerSeat) {
        turn = next;
        return;
      }
    }
  }

  List<int> get winners {
    if (!over) return const [];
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
    'roundPts': roundPts,
    'round': round,
    'phase': phase,
    'picker': pickerSeat,
    // The number lives on the picker's phone only.
    'secret': (seat == pickerSeat || phase == 'results') ? secret : 0,
    'low': low,
    'high': high,
    'guesses': guesses,
    'guessBy': guessBy,
    'turn': turn,
    'guesser': phase == 'results' ? guesser : -1,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    scores = asInts(v['scores']);
    roundPts = asInts(v['roundPts']);
    round = v['round'] is int ? v['round'] as int : 0;
    phase = v['phase'] is String ? v['phase'] as String : 'set';
    final p = v['picker'];
    pickerCache = p is int ? p : 0;
    final s = v['secret'];
    secret = s is int ? s : 0;
    final lo = v['low'];
    low = lo is int ? lo : lowest;
    final hi = v['high'];
    high = hi is int ? hi : highest;
    guesses = asInts(v['guesses']);
    guessBy = asInts(v['guessBy']);
    turn = v['turn'] is int ? v['turn'] as int : 0;
    final g = v['guesser'];
    guesser = g is int ? g : -1;
  }

  int pickerCache = 0;
}
