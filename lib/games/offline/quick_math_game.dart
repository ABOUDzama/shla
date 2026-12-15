import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/results_service.dart';
import '../../services/settings_service.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import 'math_logic.dart';

/// حساب سريع: ١٠ أسئلة جمع وطرح وضرب، تختار الإجابة من ٤ اختيارات.
class QuickMathGame extends StatefulWidget {
  const QuickMathGame({super.key});

  static const String gameName = 'حساب سريع';
  static const String _bestKey = 'quick_math';
  static const int passMark = 7;

  @override
  State<QuickMathGame> createState() => _QuickMathGameState();
}

class _QuickMathGameState extends State<QuickMathGame> {
  final Random _random = Random();
  final MathRun _run = MathRun(total: 10);

  MathQuestion? _question;
  int? _picked;
  int _best = 0;
  bool _showIntro = true;
  bool _locked = false;
  String _playerName = 'لاعب 1';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final best = await SettingsService.getHighScore(QuickMathGame._bestKey);
    final name = SettingsService.userName;
    if (!mounted) return;
    setState(() {
      _best = best;
      _playerName = name.trim().isEmpty ? 'لاعب 1' : name.trim();
      _question = makeQuestion(_random);
    });
  }

  Future<void> _pick(int value) async {
    final q = _question;
    if (q == null || _locked || _run.isOver) return;
    AudioService.playClick();
    final ok = _run.answer(q, value);
    setState(() {
      _picked = value;
      _locked = true;
    });
    if (ok) {
      AudioService.playSuccess();
    } else {
      AudioService.playFailure();
    }
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    setState(() {
      _picked = null;
      _locked = false;
      _question = _run.isOver ? null : makeQuestion(_random);
    });
    if (_run.isOver) {
      await _finish();
    }
  }

  Future<void> _finish() async {
    if (_run.correct > _best) {
      _best = _run.correct;
      await SettingsService.setHighScore(QuickMathGame._bestKey, _best);
    }
    final passed = _run.correct >= QuickMathGame.passMark;
    if (passed) AudioService.playWinVoice();
    await ResultsService.instance.recordWin(
      game: QuickMathGame.gameName,
      winner: passed ? _playerName : kBotsWinnerLabel,
      players: <String>[_playerName],
    );
    if (mounted) setState(() {});
  }

  void _restart() {
    AudioService.playClick();
    setState(() {
      _run.reset();
      _picked = null;
      _locked = false;
      _question = makeQuestion(_random);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: QuickMathGame.gameName,
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: QuickMathGame.gameName,
          description:
              '١٠ أسئلة جمع وطرح وضرب. اختار الإجابة الصح بسرعة — '
              '${QuickMathGame.passMark} صح من ١٠ تعدّي.',
          icon: '✖️',
          onStart: () {
            AudioService.playClick();
            setState(() => _showIntro = false);
          },
        ),
      );
    }
    final q = _question;
    return OfflineGameScaffold(
      title: QuickMathGame.gameName,
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            children: <Widget>[
              _scoreBar(),
              const SizedBox(height: 14),
              Expanded(
                child: _run.isOver ? _overCard() : _questionCard(q),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scoreBar() {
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
          _stat('السؤال', '${min(_run.asked + 1, _run.total)}/${_run.total}'),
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

  Widget _questionCard(MathQuestion? q) {
    if (q == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 26),
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: FlatColors.border, width: 1.8),
          ),
          child: Text(
            q.text,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: flatCairo(
              fontSize: 40,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: Column(
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    Expanded(child: _optionButton(q.options[0], q.answer)),
                    const SizedBox(width: 12),
                    Expanded(child: _optionButton(q.options[1], q.answer)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Row(
                  children: <Widget>[
                    Expanded(child: _optionButton(q.options[2], q.answer)),
                    const SizedBox(width: 12),
                    Expanded(child: _optionButton(q.options[3], q.answer)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _optionButton(int option, int answer) {
    final picked = _picked;
    final isAnswer = option == answer;
    final showRight = picked != null && isAnswer;
    final showWrong = picked != null && picked == option && !isAnswer;
    final Color bg = showRight
        ? const Color(0xFF2E7D32)
        : showWrong
        ? const Color(0xFFC62828)
        : FlatColors.tileWhite;
    final Color fg = (showRight || showWrong)
        ? FlatColors.tileWhite
        : FlatColors.ink;
    return GestureDetector(
      onTap: () => _pick(option),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: FlatColors.border, width: 1.6),
        ),
        child: Center(
          child: Text(
            '$option',
            textDirection: TextDirection.ltr,
            style: flatCairo(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }

  Widget _overCard() {
    final passed = _run.correct >= QuickMathGame.passMark;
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
              '${_run.correct} صح من ${_run.total}',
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
