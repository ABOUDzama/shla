import 'dart:math';
import 'link_engine.dart';

/// الجاسوس: a game for phones in the same room. Every seat but one is told the
/// same secret word; the odd one out is the spy and knows only that it does
/// not know. Players take turns giving a one-word clue, then everybody votes
/// for who they think the spy is. Catch the spy and the room scores; miss and
/// the spy takes the points. Two rounds, the highest score wins.
class SpyEngine implements LinkEngine {
  static const int rounds = 2;

  /// Places and things everyone in the room knows.
  static const List<Map<String, String>> bank = [
    {'c': 'مكان', 'w': 'المدرسة'},
    {'c': 'مكان', 'w': 'المستشفى'},
    {'c': 'مكان', 'w': 'المطار'},
    {'c': 'مكان', 'w': 'الملعب'},
    {'c': 'مكان', 'w': 'السينما'},
    {'c': 'مكان', 'w': 'المطبخ'},
    {'c': 'مكان', 'w': 'الحديقة'},
    {'c': 'مكان', 'w': 'الجامع'},
    {'c': 'مكان', 'w': 'السوق'},
    {'c': 'مكان', 'w': 'الشاطئ'},
    {'c': 'مكان', 'w': 'محطة القطر'},
    {'c': 'مكان', 'w': 'المكتبة'},
  ];

  @override
  String get id => 'spy';

  List<String> names = [];
  List<int> scores = [];
  List<int> roundPts = [];
  List<int> order = [];
  int round = 0;

  /// clues -> vote -> results
  String phase = 'clues';
  int spySeat = -1;
  String wordText = '';
  String categoryText = '';
  List<String> clues = [];
  List<int> clueBy = [];
  int turn = 0;
  List<int> votes = [];
  int spyCaught = -1; // -1 not decided, 0 no, 1 yes

  @override
  bool get over => names.isNotEmpty && round >= rounds;

  int get seatOnTurn => names.isEmpty ? 0 : turn % names.length;

  Random _rng = Random();

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    _rng = rng;
    names = List.of(n);
    scores = List.filled(names.length, 0);
    roundPts = List.filled(names.length, 0);
    order = List<int>.generate(bank.length, (i) => i)..shuffle(rng);
    round = 0;
    _open(_rng);
  }

  void _open(Random rng) {
    phase = 'clues';
    final item = bank[order[round % order.length]];
    wordText = item['w']!;
    categoryText = item['c']!;
    spySeat = rng.nextInt(names.length);
    clues = [];
    clueBy = [];
    turn = 0;
    votes = List.filled(names.length, -1);
    spyCaught = -1;
    roundPts = List.filled(names.length, 0);
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.isEmpty || over || seat < 0 || seat >= names.length) return false;
    if (a['round'] != round) return false;
    switch (a['a']) {
      case 'clue':
        if (phase != 'clues' || seat != seatOnTurn) return false;
        final raw = a['text'];
        if (raw is! String) return false;
        final t = raw.trim();
        if (t.isEmpty || t.length > 20 || t.contains(' ')) return false;
        clues.add(t);
        clueBy.add(seat);
        turn = (turn + 1) % names.length;
        if (clues.length >= names.length) phase = 'vote';
        return true;
      case 'vote':
        if (phase != 'vote') return false;
        final pick = a['pick'];
        if (pick is! int || pick < 0 || pick >= names.length) return false;
        if (pick == seat) return false; // no voting for yourself
        if (votes[seat] != -1) return false;
        votes[seat] = pick;
        if (votes.every((v) => v >= 0)) _decide();
        return true;
      case 'next':
        if (seat != 0 || phase != 'results') return false;
        round++;
        if (!over) _open(_rng);
        return true;
    }
    return false;
  }

  void _decide() {
    final counts = List.filled(names.length, 0);
    for (final v in votes) {
      if (v >= 0) counts[v]++;
    }
    final top = counts.reduce(max);
    final topSeats = [
      for (var i = 0; i < counts.length; i++)
        if (counts[i] == top) i,
    ];
    // A tie means the room could not agree: the spy slips away.
    spyCaught = topSeats.length == 1 && topSeats.single == spySeat ? 1 : 0;
    for (var i = 0; i < names.length; i++) {
      if (spyCaught == 1 && i != spySeat) roundPts[i] += 2;
    }
    if (spyCaught == 0) roundPts[spySeat] += 3;
    for (var i = 0; i < names.length; i++) {
      scores[i] += roundPts[i];
    }
    phase = 'results';
  }

  List<int> get voteCounts {
    final c = List.filled(names.length, 0);
    for (final v in votes) {
      if (v >= 0) c[v]++;
    }
    return c;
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
    'category': categoryText,
    // The word only reaches a seat that is not the spy, and the spy's seat
    // never leaves the host until the vote is closed.
    'word': seat == spySeat ? '' : wordText,
    'isSpy': seat == spySeat,
    'clues': clues,
    'clueBy': clueBy,
    'turn': turn,
    'counts': phase == 'results' ? voteCounts : const <int>[],
    'spy': phase == 'results' ? spySeat : -1,
    'caught': phase == 'results' ? spyCaught : -1,
    'myVote': seat >= 0 && seat < votes.length ? votes[seat] : -1,
    'voted': [for (final v in votes) v >= 0],
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    scores = asInts(v['scores']);
    roundPts = asInts(v['roundPts']);
    round = v['round'] is int ? v['round'] as int : 0;
    phase = v['phase'] is String ? v['phase'] as String : 'clues';
    categoryText = v['category'] is String ? v['category'] as String : '';
    wordText = v['word'] is String ? v['word'] as String : '';
    isSpy = v['isSpy'] == true;
    clues = v['clues'] is List
        ? (v['clues'] as List).map((e) => '$e').toList()
        : <String>[];
    clueBy = asInts(v['clueBy']);
    turn = v['turn'] is int ? v['turn'] as int : 0;
    countList = asInts(v['counts']);
    spySeat = v['spy'] is int ? v['spy'] as int : -1;
    spyCaught = v['caught'] is int ? v['caught'] as int : -1;
    final mine = v['myVote'];
    myPick = mine is int ? mine : -1;
    final voted = v['voted'] is List
        ? (v['voted'] as List).map((e) => e == true).toList()
        : <bool>[];
    votes = [
      for (var i = 0; i < names.length; i++)
        i < voted.length && voted[i] ? -2 : -1,
    ];
  }

  bool isSpy = false;
  List<int> countList = const [];
  int myPick = -1;

  /// What this phone knows about the word (a guest only holds its own).
  String get word => wordText;
}
