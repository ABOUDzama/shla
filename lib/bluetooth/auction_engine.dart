import 'dart:math';
import 'link_engine.dart';

/// المزاد: a game built for phones in the same room. Each round a sealed prize
/// goes under the hammer and nobody knows what it is worth. Everybody bids in
/// secret on their own phone; the highest bid takes the prize and pays the bid
/// out of the points it is worth. If two players bid the same, nobody gets it.
/// Four prizes, then the highest score wins.
class AuctionEngine implements LinkEngine {
  static const int rounds = 4;
  static const int maxBid = 5;

  static const List<String> prizes = [
    'صندوق مقفول',
    'برطمان غامض',
    'تذكرة مختومة',
    'كوباية ملفوفة',
    'مظلة مسكرة',
    'كرتونة مقلوبة',
  ];

  @override
  String get id => 'auction';

  List<String> names = [];
  List<int> scores = [];
  List<int> roundPts = [];
  int round = 0;

  /// bid -> results
  String phase = 'bid';
  String prizeText = '';
  int value = 0;
  List<int> bids = [];
  int winner = -2; // -2 not decided, -1 nobody, else the seat
  List<int> order = [];
  Random _rng = Random();

  @override
  bool get over => names.isNotEmpty && round >= rounds;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    _rng = rng;
    names = List.of(n);
    scores = List.filled(names.length, 0);
    order = List<int>.generate(prizes.length, (i) => i)..shuffle(rng);
    round = 0;
    _open();
  }

  void _open() {
    phase = 'bid';
    prizeText = order.isEmpty ? '' : prizes[order[round % order.length]];
    value = 1 + _rng.nextInt(10); // 1..10, nobody knows
    bids = List.filled(names.length, -1);
    winner = -2;
    roundPts = List.filled(names.length, 0);
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.isEmpty || over || seat < 0 || seat >= names.length) return false;
    if (a['round'] != round) return false;
    switch (a['a']) {
      case 'bid':
        if (phase != 'bid' || bids[seat] != -1) return false;
        final b = a['bid'];
        if (b is! int || b < 0 || b > maxBid) return false;
        bids[seat] = b;
        if (bids.every((v) => v >= 0)) _decide();
        return true;
      case 'next':
        if (seat != 0 || phase != 'results') return false;
        round++;
        if (!over) _open();
        return true;
    }
    return false;
  }

  void _decide() {
    final top = bids.reduce(max);
    final winners = [
      for (var i = 0; i < bids.length; i++)
        if (bids[i] == top) i,
    ];
    // A tie means the room knocked the prize down to nobody.
    winner = winners.length == 1 ? winners.single : -1;
    if (winner >= 0) {
      roundPts[winner] = value - bids[winner];
      scores[winner] += roundPts[winner];
    }
    phase = 'results';
  }

  List<int> get winnersList {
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
    'prize': prizeText,
    // The worth of the prize and everyone else's bid only appear once the
    // hammer falls.
    'value': phase == 'results' ? value : -1,
    'bids': phase == 'results' ? bids : const <int>[],
    'winner': phase == 'results' ? winner : -2,
    'myBid': seat >= 0 && seat < bids.length ? bids[seat] : -1,
    'done': [for (final b in bids) b >= 0],
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    scores = asInts(v['scores']);
    roundPts = asInts(v['roundPts']);
    round = v['round'] is int ? v['round'] as int : 0;
    phase = v['phase'] is String ? v['phase'] as String : 'bid';
    prizeText = v['prize'] is String ? v['prize'] as String : '';
    final val = v['value'];
    value = val is int ? val : 0;
    bids = asInts(v['bids']);
    if (bids.length != names.length) bids = List.filled(names.length, -1);
    final w = v['winner'];
    winner = w is int ? w : -2;
    final mine = v['myBid'];
    myBid = mine is int ? mine : -1;
    final done = v['done'] is List
        ? (v['done'] as List).map((e) => e == true).toList()
        : <bool>[];
    doneFlags = done;
  }

  int myBid = -1;
  List<bool> doneFlags = const [];
}
