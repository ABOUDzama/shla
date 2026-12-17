import 'package:flutter/material.dart';

import '../../screens/global_player_selection_screen.dart';
import '../../services/audio_service.dart';
import '../../services/results_service.dart';
import '../../services/resume_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import 'coup_logic.dart';

/// كوب — pass-and-play clone of The Resistance: Coup (official rules).
class CoupGame extends StatefulWidget {
  const CoupGame({super.key, this.seed = 7, this.debugPlayers});

  final int seed;

  /// Test hook: start straight into a game with these players.
  final List<String>? debugPlayers;

  static const String gameTitle = 'كوب';

  @override
  State<CoupGame> createState() => _CoupGameState();
}

class _CoupGameState extends State<CoupGame> {
  late CoupEngine _engine;
  bool _showIntro = true;
  bool _started = false;

  /// The stage key the current player has already confirmed by tapping
  /// "أنا فلان"; every new stage asks for the phone to be passed again.
  String? _confirmedKey;
  CoupAction? _picked;
  int _blockAsk = 0;
  final List<CoupRole> _keep = [];

  /// مفتاح الاستكمال — لازم يطابق اسم اللعبة في الريجستري.
  static const String _resumeKey = 'كوب';

  @override
  void initState() {
    super.initState();
    _engine = CoupEngine(seed: widget.seed);
    final names = widget.debugPlayers;
    if (names != null) {
      _engine.startGame(names);
      _showIntro = false;
      _started = true;
    } else {
      _restoreResume();
    }
  }

  /// ماتش متوقف بيرجع زي ما كان — التمريرة بتتطلب تاني عشان محدش يشوف
  /// كارته بالغلط.
  Future<void> _restoreResume() async {
    final saved = await ResumeService.instance.loadGame(_resumeKey);
    if (!mounted || saved == null) return;
    final engine = CoupEngine.fromJson(saved);
    if (engine == null || engine.phase == CoupPhase.gameOver) {
      await ResumeService.instance.clear(_resumeKey);
      return;
    }
    setState(() {
      _engine = engine;
      _started = true;
      _showIntro = false;
      _confirmedKey = null;
      _picked = null;
      _keep.clear();
      _blockAsk = 0;
    });
  }

  void _saveResume() {
    if (!_started) return;
    if (_engine.phase == CoupPhase.gameOver) {
      ResumeService.instance.clear(_resumeKey);
      return;
    }
    ResumeService.instance.save(_resumeKey, _engine.toJson());
  }

  void _start(List<String> names) {
    AudioService.playClick();
    ResumeService.instance.clear(_resumeKey);
    setState(() {
      _engine = CoupEngine(seed: widget.seed + names.length)..startGame(names);
      _started = true;
      _confirmedKey = null;
      _picked = null;
      _blockAsk = 0;
      _keep.clear();
    });
  }

  String get _stageKey {
    final e = _engine;
    return '${e.phase}|${e.actorName}|${e.beingAsked}|${e.influenceOwner}'
        '|$_blockAsk|${e.log.length}';
  }

  String _whoToPass() {
    final e = _engine;
    switch (e.phase) {
      case CoupPhase.action:
      case CoupPhase.exchange:
        return e.actorName ?? '';
      case CoupPhase.challengeAction:
      case CoupPhase.challengeBlock:
        return e.beingAsked ?? '';
      case CoupPhase.blockWindow:
        final c = e.blockCandidates;
        return c.isEmpty ? '' : c[_blockAsk.clamp(0, c.length - 1)];
      case CoupPhase.chooseInfluence:
        return e.influenceOwner ?? '';
      case CoupPhase.gameOver:
        return '';
    }
  }

  Color _roleColor(CoupRole r) {
    switch (r) {
      case CoupRole.duke:
        return FunkyColors.violet;
      case CoupRole.assassin:
        return FunkyColors.coral;
      case CoupRole.captain:
        return FunkyColors.sky;
      case CoupRole.ambassador:
        return FunkyColors.mint;
      case CoupRole.contessa:
        return FunkyColors.pink;
    }
  }

