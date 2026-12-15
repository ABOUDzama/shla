import 'dart:math';

/// Coup (The Resistance: Coup) roles and their copy counts.
enum CoupRole {
  duke('الدوق', 'خد 3 عملات (ضريبة)، وبتحمي من المعونة الخارجية', 3),
  assassin('القاتل', 'ادفع 3 واقتل تأثير لاعب (يموت لو مغطّاش بالكونتيسة)', 3),
  captain('الكابتن', 'اسرق عملتين من لاعب (بتحمي منه أو من السفير)', 3),
  ambassador('السفير', 'اسحب كارتين وبدّل بيهم (وبتحمي من السرقة)', 3),
  contessa('الكونتيسة', 'بتحميك من القتل', 3);

  const CoupRole(this.label, this.rule, this.copies);
  final String label;
  final String rule;
  final int copies;
}

/// The seven actions of the game.
enum CoupAction {
  income('دخل', 'خد عملة واحدة. مفيش تحدي ولا حجب.', 0),
  foreignAid('معونة خارجية', 'خد عملتين. الدوق بيحجبها.', 0),
  coup('انقلاب', 'ادفع 7 واقتل تأثير لاعب. مفيش تحدي ولا حجب.', 7),
  tax('ضريبة', 'الدوق: خد 3 عملات.', 0),
  assassinate('اغتيال', 'القاتل: ادفع 3 واقتل تأثير لاعب.', 3),
  steal('سرقة', 'الكابتن: اسرق عملتين من لاعب.', 0),
  exchange('تبديل', 'السفير: اسحب كارتين وارجّع كارتين.', 0);

  const CoupAction(this.label, this.rule, this.cost);
  final String label;
  final String rule;
  final int cost;

  CoupRole? get claim {
    switch (this) {
      case CoupAction.tax:
        return CoupRole.duke;
      case CoupAction.assassinate:
        return CoupRole.assassin;
      case CoupAction.steal:
        return CoupRole.captain;
      case CoupAction.exchange:
        return CoupRole.ambassador;
      default:
        return null;
    }
  }

  bool get needsTarget =>
      this == CoupAction.coup ||
      this == CoupAction.assassinate ||
      this == CoupAction.steal;

  bool get blockable =>
      this == CoupAction.foreignAid ||
      this == CoupAction.assassinate ||
      this == CoupAction.steal;
}

enum CoupPhase {
  action,
  challengeAction,
  blockWindow,
  challengeBlock,
  chooseInfluence,
  exchange,
  gameOver,
}

class CoupPlayer {
  CoupPlayer(this.name);

  final String name;
  final List<CoupRole> hand = [];
  final List<CoupRole> revealed = [];
  int coins = 2;

  bool get out => revealed.length >= 2;
  int get influence => 2 - revealed.length;
}

class CoupEngine {
  CoupEngine({int seed = 5}) : _rng = Random(seed);

  final Random _rng;
  final List<CoupPlayer> players = [];
  final List<CoupRole> deck = [];
  final List<String> log = [];

  int _turn = 0;
  CoupPhase phase = CoupPhase.action;

  /// Who is acting this turn.
  String? actorName;
  CoupAction? action;
  String? targetName;
  CoupRole? claimedRole;

  /// Players still to be asked to challenge (in turn order after the actor).
  final List<String> askQueue = [];
  String? beingAsked;

  /// Pending block claim.
  CoupRole? blockRole;
  String? blockerName;

  /// Cards drawn for the Ambassador exchange.
  final List<CoupRole> exchangeDrawn = [];
  String? gameWinner;
  String? banner;

  /// The player who must reveal an influence right now.
  String? influenceOwner;

