import 'dart:math';

/// Love Letter (AEG) card types: value, Arabic label, short rule text and how
/// many copies the official 16-card deck holds.
enum LlCard {
  guard(1, 'الحرس', 'خمّن كارت لاعب تاني (مش الحرس). لو صح بيخرج.', 5),
  priest(2, 'الكاهن', 'اتفرج على كارت لاعب تاني في السر.', 2),
  baron(
    3,
    'البارون',
    'قارن كارتك بكارت لاعب تاني، صاحب الكارت الأقل بيخرج.',
    2,
  ),
  handmaid(4, 'الوصيفة', 'انتي في أمان لحد دورك الجاي.', 2),
  prince(5, 'الأمير', 'اختار لاعب (ممكن نفسك) يرمي كارته ويسحب غيرها.', 2),
  king(6, 'الملك', 'بدّل كارته بكارته.', 1),
  countess(7, 'الكونتيسة', 'لو معاك الملك أو الأمير لازم ترمي الكونتيسة.', 1),
  princess(8, 'الأميرة', 'لو رميتيها بأي طريقة انتي خارج الجولة.', 1);

  const LlCard(this.value, this.label, this.rule, this.copies);

  final int value;
  final String label;
  final String rule;
  final int copies;

  static LlCard? byValue(int v) {
    for (final c in LlCard.values) {
      if (c.value == v) return c;
    }
    return null;
  }
}

class LlPlayer {
  LlPlayer(this.name);

  final String name;
  final List<LlCard> hand = [];
  final List<LlCard> discard = [];

  /// Out of the current round.
  bool out = false;

  /// Protected by the Handmaid until their next turn starts.
  bool shielded = false;

  /// Tokens of affection won in previous rounds.
  int tokens = 0;

  LlCard? get card => hand.isEmpty ? null : hand.first;

  int get discardTotal => discard.fold<int>(0, (sum, c) => sum + c.value);
}

/// Pure Love Letter rules engine: dealing, turn order, card effects, round and
/// match scoring. No Flutter imports so it can be unit tested directly.
class LoveLetterEngine {
  LoveLetterEngine({int seed = 11}) : _rng = Random(seed);

  final Random _rng;

  final List<LlPlayer> players = [];
  final List<LlCard> deck = [];

  /// Cards removed face down at the start of a round (2-3 player games).
  final List<LlCard> setAside = [];

  /// Human readable log of what happened this round, newest last.
  final List<String> log = [];

  int roundNumber = 1;
  int _turn = 0;
  int _starter = 0;
  bool roundOver = false;
  bool gameOver = false;
  String? roundWinner;
  String? gameWinner;

  /// Private info from the last Priest play (only for the player who peeked).
  String? peekOwner;
  String? peekPlayer;
  LlCard? peekCard;

  /// Last thing that happened, shown as a banner.
  String? banner;

  LlPlayer? get current =>
      players.isEmpty ? null : players[_turn % players.length];

  List<LlPlayer> get alive => players.where((p) => !p.out).toList();

  /// Tokens needed to win the whole match (official counts).
  int get tokensToWin =>
      players.length <= 2 ? 7 : (players.length == 3 ? 5 : 4);

  bool get needsDraw =>
      !roundOver &&
      !gameOver &&
      current != null &&
      current!.hand.length == 1 &&
      deck.isNotEmpty;

  void startGame(List<String> names) {
    players
      ..clear()
      ..addAll(names.map((n) => LlPlayer(n)));
    roundNumber = 1;
    gameOver = false;
    gameWinner = null;
    roundOver = false;
    roundWinner = null;
    _starter = 0;
    _deal();
  }

  void _deal() {
    deck.clear();
    setAside.clear();
    log.clear();
    peekOwner = null;
    peekPlayer = null;
    peekCard = null;
    banner = null;
    for (final p in players) {
      p.hand.clear();
      p.discard.clear();
      p.out = false;
      p.shielded = false;
    }
    for (final c in LlCard.values) {
      for (var i = 0; i < c.copies; i++) {
        deck.add(c);
      }
    }
    deck.shuffle(_rng);

    // Official setup: 2 players remove 3 cards unseen, 3 players remove 1.
    final remove = players.length == 2 ? 3 : (players.length == 3 ? 1 : 0);
    for (var i = 0; i < remove; i++) {
      setAside.add(deck.removeLast());
    }
    for (final p in players) {
      p.hand.add(deck.removeLast());
    }

    roundOver = false;
    roundWinner = null;
    _turn = _starter % players.length;
    _startTurn();
    log.add('جولة $roundNumber بدأت');
  }

