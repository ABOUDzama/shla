import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/results_service.dart';
import '../../screens/global_player_selection_screen.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/game_intro_widget.dart';
import 'love_letter_logic.dart';

/// رسالة حب — pass-and-play clone of the official Love Letter (AEG) rules.
class LoveLetterGame extends StatefulWidget {
  const LoveLetterGame({super.key, this.seed = 11, this.debugPlayers});

  /// Deterministic seed for tests.
  final int seed;

  /// Test hook: start straight into a game with these players, skipping the
  /// intro and the shared player picker.
  final List<String>? debugPlayers;

  static const String gameTitle = 'رسالة حب';

  @override
  State<LoveLetterGame> createState() => _LoveLetterGameState();
}

enum _Stage { pass, play, result }

class _LoveLetterGameState extends State<LoveLetterGame> {
  late LoveLetterEngine _engine;
  bool _showIntro = true;
  bool _started = false;
  _Stage _stage = _Stage.pass;
  LlCard? _picked;
  LlPlayer? _target;
  bool _peekShown = false;

  @override
  void initState() {
    super.initState();
    _engine = LoveLetterEngine(seed: widget.seed);
    final names = widget.debugPlayers;
    if (names != null) {
      _engine.startGame(names);
      _showIntro = false;
      _started = true;
      _stage = _Stage.pass;
    }
  }

  void _start(List<String> names) {
    AudioService.playClick();
    setState(() {
      _engine = LoveLetterEngine(seed: widget.seed + names.length)
        ..startGame(names);
      _started = true;
      _stage = _Stage.pass;
      _picked = null;
      _target = null;
      _peekShown = false;
    });
  }

  Color _colorOf(LlCard c) {
    switch (c) {
      case LlCard.guard:
        return const Color(0xFF7B8FA8);
      case LlCard.priest:
        return FunkyColors.sky;
      case LlCard.baron:
        return FunkyColors.violet;
      case LlCard.handmaid:
        return FunkyColors.mint;
      case LlCard.prince:
        return FunkyColors.orange;
      case LlCard.king:
        return FunkyColors.amber;
      case LlCard.countess:
        return FunkyColors.pink;
      case LlCard.princess:
        return FunkyColors.coral;
    }
  }

  void _pickCard(LlCard c) {
    if (!_engine.canPlay(c)) {
      AudioService.playClick();
      setState(() {});
      return;
    }
    final targets = _engine.targetsFor(c);
    AudioService.playClick();
    if (targets.isEmpty && c != LlCard.guard) {
      _play(c, null, null);
      return;
    }
    setState(() {
      _picked = c;
      _target = null;
    });
  }

