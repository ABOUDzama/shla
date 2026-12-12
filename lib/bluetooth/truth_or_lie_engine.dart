import 'dart:math';
import '../data/truth_or_lie_data.dart';
import 'link_engine.dart';

/// حقيقة أو هبد over a link, two to four phones. A statement comes up and
/// everybody decides on their own phone whether it is true or made up. The
/// votes stay hidden until every seat has voted, then the answer and the
/// explanation are read out. One point per right answer, five statements.
class TruthOrLieEngine implements LinkEngine {
  static const int rounds = 5;

  @override
  String get id => 'truth_or_lie';

  List<String> names = [];
  List<int> order = [];
  List<int> scores = [];
  List<int> roundPts = [];
  int round = 0;
  bool revealed = false;

  /// 0 = hبd (made up), 1 = حقيقة, -1 = not voted yet, -3 = voted, hidden.
  List<int> votes = [];

  Map<String, dynamic> get item => truthOrLieData[order[round % order.length]];

  /// The statement, its answer and the explanation, on both sides of the
  /// link: the host fills them when a statement opens, a guest from the view.
  String statementText = '';
  String explainText = '';
  bool answerTrue = false;

  @override
  bool get over => names.isNotEmpty && round >= rounds;

  List<bool> get voted => [for (final v in votes) v >= 0 || v == -3];

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    order = List<int>.generate(truthOrLieData.length, (i) => i)..shuffle(rng);
    scores = List.filled(names.length, 0);
    round = 0;
    _open();
  }

  void _open() {
    revealed = false;
    votes = List.filled(names.length, -1);
    roundPts = List.filled(names.length, 0);
    final it = item;
    statementText = it['statement'] as String;
    explainText = it['explanation'] as String;
    answerTrue = it['isTrue'] == true;
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (names.isEmpty || over || seat < 0 || seat >= names.length) return false;
    if (a['round'] != round) return false;
    switch (a['a']) {
      case 'vote':
        if (revealed || votes[seat] != -1) return false;
        final pick = a['pick'];
        if (pick != 0 && pick != 1) return false;
        votes[seat] = pick as int;
        if (votes.every((v) => v >= 0)) _close();
        return true;
      case 'close':
        if (seat != 0 || revealed) return false;
        _close();
        return true;
      case 'next':
        if (seat != 0 || !revealed) return false;
        round++;
        if (!over) _open();
        return true;
    }
    return false;
  }

  void _close() {
    revealed = true;
    final right = answerTrue ? 1 : 0;
    for (var i = 0; i < names.length; i++) {
      if (votes[i] == right) roundPts[i] = 1;
    }
    for (var i = 0; i < names.length; i++) {
      scores[i] += roundPts[i];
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
    'revealed': revealed,
    'statement': statementText,
    // The answer and the explanation only travel once the vote is closed.
    'answer': revealed ? answerTrue : null,
    'explain': revealed ? explainText : '',
    'voted': voted,
    'myVote': seat >= 0 && seat < votes.length ? votes[seat] : -1,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    scores = asInts(v['scores']);
    roundPts = asInts(v['roundPts']);
    round = v['round'] is int ? v['round'] as int : 0;
    revealed = v['revealed'] == true;
    statementText = v['statement'] is String ? v['statement'] as String : '';
    explainText = v['explain'] is String ? v['explain'] as String : '';
    answerTrue = v['answer'] == true;
    final mine = v['myVote'];
    myPick = mine is int ? mine : -1;
    final votedFlags = v['voted'] is List
        ? (v['voted'] as List).map((e) => e == true).toList()
        : <bool>[];
    votes = [
      for (var i = 0; i < names.length; i++)
        i < votedFlags.length && votedFlags[i] ? -3 : -1,
    ];
    if (myPick >= 0) votes[0] = myPick;
  }

  int myPick = -1;
}
