import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/results_service.dart';
import '../../services/settings_service.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import 'number_order_logic.dart';

/// ترتيب الأرقام: دوس على الأرقام من ١ لـ ١٦ بالترتيب بأسرع وقت.
class NumberOrderGame extends StatefulWidget {
  const NumberOrderGame({super.key});

  static const String gameName = 'ترتيب الأرقام';
  static const String _bestKey = 'number_order';

  @override
  State<NumberOrderGame> createState() => _NumberOrderGameState();
}

class _NumberOrderGameState extends State<NumberOrderGame> {
  NumberOrderRun _run = NumberOrderRun();
  bool _showIntro = true;
  int? _wrongTap;
  int _best = 0;
  String _playerName = 'لاعب 1';
  bool _scored = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final best = await SettingsService.getHighScore(NumberOrderGame._bestKey);
    final name = SettingsService.userName;
    if (!mounted) return;
    setState(() {
      _best = best;
      _playerName = name.trim().isEmpty ? 'لاعب 1' : name.trim();
    });
  }

  Future<void> _tap(int value) async {
    if (_run.isDone) return;
    final ok = _run.tap(value);
    if (ok) {
      AudioService.playClick();
      setState(() => _wrongTap = null);
      if (_run.isDone) await _finish();
      return;
    }
    AudioService.playFailure();
    setState(() => _wrongTap = value);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    setState(() => _wrongTap = null);
  }

  Future<void> _finish() async {
    if (_scored) return;
    _scored = true;
    final score = _run.score;
    if (score > _best) {
      _best = score;
      await SettingsService.setHighScore(NumberOrderGame._bestKey, _best);
    }
    AudioService.playWinVoice();
    await ResultsService.instance.recordWin(
      game: NumberOrderGame.gameName,
      winner: _playerName,
      players: <String>[_playerName],
    );
    if (mounted) setState(() {});
  }

  void _restart() {
    AudioService.playClick();
    setState(() {
      _run = NumberOrderRun();
      _wrongTap = null;
      _scored = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: NumberOrderGame.gameName,
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: NumberOrderGame.gameName,
          description:
              '١٦ رقم مخلوطين. دوس عليهم بالترتيب من ١ لـ ١٦ بأسرع وقت. '
              'الغلطة بتتحسب والوقت بيحدد نتيجتك.',
          icon: '🔢',
          onStart: () {
            AudioService.playClick();
            setState(() => _showIntro = false);
          },
        ),
      );
    }
    return OfflineGameScaffold(
      title: NumberOrderGame.gameName,
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            children: <Widget>[
              _topBar(),
              const SizedBox(height: 14),
              Expanded(
                child: _run.isDone ? _doneCard() : _grid(),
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
          _stat('التالي', '${_run.next > _run.size ? _run.size : _run.next}'),
          _stat('غلطات', '${_run.mistakes}'),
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

  Widget _grid() {
    const columns = 4;
    return GridView.count(
      crossAxisCount: columns,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      children: <Widget>[
        for (final value in _run.tiles) _tile(value),
      ],
    );
  }

  Widget _tile(int value) {
    final isDone = _run.done.contains(value);
    final isWrong = _wrongTap == value;
    final bg = isDone
        ? const Color(0xFF2E7D32)
        : isWrong
        ? const Color(0xFFC62828)
        : FlatColors.tileWhite;
    final fg = isDone || isWrong ? FlatColors.tileWhite : FlatColors.ink;
    return GestureDetector(
      onTap: isDone ? null : () => _tap(value),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: FlatColors.border, width: 1.6),
        ),
        child: Center(
          child: Text(
            '$value',
            textDirection: TextDirection.ltr,
            style: flatCairo(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }

  Widget _doneCard() {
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
              'خلصت في ${_run.elapsedLabel}',
              style: flatCairo(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF2E7D32),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${_run.mistakes} غلطة — نتيجة ${_run.score}',
              style: flatCairo(
                fontSize: 14,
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
