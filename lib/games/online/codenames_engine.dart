import 'dart:math';

/// Pure rules for online Codenames (CGE): no Flutter, no sockets.
///
/// The host owns one [CodenamesEngine]. Guests never run these rules: they
/// send intents (clue / guess / end turn) and apply the public snapshots the
/// host broadcasts. The secret key ([kinds]) lives only here; the public
/// snapshot carries the kind of a card only once it is revealed, and the
/// whole key only after the game is over.
enum CnKind { red, blue, neutral, assassin }

/// A rejected intent: wrong phase, wrong seat, or an illegal value.
class CnReject {
  final String reason;
  const CnReject(this.reason);
  @override
  String toString() => 'CnReject($reason)';
}

class CodenamesEngine {
  /// Seat indexes (positions in the server-ordered room list).
  final List<List<int>> teams; // regular guessers per team
  final List<int> spies; // spymaster seat per team

  /// 25 words, the secret key and which cards are revealed.
  final List<String> words;
  final List<CnKind> kinds;
  final List<bool> revealed = List.filled(25, false);

  /// 'clue' | 'guessing' | 'over'.
  String phase = 'clue';
  int team = 0; // red starts (it has 9 agents)
  int guessesLeft = 0;
  int? clueNumber; // -1 = unlimited
  String? clueWord;
  int? winner;
  bool assassinEnd = false;

  /// Monotonic counter so clients can drop stale/duplicate snapshots.
  int rev = 0;

  CodenamesEngine({
    required this.teams,
    required this.spies,
    required this.words,
    required this.kinds,
  });

  /// Fresh board: 9 red, 8 blue, 7 bystanders and 1 assassin.
  factory CodenamesEngine.fresh({
    required List<List<int>> teams,
    required List<int> spies,
    required List<String> wordPool,
    Random? rng,
  }) {
    final r = rng ?? Random();
    final pool = wordPool.toSet().toList()..shuffle(r);
    final kinds = <CnKind>[
      ...List.filled(9, CnKind.red),
      ...List.filled(8, CnKind.blue),
      ...List.filled(7, CnKind.neutral),
      CnKind.assassin,
    ]..shuffle(r);
    return CodenamesEngine(
      teams: [for (final t in teams) List<int>.from(t)],
      spies: List<int>.from(spies),
      words: pool.take(25).toList(),
      kinds: kinds,
    );
  }

  CnKind _own(int t) => t == 0 ? CnKind.red : CnKind.blue;

  int remaining(int t) {
    var n = 0;
    for (var i = 0; i < 25; i++) {
      if (!revealed[i] && kinds[i] == _own(t)) n++;
    }
    return n;
  }

  bool isSpy(int seat) => spies.contains(seat);

  /// Which team (0/1) a seat belongs to, or -1 for a spectator.
  int teamOf(int seat) {
    for (var t = 0; t < 2; t++) {
      if (spies[t] == seat || teams[t].contains(seat)) return t;
    }
    return -1;
  }

  /// The spymaster of the team on turn gives one clue word and a number
  /// (0..9, or -1 for unlimited). Guessers may then try number + 1 cards.
  CnReject? giveClue(int seat, String word, int number) {
    if (phase != 'clue') return const CnReject('not clue phase');
    if (seat != spies[team]) return const CnReject('not the spymaster on turn');
    final w = word.trim();
    if (w.isEmpty || w.contains(RegExp(r'\s'))) {
      return const CnReject('clue must be one word');
    }
    if (number < -1 || number > 9) return const CnReject('bad number');
    // Official rule: a clue may not be a word on the board.
    if (words.any((b) => b == w)) return const CnReject('clue is on the board');
    clueWord = w;
    clueNumber = number;
    guessesLeft = number < 0 ? 25 : number + 1;
    phase = 'guessing';
    rev++;
    return null;
  }

  /// A guesser on the team on turn touches a card.
  CnReject? guess(int seat, int index) {
    if (phase != 'guessing') return const CnReject('not guessing phase');
    if (!teams[team].contains(seat)) {
      return const CnReject('not a guesser on turn');
    }
    if (index < 0 || index > 24 || revealed[index]) {
      return const CnReject('bad card');
    }
    revealed[index] = true;
    final kind = kinds[index];
    if (kind == CnKind.assassin) {
      winner = 1 - team;
      assassinEnd = true;
      phase = 'over';
    } else if (kind == _own(team)) {
      guessesLeft--;
      if (remaining(team) == 0) {
        winner = team;
        phase = 'over';
      } else if (guessesLeft <= 0) {
        _passTurn();
      }
    } else {
      // Bystander or an opponent agent: the turn ends. Opponent agents stay
      // revealed and score for the opponent, maybe completing their board.
      if (kind == _own(1 - team) && remaining(1 - team) == 0) {
        winner = 1 - team;
        phase = 'over';
      } else {
        _passTurn();
      }
    }
    rev++;
    return null;
  }

  /// Guessers may stop early (at least one guess is not forced by the rules).
  CnReject? endTurn(int seat) {
    if (phase != 'guessing') return const CnReject('not guessing phase');
    if (!teams[team].contains(seat)) {
      return const CnReject('not a guesser on turn');
    }
    _passTurn();
    rev++;
    return null;
  }

  void _passTurn() {
    team = 1 - team;
    clueNumber = null;
    clueWord = null;
    guessesLeft = 0;
    phase = 'clue';
  }

  /// Everyone may see this. Card kinds appear only for revealed cards, and
  /// the entire key only once the game is over.
  Map<String, dynamic> publicState() => {
    'type': 'state',
    'rev': rev,
    'phase': phase,
    'team': team,
    'words': words,
    'teams': teams,
    'spies': spies,
    'revealed': {
      for (var i = 0; i < 25; i++)
        if (revealed[i]) '$i': kinds[i].index,
    },
    'guessesLeft': guessesLeft,
    'clueNumber': clueNumber,
    'clueWord': clueWord,
    'winner': winner,
    'assassinEnd': assassinEnd,
    if (phase == 'over') 'key': kinds.map((k) => k.index).toList(),
  };

  /// The secret key: sent only to a spymaster, never broadcast.
  List<int> keyIndexes() => kinds.map((k) => k.index).toList();
}
