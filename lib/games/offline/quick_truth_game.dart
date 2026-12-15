import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/results_service.dart';
import '../../services/settings_service.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import 'quick_truth_logic.dart';

/// صح ولا غلط: جمل سريعة، عندك ٣ أرواح، وكل غلطة بتاكل روح.
class QuickTruthGame extends StatefulWidget {
  const QuickTruthGame({super.key});

  static const String gameName = 'صح ولا غلط';
  static const String _bestKey = 'quick_truth';

  @override
  State<QuickTruthGame> createState() => _QuickTruthGameState();
}

class _QuickTruthGameState extends State<QuickTruthGame> {
  TruthRun _run = TruthRun();
  bool _showIntro = true;
  bool _locked = false;
  bool? _picked;
  int _best = 0;
  String _playerName = 'لاعب 1';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final best = await SettingsService.getHighScore(QuickTruthGame._bestKey);
    final name = SettingsService.userName;
    if (!mounted) return;
    setState(() {
      _best = best;
      _playerName = name.trim().isEmpty ? 'لاعب 1' : name.trim();
    });
  }

  Future<void> _answer(bool saidTrue) async {
    if (_locked || _run.isOver) return;
    AudioService.playClick();
    final ok = _run.answer(saidTrue);
    setState(() {
      _picked = saidTrue;
      _locked = true;
    });
    if (ok) {
      AudioService.playSuccess();
    } else {
      AudioService.playFailure();
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() {
      _picked = null;
      _locked = false;
    });
    if (_run.isOver) await _finish();
  }

  Future<void> _finish() async {
    if (_run.score > _best) {
      _best = _run.score;
      await SettingsService.setHighScore(QuickTruthGame._bestKey, _best);
    }
    final passed = _run.correct >= 10;
    if (passed) AudioService.playWinVoice();
    await ResultsService.instance.recordWin(
      game: QuickTruthGame.gameName,
      winner: passed ? _playerName : kBotsWinnerLabel,
      players: <String>[_playerName],
    );
    if (mounted) setState(() {});
  }

  void _restart() {
    AudioService.playClick();
    setState(() {
      _run = TruthRun();
      _picked = null;
      _locked = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: QuickTruthGame.gameName,
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: QuickTruthGame.gameName,
          description:
              'جملة ورا جملة: اختار «صح» أو «غلط». عندك ٣ أرواح، وكل غلطة '
              'بتاكل روح — جاوب ١٠ صح تعدّي.',
          icon: '✅',
          onStart: () {
            AudioService.playClick();
            setState(() => _showIntro = false);
          },
        ),
      );
    }
    return OfflineGameScaffold(
      title: QuickTruthGame.gameName,
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            children: <Widget>[
              _topBar(),
              const SizedBox(height: 16),
              Expanded(
                child: _run.isOver ? _overCard() : _statementCard(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: FlatColors.border, width: 1.6),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: <Widget>[
          _stat('أرواح', '${_run.livesLeft < 0 ? 0 : _run.livesLeft}'),
          _stat('صح', '${_run.correct}'),
          _stat('أحسن نتيجة', _best == 0 ? '—' : '$_best'),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: flatCairo(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: FlatColors.ink.withValues(alpha: 0.55),
          ),
        ),
        Text(
          value,
          textDirection: TextDirection.ltr,
          style: flatCairo(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
      ],
    );
  }

  Widget _statementCard() {
    final statement = _run.current;
    return Column(
      children: <Widget>[
        Expanded(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: FlatColors.tileWhite,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: FlatColors.border, width: 1.8),
            ),
            child: Center(
              child: Text(
                statement.text,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: flatCairo(
                  fontSize: 24,
                  height: 1.5,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: _answerButton(
                'صح',
                const Color(0xFF2E7D32),
                true,
                statement.isTrue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _answerButton(
                'غلط',
                const Color(0xFFC62828),
                false,
                statement.isTrue,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _answerButton(String label, Color color, bool value, bool correct) {
    final picked = _picked;
    final revealed = picked != null;
    final isThis = picked == value;
    final bg = revealed && isThis
        ? (value == correct ? const Color(0xFF2E7D32) : const Color(0xFFC62828))
        : revealed && value == correct
        ? const Color(0xFF2E7D32)
        : FlatColors.tileWhite;
    final fg = bg == FlatColors.tileWhite ? FlatColors.ink : FlatColors.tileWhite;
    return GestureDetector(
      onTap: () => _answer(value),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: FlatColors.border, width: 1.6),
        ),
        child: Center(
          child: Text(
            label,
            style: flatCairo(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }

  Widget _overCard() {
    final passed = _run.correct >= 10;
    return Center(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: FlatColors.border, width: 1.8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              passed ? 'عدّيت!' : 'جرّب تاني',
              style: flatCairo(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: passed
                    ? const Color(0xFF2E7D32)
                    : const Color(0xFFC62828),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${_run.correct} صح و${_run.wrong} غلط',
              style: flatCairo(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            GestureDetector(
              onTap: _restart,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: FlatColors.ink,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(
                    'جولة تانية',
                    style: flatCairo(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.tileWhite,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
