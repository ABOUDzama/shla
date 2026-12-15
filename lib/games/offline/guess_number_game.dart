import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/audio_service.dart';
import '../../services/results_service.dart';
import '../../services/settings_service.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import 'guess_logic.dart';

/// خمّن الرقم: فرفوش بيختار رقم من ١ لـ ١٠٠، وانت بتخمن وهو بيقولك أعلى
/// ولا أوطى. أقل عدد محاولات = أحسن نتيجة.
class GuessNumberGame extends StatefulWidget {
  const GuessNumberGame({super.key});

  static const String gameName = 'خمّن الرقم';
  static const String _bestKey = 'guess_number';

  @override
  State<GuessNumberGame> createState() => _GuessNumberGameState();
}

class _GuessNumberGameState extends State<GuessNumberGame> {
  final Random _random = Random();
  final TextEditingController _ctl = TextEditingController();
  final List<String> _log = <String>[];

  GuessRound? _round;
  GuessHint? _lastHint;
  int _best = 0;
  bool _showIntro = true;
  String _playerName = 'لاعب 1';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final best = await SettingsService.getHighScore(GuessNumberGame._bestKey);
    final name = SettingsService.userName;
    if (!mounted) return;
    setState(() {
      _best = best;
      _playerName = name.trim().isEmpty ? 'لاعب 1' : name.trim();
      _round = GuessRound(target: newTarget(_random));
    });
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final round = _round;
    if (round == null || round.solved) return;
    final value = int.tryParse(_ctl.text.trim());
    if (value == null || value < 1 || value > round.max) {
      setState(() => _lastHint = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('اكتب رقم من ١ لـ ${round.max}')),
      );
      return;
    }
    AudioService.playClick();
    final hint = round.guess(value);
    _ctl.clear();
    setState(() {
      _lastHint = hint;
      _log.insert(0, '$value — ${hint.message}');
    });
    if (hint == GuessHint.correct) {
      AudioService.playWinVoice();
      if (round.score > _best) {
        _best = round.score;
        await SettingsService.setHighScore(GuessNumberGame._bestKey, _best);
      }
      await ResultsService.instance.recordWin(
        game: GuessNumberGame.gameName,
        winner: _playerName,
        players: <String>[_playerName],
      );
      if (mounted) setState(() {});
    } else if (hint == GuessHint.tooHigh) {
      AudioService.playTick();
    }
  }

  void _restart() {
    AudioService.playClick();
    setState(() {
      _round = GuessRound(target: newTarget(_random));
      _lastHint = null;
      _log.clear();
      _ctl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: GuessNumberGame.gameName,
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: GuessNumberGame.gameName,
          description:
              'فرفوش اختار رقم من ١ لـ ١٠٠. خمّن وهو هيقولك أعلى ولا أوطى — '
              'أقل محاولات = نتيجة أحسن.',
          icon: '🔢',
          onStart: () {
            AudioService.playClick();
            setState(() => _showIntro = false);
          },
        ),
      );
    }
    final round = _round;
    return OfflineGameScaffold(
      title: GuessNumberGame.gameName,
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: round == null
            ? const Center(child: CircularProgressIndicator())
            : Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                child: Column(
                  children: <Widget>[
                    _rangeBar(round),
                    const SizedBox(height: 12),
                    if (round.solved) _solvedCard(round) else _guessCard(round),
                    const SizedBox(height: 12),
                    Expanded(child: _logList()),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _rangeBar(GuessRound round) {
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
          _stat('المدى', '${round.low}–${round.high}'),
          _stat('المحاولات', '${round.attempts}'),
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

  Widget _guessCard(GuessRound round) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FlatColors.border, width: 1.8),
      ),
      child: Column(
        children: <Widget>[
          Text(
            _lastHint?.message ?? 'خمّن رقم بين ${round.low} و ${round.high}',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: _hintColor(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _ctl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: flatCairo(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                  decoration: InputDecoration(
                    hintText: '00',
                    filled: true,
                    fillColor: FlatColors.bg,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: FlatColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: FlatColors.border),
                    ),
                  ),
                  onSubmitted: (_) => _submit(),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: _submit,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: FlatColors.ink,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'خمّن',
                    style: flatCairo(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.tileWhite,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _hintColor() => switch (_lastHint) {
    null => FlatColors.ink.withValues(alpha: 0.75),
    GuessHint.correct => const Color(0xFF2E7D32),
    GuessHint.tooLow => const Color(0xFF1565C0),
    GuessHint.tooHigh => const Color(0xFFC62828),
  };

  Widget _solvedCard(GuessRound round) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FlatColors.border, width: 1.8),
      ),
      child: Column(
        children: <Widget>[
          Text(
            'الرقم كان ${round.target}',
            style: flatCairo(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: const Color(0xFF2E7D32),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'وصلتله في ${round.attempts} محاولة — نتيجة ${round.score}',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: FlatColors.ink.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 12),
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
                  'رقم جديد',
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
    );
  }

  Widget _logList() {
    if (_log.isEmpty) {
      return Center(
        child: Text(
          'محاولاتك هتظهر هنا',
          style: flatCairo(
            fontSize: 12,
            color: FlatColors.ink.withValues(alpha: 0.4),
          ),
        ),
      );
    }
    return ListView.separated(
      itemCount: _log.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (BuildContext context, int i) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: FlatColors.border),
          ),
          child: Text(
            _log[i],
            style: flatCairo(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: FlatColors.ink.withValues(alpha: 0.8),
            ),
          ),
        );
      },
    );
  }
}
