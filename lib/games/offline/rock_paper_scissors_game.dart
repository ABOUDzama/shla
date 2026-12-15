import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/results_service.dart';
import '../../services/settings_service.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import 'rps_logic.dart';

/// حجر ورقة مقص ضد فرفوش: أول واحد يكسب ٣ جولات ياخد المباراة.
class RockPaperScissorsGame extends StatefulWidget {
  const RockPaperScissorsGame({super.key});

  static const String gameName = 'حجر ورقة مقص';

  @override
  State<RockPaperScissorsGame> createState() => _RockPaperScissorsGameState();
}

class _RockPaperScissorsGameState extends State<RockPaperScissorsGame> {
  final Random _random = Random();
  final RpsMatch _match = RpsMatch(target: 3);

  bool _showIntro = true;
  RpsMove? _playerMove;
  RpsMove? _botMove;
  int _lastResult = 0;
  bool _revealing = false;
  String _playerName = 'لاعب 1';

  @override
  void initState() {
    super.initState();
    _loadName();
  }

  Future<void> _loadName() async {
    final name = SettingsService.userName;
    if (!mounted) return;
    setState(() {
      _playerName = name.trim().isEmpty ? 'لاعب 1' : name.trim();
    });
  }

  Future<void> _play(RpsMove move) async {
    if (_revealing || _match.isOver) return;
    AudioService.playClick();
    setState(() {
      _revealing = true;
      _playerMove = move;
      _botMove = null;
      _lastResult = 0;
    });
    // لحظة كشف قصيرة عشان الحركة متطلعش فجأة.
    await Future<void>.delayed(const Duration(milliseconds: 320));
    if (!mounted) return;
    final bot = botMove(_random);
    final result = _match.play(move, bot);
    setState(() {
      _botMove = bot;
      _lastResult = result;
      _revealing = false;
    });
    if (result > 0) {
      AudioService.playClick();
    } else if (result < 0) {
      AudioService.playFailure();
    }
    if (_match.isOver) {
      await _finish();
    }
  }

  Future<void> _finish() async {
    final won = _match.playerWon;
    await ResultsService.instance.recordWin(
      game: RockPaperScissorsGame.gameName,
      winner: won ? _playerName : kBotsWinnerLabel,
      players: <String>[_playerName],
    );
    if (won) AudioService.playWinVoice();
  }

  void _restart() {
    AudioService.playClick();
    setState(() {
      _match.reset();
      _playerMove = null;
      _botMove = null;
      _lastResult = 0;
      _revealing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: RockPaperScissorsGame.gameName,
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: RockPaperScissorsGame.gameName,
          description:
              'اختار حجر أو ورقة أو مقص. أول واحد يكسب ٣ جولات ياخد المباراة، '
              'والتعادل مش بيتحسب.',
          icon: '✌️',
          onStart: () {
            AudioService.playClick();
            setState(() => _showIntro = false);
          },
        ),
      );
    }
    return OfflineGameScaffold(
      title: RockPaperScissorsGame.gameName,
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            children: <Widget>[
              _scoreBar(),
              const SizedBox(height: 14),
              Expanded(child: _arena()),
              const SizedBox(height: 12),
              if (_match.isOver) _overCard() else _choices(),
            ],
          ),
        ),
      ),
    );
  }

  /// أيقونات بدل الإيموجي: مضمونة تترسم على كل جهاز.
  IconData _icon(RpsMove move) => switch (move) {
    RpsMove.rock => Icons.hexagon_rounded,
    RpsMove.paper => Icons.description_rounded,
    RpsMove.scissors => Icons.content_cut_rounded,
  };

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
          _scoreCell(_playerName, _match.playerWins),
          Text(
            'الجولة ${_match.rounds}',
            style: flatCairo(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: FlatColors.ink.withValues(alpha: 0.55),
            ),
          ),
          _scoreCell('فرفوش', _match.otherWins),
        ],
      ),
    );
  }

  Widget _scoreCell(String name, int score) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          name,
          style: flatCairo(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        Text(
          '$score',
          style: flatCairo(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
      ],
    );
  }

  Widget _arena() {
    final mine = _playerMove;
    final theirs = _botMove;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: FlatColors.border, width: 1.8),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: <Widget>[
              _hand(mine == null ? Icons.help_outline_rounded : _icon(mine),
                  mine?.label ?? 'انت'),
              Text(
                'ضد',
                style: flatCairo(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink.withValues(alpha: 0.45),
                ),
              ),
              _hand(
                _revealing || theirs == null
                    ? Icons.help_outline_rounded
                    : _icon(theirs),
                'فرفوش',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            _verdict(),
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: _verdictColor(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hand(IconData icon, String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 54, color: FlatColors.ink),
        const SizedBox(height: 6),
        Text(
          label,
          style: flatCairo(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: FlatColors.ink.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }

  String _verdict() {
    if (_playerMove == null) return 'اختار حركتك';
    if (_revealing) return 'فرفوش بيفكر…';
    if (_match.isOver) {
      return _match.playerWon ? 'كسبت المباراة! 🎉' : 'فرفوش كسب المباراة';
    }
    return switch (_lastResult) {
      1 => 'الجولة ليك',
      -1 => 'الجولة لفرفوش',
      _ => 'تعادل — مفيش نقطة',
    };
  }

  Color _verdictColor() {
    if (_playerMove == null || _revealing) {
      return FlatColors.ink.withValues(alpha: 0.6);
    }
    if (_match.isOver) {
      return _match.playerWon
          ? const Color(0xFF2E7D32)
          : const Color(0xFFC62828);
    }
    return switch (_lastResult) {
      1 => const Color(0xFF2E7D32),
      -1 => const Color(0xFFC62828),
      _ => FlatColors.ink.withValues(alpha: 0.7),
    };
  }

  Widget _choices() {
    return Row(
      children: <Widget>[
        for (final move in RpsMove.values) ...<Widget>[
          Expanded(child: _choiceButton(move)),
          if (move != RpsMove.values.last) const SizedBox(width: 10),
        ],
      ],
    );
  }

  Widget _choiceButton(RpsMove move) {
    return GestureDetector(
      onTap: () => _play(move),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: FlatColors.border, width: 1.6),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(_icon(move), size: 30, color: FlatColors.ink),
            const SizedBox(height: 4),
            Text(
              move.label,
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _overCard() {
    final won = _match.playerWon;
    return Column(
      children: <Widget>[
        Text(
          won ? 'برافو $_playerName!' : 'فرفوش كسب المرة دي',
          style: flatCairo(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: _restart,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: FlatColors.ink,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Center(
              child: Text(
                'مباراة تانية',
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
    );
  }
}
