import 'dart:math';
import 'link_engine.dart';

/// الخدعة: a game built for phones in the same room. A question with one real
/// answer comes up; everybody types a convincing lie on their own phone, then
/// the lies and the truth are mixed together and everybody votes for the one
/// they think is real. You score for finding the truth and for every player
/// your lie fooled. Four questions, then the highest score wins.
class BluffEngine implements LinkEngine {
  static const int rounds = 4;

  /// Written for this game: family-friendly, one short answer each.
  static const List<Map<String, String>> bank = [
    {'q': 'إيه أطول نهر في العالم؟', 'a': 'النيل'},
    {'q': 'كم عدد عظام جسم الإنسان البالغ؟', 'a': '٢٠٦'},
    {'q': 'إيه أكبر حيوان عايش على الأرض؟', 'a': 'الحوت الأزرق'},
    {'q': 'في أي سنة مشي أول إنسان على القمر؟', 'a': '١٩٦٩'},
    {'q': 'إيه عاصمة أستراليا؟', 'a': 'كانبرا'},
    {'q': 'إيه أسرع حيوان بري؟', 'a': 'الفهد'},
    {'q': 'كم لون في قوس قزح؟', 'a': '٧'},
    {'q': 'مين رسم لوحة الموناليزا؟', 'a': 'دافنشي'},
    {'q': 'إيه أكبر صحراء رملية في العالم؟', 'a': 'الصحراء الكبرى'},
    {'q': 'كم ضلع في جسم الإنسان؟', 'a': '٢٤'},
    {'q': 'إيه أطول سورة في القرآن؟', 'a': 'البقرة'},
    {'q': 'إيه أكبر محيط في العالم؟', 'a': 'المحيط الهادي'},
  ];

  @override
  String get id => 'bluff';

  List<String> names = [];
  List<int> order = [];
  List<int> scores = [];
  List<int> roundPts = [];
  int round = 0;

  /// write -> vote -> results
  String phase = 'write';

  /// The host holds every lie. A guest only ever gets its own back.
  List<String> fakes = [];
  String myFake = '';
  List<bool> sent = [];
  List<String> options = [];
  int truthIndex = -1;
  List<int> votes = [];
  List<int> countList = const [];
  String promptText = '';
  String truthText = '';
  int myPick = -1;
  Random _rng = Random();

  @override
  bool get over => names.isNotEmpty && round >= rounds;

  /// The lie [seat] wrote. The host holds the list; a guest only has its own.
  String fakeOf(int seat) =>
      seat >= 0 && seat < fakes.length && fakes[seat].isNotEmpty
      ? fakes[seat]
      : myFake;

  static String norm(String w) => w
      .trim()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('\u0640', '')
      .replaceAll(' ', '');

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    _rng = rng;
    names = List.of(n);
    order = List<int>.generate(bank.length, (i) => i)..shuffle(rng);
    scores = List.filled(names.length, 0);
    roundPts = List.filled(names.length, 0);
    round = 0;
    _open();
  }

  void _open() {
    phase = 'write';
    fakes = List.filled(names.length, '');
    myFake = '';
    sent = List.filled(names.length, false);
    options = [];
    truthIndex = -1;
    votes = List.filled(names.length, -1);
    roundPts = List.filled(names.length, 0);
    countList = const [];
    promptText = order.isEmpty ? '' : bank[order[round % order.length]]['q']!;
    truthText = order.isEmpty ? '' : bank[order[round % order.length]]['a']!;
    myPick = -1;
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.isEmpty || over || seat < 0 || seat >= names.length) return false;
    if (a['round'] != round) return false;
    switch (a['a']) {
      case 'fake':
        if (phase != 'write' || sent[seat]) return false;
        final raw = a['text'];
        if (raw is! String) return false;
        final t = raw.trim();
        if (t.length < 2 || t.length > 40) return false;
        if (norm(t) == norm(truthText)) return false; // that is the answer
        fakes[seat] = t;
        sent[seat] = true;
        if (sent.every((s) => s)) _buildOptions();
        return true;
      case 'vote':
        if (phase != 'vote') return false;
        final pick = a['pick'];
        if (pick is! int || pick < 0 || pick >= options.length) return false;
        if (votes[seat] != -1) return false;
        if (norm(options[pick]) == norm(fakes[seat])) return false; // own lie
        votes[seat] = pick;
        if (votes.every((v) => v >= 0)) _score();
        return true;
      case 'next':
        if (seat != 0 || phase != 'results') return false;
        round++;
        if (!over) _open();
        return true;
    }
    return false;
  }

  void _buildOptions() {
    final seen = <String>{norm(truthText)};
    final out = <String>[truthText];
    for (final f in fakes) {
      if (f.isEmpty) continue;
      if (!seen.add(norm(f))) continue; // two players wrote the same lie
      out.add(f);
    }
    final idx = List<int>.generate(out.length, (i) => i)..shuffle(_rng);
    options = [for (final i in idx) out[i]];
    truthIndex = options.indexWhere((o) => norm(o) == norm(truthText));
    phase = 'vote';
  }

  void _score() {
    final c = List.filled(options.length, 0);
    for (final v in votes) {
      if (v >= 0 && v < c.length) c[v]++;
    }
    countList = c;
    for (var i = 0; i < names.length; i++) {
      if (votes[i] == truthIndex) roundPts[i] += 2; // found the truth
    }
    for (var s = 0; s < names.length; s++) {
      if (fakes[s].isEmpty) continue;
      final mine = options.indexWhere((o) => norm(o) == norm(fakes[s]));
      if (mine >= 0 && mine != truthIndex) roundPts[s] += c[mine];
    }
    for (var i = 0; i < names.length; i++) {
      scores[i] += roundPts[i];
    }
    phase = 'results';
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
    'prompt': promptText,
    'sent': sent,
    'myFake': fakeOf(seat),
    // The other players' lies never leave the host. The mixed options are the
    // only way anyone sees a lie, and only after everybody has written one.
    'options': phase == 'write' ? const <String>[] : options,
    'counts': phase == 'results' ? countList : const <int>[],
    'truth': phase == 'results' ? truthText : '',
    'myVote': seat >= 0 && seat < votes.length ? votes[seat] : -1,
    'voted': [for (final v in votes) v >= 0],
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    scores = asInts(v['scores']);
    roundPts = asInts(v['roundPts']);
    round = v['round'] is int ? v['round'] as int : 0;
    phase = v['phase'] is String ? v['phase'] as String : 'write';
    sent = v['sent'] is List
        ? (v['sent'] as List).map((e) => e == true).toList()
        : <bool>[];
    fakes = List.filled(names.length, '');
    myFake = v['myFake'] is String ? v['myFake'] as String : '';
    promptText = v['prompt'] is String ? v['prompt'] as String : '';
    options = v['options'] is List
        ? (v['options'] as List).map((e) => '$e').toList()
        : <String>[];
    truthText = v['truth'] is String ? v['truth'] as String : '';
    truthIndex = options.indexWhere((o) => norm(o) == norm(truthText));
    countList = asInts(v['counts']);
    final mine = v['myVote'];
    myPick = mine is int ? mine : -1;
    // A guest knows only that a seat has voted, never what it picked.
    final voted = v['voted'] is List
        ? (v['voted'] as List).map((e) => e == true).toList()
        : <bool>[];
    // A guest learns that seats voted, never what they picked. Its own pick
    // rides separately in [myPick].
    votes = [
      for (var i = 0; i < names.length; i++)
        i < voted.length && voted[i] ? -2 : -1,
    ];
  }
}