  void _play(LlCard c, LlPlayer? target, LlCard? guess) {
    final ok = _engine.play(c, target: target, guess: guess);
    if (!ok) {
      setState(() {});
      return;
    }
    // Playing a card is a correct move, not a win: this used to fire the
    // victory sound on every single turn.
    AudioService.playSuccess();
    setState(() {
      _picked = null;
      _target = null;
      _peekShown = false;
      _stage = _Stage.result;
    });
    if (_engine.gameOver) {
      final names = _engine.players.map((p) => p.name).toList();
      ResultsService.instance.recordWin(
        game: LoveLetterGame.gameTitle,
        winner: _engine.gameWinner ?? '',
        players: names,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'رسالة حب',
        backgroundColor: FunkyColors.pink,
        showAi: false,
        body: GameIntroWidget(
          title: 'رسالة حب',
          icon: '💌',
          description:
              '16 كارت و2 لـ4 لاعبين. في دورك اسحب كارت وارمي واحد من الاتنين، وكل كارت ليه قوة: الحرس بيخمّن، الكاهن بيبص، البارون بيقارن، الوصيفة بتحميك، الأمير بيرمّي، الملك بيبدّل، الكونتيسة بتتحبس، والأميرة لو رميتها بتخرج. آخر واحد صاحي أو صاحب أعلى كارت لما الكروت تخلص بياخد قلب 💗. اللي يجمع عدد القلوب المطلوب (7 في 2 لاعبين، 5 في 3، 4 في 4) يكسب. على قواعد اللعبة الأصلية بالحرف، والموبايل بيتنقل بين اللاعبين عشان كل واحد يشوف كارته في السر.',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (!_started) {
      return GlobalPlayerSelectionScreen(
        gameTitle: LoveLetterGame.gameTitle,
        minPlayers: 2,
        maxPlayers: 4,
        onStartGame: (ctx, selected) => _start(selected),
      );
    }

    if (_engine.gameOver) return _buildMatchEnd();
    if (_engine.roundOver) return _buildRoundEnd();

    return OfflineGameScaffold(
      title: 'رسالة حب',
      backgroundColor: FunkyColors.pink,
      showAi: false,
      body: _stage == _Stage.pass
          ? _buildPass()
          : _stage == _Stage.result
          ? _buildResultBody()
          : _buildTurn(),
    );
  }

  Widget _buildScoreStrip() {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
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
              '${p.out ? '✖️' : '💗'} ${p.name} ${p.tokens}',
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: FlatColors.ink,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPass() {
    final p = _engine.current!;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildScoreStrip(),
          const SizedBox(height: 18),
          Text(
            'الجولة ${_engine.roundNumber}',
            style: flatCairo(fontSize: 15, color: FlatColors.ink),
          ),
          const SizedBox(height: 8),
          const Text('📱', style: TextStyle(fontSize: 60)),
          const SizedBox(height: 10),
          Text(
            'مرر الموبايل لـ ${p.name}',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'محدش غيرك يشوف كارته',
            style: flatCairo(
              fontSize: 14,
              color: FlatColors.ink.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 22),
          FunkyButton(
            label: 'أنا ${p.name}',
            accent: FlatColors.tilePastels[2],
            icon: Icons.visibility_rounded,
            onPressed: () => setState(() => _stage = _Stage.play),
          ),
          const SizedBox(height: 12),
          Text(
            'الكروت الباقية في الكومة: ${_engine.deck.length}',
            style: flatCairo(
              fontSize: 13,
              color: FlatColors.ink.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTurn() {
    final me = _engine.current!;
    final hand = me.hand;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildScoreStrip(),
          const SizedBox(height: 14),
          Text(
            'دور ${me.name}',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          if (_engine.needsDraw)
            FunkyButton(
              label: 'اسحب كارت 🂠',
              accent: FlatColors.tilePastels[3],
              icon: Icons.download_rounded,
              onPressed: () => setState(() => _engine.draw()),
            ),
          if (_picked == null) ...[
            const SizedBox(height: 14),
            Text(
              _engine.needsDraw ? 'اسحب الأول بعدين اختار' : 'اختار كارت ترميه',
              textAlign: TextAlign.center,
              style: flatCairo(fontSize: 14, color: FlatColors.ink),
            ),
            const SizedBox(height: 10),
            for (final c in hand)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _cardTile(
                  c,
                  enabled: _engine.canPlay(c),
                  onTap: () => _pickCard(c),
                ),
              ),
            if (_engine.mustDiscardCountess())
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'معاك الكونتيسة مع الملك/الأمير: لازم ترمي الكونتيسة.',
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 13,
                    color: FunkyColors.coral,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ] else ...[
            const SizedBox(height: 14),
            _cardTile(_picked!, enabled: true, onTap: () {}),
            const SizedBox(height: 12),
            Text(
              _picked == LlCard.guard ? 'خمّن كارت مين؟' : 'اختار لاعب',
              textAlign: TextAlign.center,
              style: flatCairo(fontSize: 15, color: FlatColors.ink),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final p in _engine.targetsFor(_picked!))
                  GestureDetector(
                    onTap: () {
                      if (_picked == LlCard.guard) {
                        setState(() => _target = p);
                      } else {
                        _play(_picked!, p, null);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _target == p
                            ? FlatColors.tilePastels[2]
                            : Colors.white,
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: FlatColors.border),
                      ),
                      child: Text(
                        p.name,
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
            if (_picked == LlCard.guard && _target != null) ...[
              const SizedBox(height: 14),
              Text(
                '${_target!.name} معاه أنهي كارت؟',
                textAlign: TextAlign.center,
                style: flatCairo(fontSize: 15, color: FlatColors.ink),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final c in LlCard.values)
                    if (c != LlCard.guard)
                      GestureDetector(
                        onTap: () => _play(_picked!, _target, c),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: FlatColors.tileWhite,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: FlatColors.border),
                          ),
                          child: Text(
                            '${c.value} ${c.label}',
                            style: flatCairo(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: FlatColors.ink,
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => setState(() {
                _picked = null;
                _target = null;
              }),
              child: Text(
                'رجوع',
                style: flatCairo(fontSize: 14, color: FlatColors.ink),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _cardTile(
    LlCard c, {
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _colorOf(c), width: 2),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _colorOf(c),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${c.value}',
                  style: flatCairo(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.label,
                      style: flatCairo(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: FlatColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      c.rule,
                      style: flatCairo(
                        fontSize: 12,
                        color: FlatColors.ink.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultBody() {
    final peek = _engine.peekCard;
    final showPeek = peek != null && _engine.peekOwner != null && !_peekShown;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('✅', style: TextStyle(fontSize: 50)),
          const SizedBox(height: 12),
          Text(
            _engine.banner ?? 'تم',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
          if (showPeek) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: FlatColors.tileWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _colorOf(peek)),
              ),
              child: Column(
                children: [
                  Text(
                    'بصيت على كارت ${_engine.peekPlayer} في السر:',
                    textAlign: TextAlign.center,
                    style: flatCairo(fontSize: 13, color: FlatColors.ink),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${peek.value} ${peek.label}',
                    style: flatCairo(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: _colorOf(peek),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 22),
          FunkyButton(
            label: showPeek ? 'شفت، تمام' : 'تمام، دور اللي بعده',
            accent: FlatColors.tilePastels[1],
            icon: Icons.check_rounded,
            onPressed: () {
              AudioService.playClick();
              setState(() {
                if (showPeek) {
                  _peekShown = true;
                } else {
                  _stage = _Stage.pass;
                }
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRoundEnd() {
    return OfflineGameScaffold(
      title: 'رسالة حب',
      backgroundColor: FunkyColors.mint,
      showAi: false,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('💗', style: TextStyle(fontSize: 60)),
            const SizedBox(height: 10),
            Text(
              _engine.roundWinner == null
                  ? 'الجولة خلصت من غير فايز'
                  : '${_engine.roundWinner} خد قلب الجولة!',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            _buildScoreStrip(),
            const SizedBox(height: 10),
            Text(
              'محتاج ${_engine.tokensToWin} قلوب تكسب الماتش',
              style: flatCairo(fontSize: 13, color: FlatColors.ink),
            ),
            const SizedBox(height: 22),
            FunkyButton(
              label: 'الجولة الجاية',
              accent: FlatColors.tilePastels[2],
              icon: Icons.play_arrow_rounded,
              onPressed: () {
                AudioService.playClick();
                setState(() {
                  _engine.nextRound();
                  _stage = _Stage.pass;
                  _picked = null;
                  _target = null;
                  _peekShown = false;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatchEnd() {
    return OfflineGameScaffold(
      title: 'رسالة حب',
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
              '${_engine.gameWinner} كسب الماتش!',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            _buildScoreStrip(),
            const SizedBox(height: 24),
            FunkyButton(
              label: 'العب تاني',
              accent: FlatColors.tilePastels[2],
              icon: Icons.refresh_rounded,
              onPressed: () => setState(() {
                _started = false;
                _showIntro = true;
              }),
            ),
          ],
        ),
      ),
    );
  }
}