  /// The current player starts their turn: their Handmaid protection ends and
  /// an empty deck ends the round.
  void _startTurn() {
    final p = current;
    if (p == null) return;
    p.shielded = false;
    if (p.hand.isEmpty) {
      // Only possible when the deck ran out mid-Prince: nothing left to play.
      _endRoundByHands();
      return;
    }
    if (p.hand.length == 1 && deck.isEmpty) {
      _endRoundByHands();
    }
  }

  /// Draws one card for the current player. Only valid when [needsDraw].
  LlCard? draw() {
    if (!needsDraw) return null;
    final c = deck.removeLast();
    current!.hand.add(c);
    return c;
  }

  /// The Countess must be discarded whenever it is held with the King or the
  /// Prince.
  bool mustDiscardCountess() {
    final hand = current?.hand ?? const <LlCard>[];
    return hand.contains(LlCard.countess) &&
        (hand.contains(LlCard.king) || hand.contains(LlCard.prince));
  }

  bool canPlay(LlCard c) {
    if (roundOver || gameOver) return false;
    final p = current;
    if (p == null || !p.hand.contains(c)) return false;
    if (mustDiscardCountess() && c != LlCard.countess) return false;
    return true;
  }

  /// Legal targets for [c] for the current player.
  List<LlPlayer> targetsFor(LlCard c) {
    final me = current;
    if (me == null) return const [];
    switch (c) {
      case LlCard.guard:
      case LlCard.priest:
      case LlCard.baron:
      case LlCard.king:
        return alive.where((p) => p != me && !p.shielded).toList();
      case LlCard.prince:
        // The Handmaid also protects from being chosen by the Prince.
        return alive.where((p) => p == me || !p.shielded).toList();
      default:
        return const [];
    }
  }

  /// Plays [c] for the current player. [target] is required for cards that
  /// pick a player, [guess] for the Guard. Returns false when the move is
  /// illegal (nothing changes).
  bool play(LlCard c, {LlPlayer? target, LlCard? guess}) {
    if (!canPlay(c)) return false;
    final me = current!;
    final needsTarget = targetsFor(c).isNotEmpty;
    if (needsTarget && (target == null || !targetsFor(c).contains(target))) {
      return false;
    }
    if (c == LlCard.guard && (guess == null || guess == LlCard.guard)) {
      return false;
    }

    peekOwner = null;
    peekPlayer = null;
    peekCard = null;
    banner = null;

    me.hand.remove(c);
    me.discard.add(c);

    switch (c) {
      case LlCard.guard:
        if (target!.card == guess) {
          _eliminate(
            target,
            '${me.name} خمّن صح: ${target.name} كان معاه ${guess!.label}',
          );
        } else {
          banner = '${me.name} خمّن غلط (${guess!.label})';
          log.add(banner!);
        }
        break;
      case LlCard.priest:
        peekOwner = me.name;
        peekPlayer = target!.name;
        peekCard = target.card;
        banner = '${me.name} بيبص على كارت ${target.name}';
        log.add(banner!);
        break;
      case LlCard.baron:
        final mine = me.card;
        final theirs = target!.card;
        if (mine != null && theirs != null) {
          if (mine.value < theirs.value) {
            _eliminate(
              me,
              '${me.name} (${mine.label}) أقل من ${target.name} (${theirs.label})',
            );
          } else if (theirs.value < mine.value) {
            _eliminate(
              target,
              '${target.name} (${theirs.label}) أقل من ${me.name} (${mine.label})',
            );
          } else {
            banner = 'تعادل في البارون، مفيش حد خرج';
            log.add(banner!);
          }
        }
        break;
      case LlCard.handmaid:
        me.shielded = true;
        banner = '${me.name} في أمان بدور الوصيفة';
        log.add(banner!);
        break;
      case LlCard.prince:
        _forceDiscard(target!);
        break;
      case LlCard.king:
        final mine = me.hand.isEmpty ? null : me.hand.removeLast();
        final theirs = target!.hand.isEmpty ? null : target.hand.removeLast();
        if (mine != null) target.hand.add(mine);
        if (theirs != null) me.hand.add(theirs);
        banner = '${me.name} بدّل كارته مع ${target.name}';
        log.add(banner!);
        break;
      case LlCard.countess:
        banner = '${me.name} رمى الكونتيسة';
        log.add(banner!);
        break;
      case LlCard.princess:
        _eliminate(me, '${me.name} رمى الأميرة وخرج');
        break;
    }

    if (!roundOver && !gameOver) {
      _checkRoundEnd();
    }
    if (!roundOver && !gameOver) {
      _advanceTurn();
    }
    return true;
  }