  /// حالة الماتش كـJSON — للاستكمال. الأسماء بس (مش أرقام) عشان تفضل
  /// مقروءة وتتحمل لو ترتيب الـenum اتغير.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'p': <Map<String, dynamic>>[
      for (final pl in players)
        <String, dynamic>{
          'n': pl.name,
          'c': pl.coins,
          'h': <String>[for (final r in pl.hand) r.name],
          'r': <String>[for (final r in pl.revealed) r.name],
        },
    ],
    'd': <String>[for (final r in deck) r.name],
    't': _turn,
    'ph': phase.name,
    'an': actorName,
    'ac': action?.name,
    'tn': targetName,
    'cr': claimedRole?.name,
    'aq': askQueue,
    'ba': beingAsked,
    'br': blockRole?.name,
    'bn': blockerName,
    'ex': <String>[for (final r in exchangeDrawn) r.name],
    'gw': gameWinner,
    'io': influenceOwner,
  };

  /// بيرجّع null لو الحالة ناقصة أو فيها اسم دور/طور مش معروف.
  static CoupEngine? fromJson(Map<String, dynamic> m) {
    CoupRole? role(dynamic raw) {
      if (raw is! String) return null;
      for (final r in CoupRole.values) {
        if (r.name == raw) return r;
      }
      return null;
    }

    try {
      final rawPlayers = m['p'] as List;
      if (rawPlayers.isEmpty) return null;
      final engine = CoupEngine();
      for (final raw in rawPlayers) {
        final map = raw as Map<String, dynamic>;
        final player = CoupPlayer(map['n'] as String);
        player.coins = (map['c'] as num?)?.toInt() ?? 2;
        for (final h in (map['h'] as List? ?? const <dynamic>[])) {
          final r = role(h);
          if (r == null) return null;
          player.hand.add(r);
        }
        for (final r0 in (map['r'] as List? ?? const <dynamic>[])) {
          final r = role(r0);
          if (r == null) return null;
          player.revealed.add(r);
        }
        engine.players.add(player);
      }
      for (final d in (m['d'] as List? ?? const <dynamic>[])) {
        final r = role(d);
        if (r == null) return null;
        engine.deck.add(r);
      }
      final phaseName = m['ph'] as String?;
      CoupPhase? parsedPhase;
      for (final p in CoupPhase.values) {
        if (p.name == phaseName) parsedPhase = p;
      }
      if (parsedPhase == null) return null;
      engine.phase = parsedPhase;
      final turn = (m['t'] as num?)?.toInt() ?? 0;
      engine._turn = (turn < 0 || turn >= engine.players.length) ? 0 : turn;
      engine.actorName = m['an'] as String?;
      final actionName = m['ac'] as String?;
      if (actionName != null) {
        CoupAction? parsed;
        for (final a in CoupAction.values) {
          if (a.name == actionName) parsed = a;
        }
        if (parsed == null) return null;
        engine.action = parsed;
      }
      engine.targetName = m['tn'] as String?;
      engine.claimedRole = role(m['cr']);
      engine.askQueue.addAll(
        (m['aq'] as List? ?? const <dynamic>[]).map((e) => '$e'),
      );
      engine.beingAsked = m['ba'] as String?;
      engine.blockRole = role(m['br']);
      engine.blockerName = m['bn'] as String?;
      engine.exchangeDrawn.addAll(
        (m['ex'] as List? ?? const <dynamic>[]).map((e) {
          final r = role(e);
          return r;
        }).whereType<CoupRole>(),
      );
      engine.gameWinner = m['gw'] as String?;
      engine.influenceOwner = m['io'] as String?;
      return engine;
    } catch (_) {
      return null;
    }
  }

  List<CoupPlayer> get alive => players.where((p) => !p.out).toList();
  CoupPlayer? byName(String? n) {
    if (n == null) return null;
    for (final p in players) {
      if (p.name == n) return p;
    }
    return null;
  }

  CoupPlayer? get actor => byName(actorName);
  CoupPlayer? get target => byName(targetName);

  void startGame(List<String> names) {
    players
      ..clear()
      ..addAll(names.map((n) => CoupPlayer(n)));
    deck.clear();
    for (final r in CoupRole.values) {
      for (var i = 0; i < r.copies; i++) {
        deck.add(r);
      }
    }
    deck.shuffle(_rng);
    for (final p in players) {
      p.hand
        ..clear()
        ..addAll([deck.removeLast(), deck.removeLast()]);
      p.revealed.clear();
      p.coins = 2;
    }
    log.clear();
    gameWinner = null;
    banner = null;
    _turn = 0;
    _beginTurn();
  }

  /// Test hook: install a fixed setup so the rules can be asserted.
  void debugSetup({
    required List<List<CoupRole>> hands,
    List<CoupRole> deckCards = const [],
    List<int>? coins,
    int starter = 0,
  }) {
    deck
      ..clear()
      ..addAll(deckCards);
    for (var i = 0; i < players.length; i++) {
      final p = players[i];
      p.hand
        ..clear()
        ..addAll(i < hands.length ? hands[i] : const <CoupRole>[]);
      p.revealed.clear();
      p.coins = coins != null && i < coins.length ? coins[i] : 2;
    }
    _turn = starter;
    _afterLoss = _AfterLoss.endTurn;
    action = null;
    targetName = null;
    claimedRole = null;
    blockRole = null;
    blockerName = null;
    askQueue.clear();
    beingAsked = null;
    exchangeDrawn.clear();
    log.clear();
    gameWinner = null;
    _beginTurn();
  }

  void _beginTurn() {
    if (_checkWinner()) return;
    var guard = 0;
    while (players[_turn % players.length].out && guard < players.length) {
      _turn++;
      guard++;
    }
    actorName = players[_turn % players.length].name;
    action = null;
    targetName = null;
    claimedRole = null;
    blockRole = null;
    blockerName = null;
    askQueue.clear();
    beingAsked = null;
    exchangeDrawn.clear();
    phase = CoupPhase.action;
    banner = 'دور ${actorName}';
  }

  bool _checkWinner() {
    final left = alive;
    if (left.length <= 1) {
      phase = CoupPhase.gameOver;
      gameWinner = left.isEmpty ? null : left.first.name;
      banner = gameWinner == null ? 'مفيش فايز' : '$gameWinner كسب!';
      log.add(banner!);
      return true;
    }
    return false;
  }

  bool canAfford(CoupAction a) => (actor?.coins ?? 0) >= a.cost;

  /// Coins >= 10 forces a coup (official rule).
  bool get mustCoup => (actor?.coins ?? 0) >= 10;

  List<CoupPlayer> targetsFor(CoupAction a) =>
      alive.where((p) => p.name != actorName).toList();

  /// Players who may claim a block for the current action, in asking order.
  List<String> get blockCandidates {
    if (action == CoupAction.foreignAid) {
      return _othersInOrder(actorName ?? '');
    }
    return targetName == null ? const [] : [targetName!];
  }

  /// Legal actions for the current actor.
  List<CoupAction> get legalActions {
    if (mustCoup) return [CoupAction.coup];
    return CoupAction.values.where(canAfford).toList();
  }

  /// Plays the chosen action: immediate ones resolve, claims open a challenge
  /// window, blockable ones open a block window first.
  bool chooseAction(CoupAction a, {CoupPlayer? target}) {
    if (phase != CoupPhase.action || actor == null) return false;
    if (!legalActions.contains(a)) return false;
    if (a.needsTarget) {
      if (target == null || !targetsFor(a).contains(target)) return false;
      targetName = target.name;
    }
    action = a;
    claimedRole = a.claim;
    banner = '${actor!.name}: ${a.label}';
    log.add(banner!);

    if (a == CoupAction.income) {
      actor!.coins += 1;
      _endTurn();
      return true;
    }
    if (a == CoupAction.coup) {
      actor!.coins -= 7;
      _startInfluenceLoss(targetName!, _AfterLoss.endTurn);
      return true;
    }
    if (a == CoupAction.foreignAid) {
      _openBlockWindow();
      return true;
    }
    // Claim actions: everyone else may challenge.
    _openChallenge(
      blockFirst: a == CoupAction.assassinate || a == CoupAction.steal,
    );
    return true;
  }

  void _openChallenge({required bool blockFirst}) {
    askQueue
      ..clear()
      ..addAll(_othersInOrder(actorName!));
    if (askQueue.isEmpty) {
      if (blockFirst) {
        _openBlockWindow();
      } else {
        _resolveClaim();
      }
      return;
    }
    beingAsked = askQueue.first;
    phase = CoupPhase.challengeAction;
    banner = '$beingAsked: عندك تحدي على ${claimedRole!.label}؟';
  }

  List<String> _othersInOrder(String of) {
    final start = players.indexWhere((p) => p.name == of);
    final out = <String>[];
    for (var i = 1; i < players.length; i++) {
      final p = players[(start + i) % players.length];
      if (!p.out) out.add(p.name);
    }
    return out;
  }

  /// The player currently being asked passes on challenging.
  void passChallenge() {
    if (phase != CoupPhase.challengeAction) return;
    askQueue.removeAt(0);
    if (askQueue.isEmpty) {
      beingAsked = null;
      if (action!.blockable) {
        _openBlockWindow();
      } else {
        _resolveClaim();
      }
      return;
    }
    beingAsked = askQueue.first;
    banner = '$beingAsked: عندك تحدي على ${claimedRole!.label}؟';
  }

  /// [by] challenges the actor's claim.
  void challenge(String by) {
    if (phase != CoupPhase.challengeAction) return;
    final a = actor!;
    final claim = claimedRole!;
    askQueue.clear();
    beingAsked = null;
    if (a.hand.contains(claim)) {
      // The claim was true: the challenger loses an influence.
      a.hand.remove(claim);
      deck.add(claim);
      deck.shuffle(_rng);
      a.hand.add(deck.removeLast());
      banner = '$by تحدّى غلط! ${a.name} كان معاه ${claim.label} وبدّلها';
      log.add(banner!);
      _startInfluenceLoss(
        by,
        action!.blockable ? _AfterLoss.openBlock : _AfterLoss.resolveClaim,
      );
    } else {
      banner = '$by كشف ${a.name} بيدّعي ${claim.label} وهو مش معاه';
      log.add(banner!);
      action = null;
      claimedRole = null;
      _startInfluenceLoss(a.name, _AfterLoss.endTurn);
    }
  }

  void _openBlockWindow() {
    phase = CoupPhase.blockWindow;
    if (action == CoupAction.foreignAid) {
      banner = 'حد عنده دوق يحجب المعونة؟';
    } else {
      banner =
          '$targetName: عندك ${action == CoupAction.assassinate ? 'كونتيسة' : 'كابتن أو سفير'} تحجب؟';
    }
  }

  /// A player claims a blocking role. Null means nobody blocks.
  bool claimBlock({String? by, CoupRole? role}) {
    if (phase != CoupPhase.blockWindow) return false;
    if (by == null || role == null) {
      _resolveClaim();
      return true;
    }
    // Only the target may block an assassination or a steal.
    if (action != CoupAction.foreignAid && by != targetName) return false;
    blockerName = by;
    blockRole = role;
    banner = '$by بيحجب بـ${role.label}';
    log.add(banner!);
    askQueue
      ..clear()
      ..addAll(_othersInOrder(by));
    if (askQueue.isEmpty) {
      _applyBlock();
      return true;
    }
    beingAsked = askQueue.first;
    phase = CoupPhase.challengeBlock;
    return true;
  }

  void passBlockChallenge() {
    if (phase != CoupPhase.challengeBlock) return;
    askQueue.removeAt(0);
    if (askQueue.isEmpty) {
      beingAsked = null;
      _applyBlock();
      return;
    }
    beingAsked = askQueue.first;
  }

  /// [by] challenges the block.
  void challengeBlock(String by) {
    if (phase != CoupPhase.challengeBlock) return;
    final blocker = byName(blockerName!)!;
    final role = blockRole!;
    askQueue.clear();
    beingAsked = null;
    if (blocker.hand.contains(role)) {
      blocker.hand.remove(role);
      deck.add(role);
      deck.shuffle(_rng);
      blocker.hand.add(deck.removeLast());
      banner = '$by تحدّى الحجب غلط! ${blocker.name} كان معاه ${role.label}';
      log.add(banner!);
      _startInfluenceLoss(by, _AfterLoss.endTurn);
    } else {
      banner = '$by كشف إن ${blocker.name} بيحجب بلا كارت ${role.label}';
      log.add(banner!);
      blockRole = null;
      blockerName = null;
      _startInfluenceLoss(blocker.name, _AfterLoss.resolveClaim);
    }
  }

  /// The block stands: the action fizzles.
  void _applyBlock() {
    banner = 'الحجب نجح، ${action!.label} اتلغت';
    log.add(banner!);
    _endTurn();
  }

  void _resolveClaim() {
    final a = actor!;
    switch (action!) {
      case CoupAction.tax:
        a.coins += 3;
        _endTurn();
        break;
      case CoupAction.assassinate:
        a.coins -= 3;
        _startInfluenceLoss(targetName!, _AfterLoss.endTurn);
        break;
      case CoupAction.steal:
        final t = target!;
        final take = t.coins < 2 ? t.coins : 2;
        t.coins -= take;
        a.coins += take;
        banner = '${a.name} سرق $take من ${t.name}';
        log.add(banner!);
        _endTurn();
        break;
      case CoupAction.exchange:
        exchangeDrawn
          ..clear()
          ..add(deck.removeLast())
          ..add(deck.removeLast());
        phase = CoupPhase.exchange;
        banner = '${a.name}: اختار كارتين تفضل معاك';
        break;
      case CoupAction.foreignAid:
        a.coins += 2;
        _endTurn();
        break;
      default:
        _endTurn();
    }
  }

  /// Ambassador exchange: keep two of (hand + drawn).
  bool keepExchange(List<CoupRole> keep) {
    if (phase != CoupPhase.exchange) return false;
    final a = actor!;
    final pool = [...a.hand, ...exchangeDrawn];
    if (keep.length != a.hand.length) return false;
    for (final k in keep) {
      if (!pool.contains(k)) return false;
    }
    final rest = [...pool];
    for (final k in keep) {
      rest.remove(k);
    }
    a.hand
      ..clear()
      ..addAll(keep);
    deck.addAll(rest);
    deck.shuffle(_rng);
    exchangeDrawn.clear();
    _endTurn();
    return true;
  }

  /// What happens once the influence loss is revealed.
  _AfterLoss _afterLoss = _AfterLoss.endTurn;

  /// A player picks which influence card to reveal after losing one.
  bool reveal(String playerName, int index) {
    if (phase != CoupPhase.chooseInfluence) return false;
    final p = byName(playerName);
    if (p == null || p.out) return false;
    if (index < 0 || index >= p.hand.length) return false;
    p.revealed.add(p.hand.removeAt(index));
    influenceOwner = null;
    banner = '${p.name} خسر تأثير (${p.revealed.last.label})';
    log.add(banner!);
    if (_checkWinner()) return true;

    final planned = _afterLoss;
    _afterLoss = _AfterLoss.endTurn;
    if (planned == _AfterLoss.endTurn || actor == null || actor!.out) {
      _endTurn();
      return true;
    }
    switch (planned) {
      case _AfterLoss.openBlock:
        _openBlockWindow();
        break;
      case _AfterLoss.resolveClaim:
        _resolveClaim();
        break;
      case _AfterLoss.endTurn:
        _endTurn();
        break;
    }
    return true;
  }

  void _startInfluenceLoss(String name, _AfterLoss after) {
    _afterLoss = after;
    influenceOwner = name;
    phase = CoupPhase.chooseInfluence;
    banner = '$name لازم يقلب كارته';
  }

  void _endTurn() {
    if (_checkWinner()) return;
    _turn++;
    _beginTurn();
  }
}

enum _AfterLoss { endTurn, resolveClaim, openBlock }