  void _afterEngineMove() {
    AudioService.playClick();
    setState(() {
      _picked = null;
      _keep.clear();
      _blockAsk = 0;
    });
    _saveResume();
    if (_engine.phase == CoupPhase.gameOver) {
      ResultsService.instance.recordWin(
        game: CoupGame.gameTitle,
        winner: _engine.gameWinner ?? '',
        players: _engine.players.map((p) => p.name).toList(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'كوب',
        backgroundColor: FunkyColors.violet,
        showAi: false,
        body: GameIntroWidget(
          title: 'كوب',
          icon: '🃏',
          playersLabel: '٢-٦ لاعبين',
          description:
              'كارتين مخفيين و٢ عملة لكل لاعب، وحركة واحدة في دورك. '
              'اللي يتكشف كدبه بيقلب كارت، وآخر واحد فاضل ياخد الكوب. '
              'القوانين كاملة جوه اللعب من زرار 📖.',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (!_started) {
      return GlobalPlayerSelectionScreen(
        gameTitle: CoupGame.gameTitle,
        minPlayers: 2,
        maxPlayers: 6,
        onStartGame: (ctx, selected) => _start(selected),
      );
    }

    if (_engine.phase == CoupPhase.gameOver) return _buildGameOver();

    final key = _stageKey;
    if (_confirmedKey != key) return _buildPass(key);

    switch (_engine.phase) {
      case CoupPhase.action:
        return _buildAction();
      case CoupPhase.challengeAction:
        return _buildChallengeAction();
      case CoupPhase.blockWindow:
        return _buildBlock();
      case CoupPhase.challengeBlock:
        return _buildChallengeBlock();
      case CoupPhase.chooseInfluence:
        return _buildChooseInfluence();
      case CoupPhase.exchange:
        return _buildExchange();
      case CoupPhase.gameOver:
        return _buildGameOver();
    }
  }

  Widget _coinsStrip() {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final p in _engine.players)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: FlatColors.tileWhite,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: FlatColors.border),
            ),
            child: Text(
              '${p.out ? '✖️' : '👤'} ${p.name} · 🪙${p.coins} · ❤️${p.influence}',
              style: flatCairo(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: FlatColors.ink,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPass(String key) {
    final who = _whoToPass();
    return OfflineGameScaffold(
      title: 'كوب',
      backgroundColor: FunkyColors.violet,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _coinsStrip(),
            const SizedBox(height: 20),
            const Text('📱', style: TextStyle(fontSize: 56)),
            const SizedBox(height: 10),
            Text(
              who.isEmpty ? 'كمّل' : 'مرر الموبايل لـ $who',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'محدش غيرك يشوف الشاشة',
              style: flatCairo(
                fontSize: 13,
                color: FlatColors.ink.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 22),
            FunkyButton(
              label: who.isEmpty ? 'كمّل' : 'أنا $who',
              accent: FlatColors.tilePastels[2],
              icon: Icons.visibility_rounded,
              onPressed: () => setState(() => _confirmedKey = key),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roleChip(CoupRole r) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _roleColor(r), width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            r.label,
            style: flatCairo(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: _roleColor(r),
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            width: 150,
            child: Text(
              r.rule,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 10,
                color: FlatColors.ink.withValues(alpha: 0.7),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAction() {
    final me = _engine.actor!;
    return OfflineGameScaffold(
      title: 'كوب',
      backgroundColor: FunkyColors.violet,
      showAi: false,
      actions: [
        OfflineGameScaffold.chromeButton(
          icon: Icons.menu_book_rounded,
          onTap: _showRules,
        ),
      ],
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _coinsStrip(),
            const SizedBox(height: 12),
            Text(
              'دور ${me.name} · 🪙${me.coins}',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [for (final r in me.hand) _roleChip(r)],
            ),
            const SizedBox(height: 16),
            if (_engine.mustCoup)
              Text(
                'معاك 10 عملات أو أكتر: لازم انقلاب.',
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: FunkyColors.coral,
                ),
              ),
            const SizedBox(height: 8),
            for (final a in CoupAction.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _actionTile(a, me),
              ),
            if (_picked != null && _picked!.needsTarget) ...[
              const SizedBox(height: 6),
              Text(
                'اختار لاعب',
                textAlign: TextAlign.center,
                style: flatCairo(fontSize: 15, color: FlatColors.ink),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final t in _engine.targetsFor(_picked!))
                    GestureDetector(
                      onTap: () {
                        _engine.chooseAction(_picked!, target: t);
                        _afterEngineMove();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: FlatColors.tileWhite,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: FlatColors.border),
                        ),
                        child: Text(
                          t.name,
                          style: flatCairo(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: FlatColors.ink,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// شرح اللعبة بالتفصيل — بيتفتح من زرار الكتاب في شريط اللعب، لأن
  /// «كوب» أول مرة بتبان ملخبطة وحد شافها قال إنها مش مفهومة خالص.
  void _showRules() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: FlatColors.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => const CoupRulesSheet(),
    );
  }

  Widget _actionTile(CoupAction a, CoupPlayer me) {
    final legal = _engine.legalActions.contains(a);
    final selected = _picked == a;
    return Opacity(
      opacity: legal ? 1 : 0.4,
      child: GestureDetector(
        onTap: legal
            ? () {
                AudioService.playClick();
                if (a.needsTarget) {
                  setState(() => _picked = a);
                } else {
                  _engine.chooseAction(a);
                  _afterEngineMove();
                }
              }
            : null,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? FlatColors.tilePastels[2] : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: FlatColors.border),
          ),
          child: Row(
            children: [
              Text(
                a.label,
                style: flatCairo(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink,
                ),
              ),
              const SizedBox(width: 8),
              if (a.cost > 0)
                Text(
                  '🪙${a.cost}',
                  style: flatCairo(fontSize: 12, color: FlatColors.ink),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  a.rule,
                  style: flatCairo(
                    fontSize: 11,
                    color: FlatColors.ink.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChallengeAction() {
    final who = _engine.beingAsked ?? '';
    return OfflineGameScaffold(
      title: 'كوب',
      backgroundColor: FunkyColors.amber,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _coinsStrip(),
            const SizedBox(height: 18),
            Text(
              '${_engine.actorName} بيقول إنه ${_engine.claimedRole?.label} '
              'وعمل ${_engine.action?.label}',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '$who: بتتحداه؟',
              textAlign: TextAlign.center,
              style: flatCairo(fontSize: 16, color: FlatColors.ink),
            ),
            const SizedBox(height: 18),
            FunkyButton(
              label: 'تحدي! 🔍',
              accent: FunkyColors.coral,
              icon: Icons.gavel_rounded,
              onPressed: () {
                _engine.challenge(who);
                _afterEngineMove();
              },
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () {
                _engine.passChallenge();
                _afterEngineMove();
              },
              child: Text(
                'مصدّقه، كمّل',
                style: flatCairo(fontSize: 15, color: FlatColors.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBlock() {
    final e = _engine;
    final candidates = e.blockCandidates;
    final who = candidates.isEmpty
        ? ''
        : candidates[_blockAsk.clamp(0, candidates.length - 1)];
    final roles = e.action == CoupAction.foreignAid
        ? [CoupRole.duke]
        : e.action == CoupAction.assassinate
        ? [CoupRole.contessa]
        : [CoupRole.captain, CoupRole.ambassador];
    return OfflineGameScaffold(
      title: 'كوب',
      backgroundColor: FunkyColors.amber,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _coinsStrip(),
            const SizedBox(height: 18),
            Text(
              '${e.actorName} عمل ${e.action?.label}'
              '${e.targetName == null ? '' : ' على ${e.targetName}'}',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '$who: بتحجب؟',
              textAlign: TextAlign.center,
              style: flatCairo(fontSize: 16, color: FlatColors.ink),
            ),
            const SizedBox(height: 14),
            for (final r in roles)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FunkyButton(
                  label: 'أحجب بـ${r.label}',
                  accent: _roleColor(r),
                  icon: Icons.shield_rounded,
                  onPressed: () {
                    e.claimBlock(by: who, role: r);
                    _afterEngineMove();
                  },
                ),
              ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () {
                // Ask the next candidate, or close the window.
                if (_blockAsk + 1 < candidates.length) {
                  setState(() => _blockAsk += 1);
                  return;
                }
                e.claimBlock();
                _afterEngineMove();
              },
              child: Text(
                candidates.length > 1 && _blockAsk + 1 < candidates.length
                    ? 'مش بحجب، اسأل اللي بعده'
                    : 'مش بحجب، كمّل',
                style: flatCairo(fontSize: 15, color: FlatColors.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChallengeBlock() {
    final who = _engine.beingAsked ?? '';
    return OfflineGameScaffold(
      title: 'كوب',
      backgroundColor: FunkyColors.amber,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _coinsStrip(),
            const SizedBox(height: 18),
            Text(
              '${_engine.blockerName} بيحجب بـ${_engine.blockRole?.label}',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '$who: بتتحدى الحجب؟',
              textAlign: TextAlign.center,
              style: flatCairo(fontSize: 16, color: FlatColors.ink),
            ),
            const SizedBox(height: 18),
            FunkyButton(
              label: 'تحدي الحجب 🔍',
              accent: FunkyColors.coral,
              icon: Icons.gavel_rounded,
              onPressed: () {
                _engine.challengeBlock(who);
                _afterEngineMove();
              },
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () {
                _engine.passBlockChallenge();
                _afterEngineMove();
              },
              child: Text(
                'الحجب مقبول',
                style: flatCairo(fontSize: 15, color: FlatColors.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChooseInfluence() {
    final owner = _engine.byName(_engine.influenceOwner);
    if (owner == null) return const SizedBox.shrink();
    return OfflineGameScaffold(
      title: 'كوب',
      backgroundColor: FunkyColors.coral,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _coinsStrip(),
            const SizedBox(height: 18),
            Text(
              '${owner.name}: لازم تقلب كارته',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < owner.hand.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GestureDetector(
                  onTap: () {
                    _engine.reveal(owner.name, i);
                    _afterEngineMove();
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: FlatColors.tileWhite,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: FlatColors.border),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'كارت ${i + 1}',
                          style: flatCairo(
                            fontSize: 13,
                            color: FlatColors.ink.withValues(alpha: 0.6),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          owner.hand[i].label,
                          style: flatCairo(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: _roleColor(owner.hand[i]),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildExchange() {
    final me = _engine.actor!;
    final pool = [...me.hand, ..._engine.exchangeDrawn];
    return OfflineGameScaffold(
      title: 'كوب',
      backgroundColor: FunkyColors.mint,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${me.name}: اختار كارتين تفضل معاك',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final r in pool)
                  GestureDetector(
                    onTap: () {
                      if (_keep.contains(r)) {
                        setState(() => _keep.remove(r));
                      } else if (_keep.length < me.hand.length) {
                        setState(() => _keep.add(r));
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _keep.contains(r)
                              ? FunkyColors.coral
                              : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: _roleChip(r),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            FunkyButton(
              label: 'خلاص (${_keep.length}/${me.hand.length})',
              accent: FlatColors.tilePastels[2],
              icon: Icons.check_rounded,
              onPressed: _keep.length == me.hand.length
                  ? () {
                      _engine.keepExchange(List.of(_keep));
                      _afterEngineMove();
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGameOver() {
    return OfflineGameScaffold(
      title: 'كوب',
      backgroundColor: FunkyColors.amber,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('🏆', style: TextStyle(fontSize: 70)),
            const SizedBox(height: 10),
            Text(
              '${_engine.gameWinner ?? ''} كسب!',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            _coinsStrip(),
            const SizedBox(height: 24),
            FunkyButton(
              label: 'العب تاني',
              accent: FlatColors.tilePastels[2],
              icon: Icons.refresh_rounded,
              onPressed: () => setState(() {
                _started = false;
                _showIntro = true;
                _confirmedKey = null;
              }),
            ),
          ],
        ),
      ),
    );
  }
}

/// شرح «كوب» بالتفصيل كصفحة مستقلة: بتنزل من تحت في اللعب، وبتتقدر
/// تتعرض لوحدها في التستات والصور.
class CoupRulesSheet extends StatelessWidget {
  const CoupRulesSheet({super.key});

  TextStyle _title() => flatCairo(
    fontSize: 22,
    fontWeight: FontWeight.w900,
    color: FlatColors.ink,
  );
  TextStyle _head() => flatCairo(
    fontSize: 17,
    fontWeight: FontWeight.w900,
    color: FlatColors.ink,
  );
  TextStyle _body() =>
      flatCairo(fontSize: 14, color: FlatColors.ink.withValues(alpha: 0.85));

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: FlatColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('كوب — القوانين بالتفصيل', style: _title()),
          const SizedBox(height: 10),
          Text(
            'الهدف: تفضل آخر لاعب عنده كارت تأثير. كل لاعب بيبدأ بكارتين '
            'مخفيين (تأثيره) و٢ عملة. اللي يخسر كل تأثيره بيخرج.',
            style: _body(),
          ),
          const SizedBox(height: 18),
          Text('الكروت الخمسة وإيه اللي بتعمله', style: _head()),
          const SizedBox(height: 8),
          for (final r in CoupRole.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('• ${r.label}: ${r.rule}', style: _body()),
            ),
          const SizedBox(height: 18),
          Text('الحركات في دورك (واحدة بس)', style: _head()),
          const SizedBox(height: 8),
          for (final a in CoupAction.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '• ${a.label}${a.cost > 0 ? ' (${a.cost} عملات)' : ''}: ${a.rule}',
                style: _body(),
              ),
            ),
          const SizedBox(height: 18),
          Text('«تحدي» يعني إيه؟', style: _head()),
          const SizedBox(height: 8),
          Text(
            'لو حد قال «ضريبة» يعني بيدّعي إن معاه الدوق. تقدر تقوله '
            '«تحدي!» — لو الكارت معاه فعلًا، انت اللي بتقلب كارت وبتخسر '
            'تأثير. ولو مكنش معاه، هو اللي بيقلب كارت وحركته بتتلغي. '
            'اللي بيكدب بيتكشف، واللي بيتحدى غلط بيتعاقب.',
            style: _body(),
          ),
          const SizedBox(height: 18),
          Text('«حجب» يعني إيه؟', style: _head()),
          const SizedBox(height: 8),
          Text(
            'في حركات ينفع تتحجب: المعونة الخارجية (بالحجب بالدوق)، '
            'السرقة (بالكابتن أو السفير)، والاغتيال (بالكونتيسة). '
            'الحجب برضه بينفع يتحداه صاحب الحركة: لو اللي حجب مش معاه '
            'الكارت، بيقلب كارت وحركته الأصلية بتعدي.',
            style: _body(),
          ),
          const SizedBox(height: 18),
          Text('أول مرة؟ امشي كده', style: _head()),
          const SizedBox(height: 8),
          Text(
            '١) خد «دخل» أول دورين واجمع عملات.\n'
            '٢) لما توصل ٧ عملات اعمل «انقلاب» — مفيش تحدي ولا حجب، '
            'وبيشيل تأثير لاعب مضمون.\n'
            '٣) متدّعيش كارت مش معاك على لاعب شاطر، ومتتحداش إلا لو '
            'متأكد إنه بيكدب.',
            style: _body(),
          ),
        ],
      ),
    );
  }
}
