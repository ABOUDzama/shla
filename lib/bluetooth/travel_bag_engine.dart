import 'dart:math';
import 'link_engine.dart';

/// شنطة السفر over a link, two to four phones. The bag fills up one item at a
/// time, in turn order. On your turn the bag is hidden from your phone: you
/// have to remember every item and type the whole list, then add your own.
/// Get the list wrong and nothing moves until you get it right.
class TravelBagEngine implements LinkEngine {
  static const int turnsEach = 2;
  static const List<String> starters = [
    'فرشاة',
    'شاحن',
    'مفتاح',
    'نظارة',
    'جزمة',
  ];

  @override
  String get id => 'travel_bag';

  List<String> names = [];
  List<String> bag = [];
  List<int> by = [];
  List<int> scores = [];
  int turn = 0;

  @override
  bool get over =>
      names.isNotEmpty && bag.length - 1 >= names.length * turnsEach;

  int get seatOnTurn => names.isEmpty ? 0 : turn % names.length;

  static String norm(String w) => w
      .trim()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('\u0640', '')
      .replaceAll(RegExp(r'\s+'), ' ');

  /// Split a typed list into items.
  static List<String> parse(String raw) => raw
      .split(RegExp(r'[،,\n]'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    bag = [starters[rng.nextInt(starters.length)]];
    by = [-1];
    scores = List.filled(names.length, 0);
    turn = 0;
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.isEmpty || over || seat < 0 || seat >= names.length) return false;
    if (a['a'] != 'recall' || seat != seatOnTurn) return false;
    final raw = a['text'];
    if (raw is! String) return false;
    final said = parse(raw);
    // Every item already in the bag, in order, then exactly one new item.
    if (said.length != bag.length + 1) return false;
    for (var i = 0; i < bag.length; i++) {
      if (norm(said[i]) != norm(bag[i])) return false;
    }
    final fresh = said.last;
    if (fresh.length > 24) return false;
    if (bag.map(norm).contains(norm(fresh))) return false;
    bag.add(fresh);
    by.add(seat);
    scores[seat]++;
    turn = (turn + 1) % names.length;
    return true;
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
    'bag': bag,
    'by': by,
    'scores': scores,
    'turn': turn,
    // The bag is hidden from the phone whose turn it is to remember it.
    'hidden': seat == seatOnTurn && !over,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    bag = v['bag'] is List
        ? (v['bag'] as List).map((e) => '$e').toList()
        : <String>[];
    by = asInts(v['by']);
    scores = asInts(v['scores']);
    turn = v['turn'] is int ? v['turn'] as int : 0;
    hidden = v['hidden'] == true;
  }

  /// Guest side: whether this phone may see the bag right now.
  bool hidden = false;
}