  void _forceDiscard(LlPlayer p) {
    if (p.hand.isEmpty) return;
    final gone = p.hand.removeLast();
    p.discard.add(gone);
    if (gone == LlCard.princess) {
      _eliminate(p, '${p.name} رمى الأميرة بالأمير وخرج');
      return;
    }
    LlCard? next;
    if (deck.isNotEmpty) {
      next = deck.removeLast();
    } else if (setAside.isNotEmpty) {
      next = setAside.removeLast();
    }
    if (next != null) p.hand.add(next);
    banner = '${p.name} رمى كارته وسحب واحدة جديدة';
    log.add(banner!);
  }

  void _eliminate(LlPlayer p, String why) {
    if (p.out) return;
    p.out = true;
    p.shielded = false;
    final hand = p.hand.isEmpty ? null : p.hand.removeLast();
    if (hand != null) p.discard.add(hand);
    banner = why;
    log.add(why);
    _checkRoundEnd();
  }

  void _checkRoundEnd() {
    if (roundOver || gameOver) return;
    final left = alive;
    if (left.length == 1) {
      _finishRound(left.first.name);
      return;
    }
    if (left.isEmpty) {
      _finishRound(null);
    }
  }

  void _endRoundByHands() {
    if (roundOver || gameOver) return;
    final left = alive;
    if (left.isEmpty) {
      _finishRound(null);
      return;
    }
    left.sort((a, b) {
      final byCard = (b.card?.value ?? 0).compareTo(a.card?.value ?? 0);
      if (byCard != 0) return byCard;
      return b.discardTotal.compareTo(a.discardTotal);
    });
    final best = left.first;
    final tied = left
        .where(
          (p) =>
              (p.card?.value ?? 0) == (best.card?.value ?? 0) &&
              p.discardTotal == best.discardTotal,
        )
        .toList();
    final winner = tied.length > 1 ? _nearestToStarter(tied) : best;
    _finishRound(winner.name, reason: 'الكروت خلصت');
  }

  LlPlayer _nearestToStarter(List<LlPlayer> tied) {
    for (var i = 0; i < players.length; i++) {
      final p = players[(_starter + i) % players.length];
      if (tied.contains(p)) return p;
    }
    return tied.first;
  }

  void _finishRound(String? winner, {String? reason}) {
    roundOver = true;
    roundWinner = winner;
    if (winner == null) {
      banner = 'الجولة خلصت من غير فايز';
      log.add(banner!);
      return;
    }
    final w = players.firstWhere((p) => p.name == winner);
    w.tokens += 1;
    final extra = reason == null ? '' : ' ($reason)';
    banner = '$winner كسب الجولة$extra';
    log.add(banner!);
    if (w.tokens >= tokensToWin) {
      gameOver = true;
      gameWinner = w.name;
      banner = '$winner كسب الماتش كله!';
      log.add(banner!);
    } else {
      _starter = players.indexOf(w);
    }
  }

  /// Deals the next round. The previous round's winner starts.
  void nextRound() {
    if (gameOver) return;
    roundNumber += 1;
    _deal();
  }

  void _advanceTurn() {
    final start = _turn;
    for (var step = 1; step <= players.length; step++) {
      final idx = (start + step) % players.length;
      if (!players[idx].out) {
        _turn = idx;
        _startTurn();
        return;
      }
    }
  }

  /// Test hook: install a fixed deal so rules can be asserted deterministically.
  void debugDeal({
    required List<List<LlCard>> hands,
    List<LlCard> deckCards = const [],
    List<LlCard> setAsideCards = const [],
    int starter = 0,
  }) {
    deck
      ..clear()
      ..addAll(deckCards);
    setAside
      ..clear()
      ..addAll(setAsideCards);
    for (var i = 0; i < players.length; i++) {
      final p = players[i];
      p.hand
        ..clear()
        ..addAll(i < hands.length ? hands[i] : const <LlCard>[]);
      p.discard.clear();
      p.out = false;
      p.shielded = false;
    }
    roundOver = false;
    roundWinner = null;
    banner = null;
    peekOwner = null;
    peekPlayer = null;
    peekCard = null;
    log.clear();
    _starter = starter;
    _turn = starter % players.length;
  }

  /// Discard pile of a player by name (for the scoreboard UI).
  List<LlCard> discardsOf(String name) =>
      players.firstWhere((p) => p.name == name).discard;
}
