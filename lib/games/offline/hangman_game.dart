import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/player_names.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import 'hangman_logic.dart';

/// الكلمة المخفية — pass-and-play hangman for two players on one phone.
///
/// Round 1: player A sets a word, player B guesses. Round 2 the roles swap.
/// Whoever uncovers their word with fewer wrong letters wins; the same number
/// of wrong letters is a draw. Six wrong letters and the guesser is out.
class HangmanGame extends StatefulWidget {
  const HangmanGame({super.key, this.seed = 7, this.debugPlayers});

  final int seed;

  /// Test hook: skip the intro and the player picker.
  final List<String>? debugPlayers;

  static const String gameTitle = 'الكلمة المخفية';

  @override
  State<HangmanGame> createState() => _HangmanGameState();
}

enum _Stage { intro, pick, set, pass, guess, roundOver, over }

class _HangmanGameState extends State<HangmanGame> {
  late Random _rng;
  _Stage _stage = _Stage.intro;
  List<String> _players = const [];
  int _round = 0; // 0 or 1
  List<HangmanWord> _choices = const [];
  HangmanWord? _picked;
  HangmanEngine? _engine;
  final List<int?> _wrongThisRound = [null, null];
  bool _wonThisRound = false;

  static const String _title = HangmanGame.gameTitle;

  @override
  void initState() {
    super.initState();
    _rng = Random(widget.seed);
    final names = widget.debugPlayers;
    if (names != null) {
      _players = List<String>.from(names);
      _stage = _Stage.set;
      _choices = HangmanWords.pickThree(_rng);
    }
  }

  String get _setter =>
      _players.isEmpty ? '' : _players[_round % _players.length];
  String get _guesser =>
      _players.length < 2 ? '' : _players[(_round + 1) % _players.length];

  void _start(List<String> players) {
    setState(() {
      _players = players;
      _round = 0;
      _wrongThisRound[0] = null;
      _wrongThisRound[1] = null;
      _choices = HangmanWords.pickThree(_rng);
      _stage = _Stage.set;
    });
  }

  void _pickWord(HangmanWord w) {
    AudioService.playClick();
    setState(() {
      _picked = w;
      _engine = HangmanEngine(word: w.word);
      _stage = _Stage.pass;
    });
  }

  void _guessLetter(String letter) {
    final engine = _engine;
    if (engine == null || engine.isOver) return;
    final wrongBefore = engine.wrongCount;
    if (!engine.guess(letter)) return;
    // A hit and a miss must not sound the same.
    if (engine.wrongCount > wrongBefore) {
      AudioService.playFailure();
    } else {
      AudioService.playSuccess();
    }
    if (engine.isWon || engine.isLost) {
      // Winning the word and running out of lives are opposite outcomes; both
      // used to play the victory cue.
      if (engine.isWon) {
        AudioService.playWinVoice();
      } else {
        AudioService.playLoseVoice();
      }
      setState(() {
        _wonThisRound = engine.isWon;
        _wrongThisRound[_round % 2] = engine.wrongCount;
        _stage = _Stage.roundOver;
      });
      return;
    }
    setState(() {});
  }

  void _nextRound() {
    if (_round == 0) {
      setState(() {
        _round = 1;
        _picked = null;
        _engine = null;
        _choices = HangmanWords.pickThree(_rng);
        _stage = _Stage.set;
      });
    } else {
      setState(() => _stage = _Stage.over);
    }
  }

  TextStyle _t(double size, {FontWeight w = FontWeight.w700, Color? color}) =>
      flatCairo(fontSize: size, fontWeight: w, color: color ?? FlatColors.ink);

  @override
  Widget build(BuildContext context) {
    return OfflineGameScaffold(
      title: _title,
      backgroundColor: FlatColors.bg,
      body: switch (_stage) {
        _Stage.intro => GameIntroWidget(
          icon: '🔤',
          title: _title,
          playersLabel: 'لاعبين على موبايل واحد',
          description:
              'واحد يختار كلمة سرية من غير ما التاني يشوف، والتاني يخمّن حرف حرف. ٦ غلطات والكلمة بتتقفل. بعدين بتتبادلوا الأدوار، واللي خمّن كلمته بأقل غلطات يكسب. 🔤',
          onStart: () => setState(() => _stage = _Stage.pick),
        ),
        _Stage.pick => _pick(),
        _Stage.set => _set(),
        _Stage.pass => _pass(),
        _Stage.guess => _guess(),
        _Stage.roundOver => _roundOver(),
        _Stage.over => _over(),
      },
    );
  }

  Widget _pick() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('مين هيلعب؟', style: _t(22, w: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(
              'محتاجين لاعبين اتنين على نفس الموبايل',
              style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 260,
              child: FilledButton(
                onPressed: () {
                  final me = PlayerNames.name(0);
                  final other = PlayerNames.name(1);
                  _start([me, other]);
                },
                child: Text('يلا بينا', style: _t(17, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _set() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text('دور $_setter', style: _t(20, w: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(
              'اختار كلمة سرية و$_guesser مش شايف',
              style: _t(13, color: FlatColors.ink.withValues(alpha: 0.65)),
            ),
            const SizedBox(height: 18),
            for (final w in _choices)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: SizedBox(
                  width: 260,
                  child: OutlinedButton(
                    onPressed: () => _pickWord(w),
                    style: OutlinedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                      backgroundColor: Colors.white,
                      side: BorderSide(
                        color: FlatColors.border,
                        width: 2,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          w.category,
                          style: _t(
                            11,
                            color: FlatColors.ink.withValues(alpha: 0.55),
                          ),
                        ),
                        Text(w.word, style: _t(18, w: FontWeight.w900)),
                      ],
                    ),
                  ),
                ),
              ),
            TextButton(
              onPressed: () =>
                  setState(() => _choices = HangmanWords.pickThree(_rng)),
              child: Text('كلمات تانية 🔄', style: _t(14)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pass() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text('📱', style: TextStyle(fontSize: 60)),
            const SizedBox(height: 12),
            Text('مرر الموبايل لـ$_guesser', style: _t(22, w: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(
              'الكلمة اتخبت، محدش يشوف الشاشة غير $_guesser',
              textAlign: TextAlign.center,
              style: _t(13, color: FlatColors.ink.withValues(alpha: 0.65)),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 240,
              child: FilledButton(
                onPressed: () => setState(() => _stage = _Stage.guess),
                child: Text(
                  'أنا $_guesser — يلا',
                  style: _t(16, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _guess() {
    final engine = _engine!;
    return LayoutBuilder(
      builder: (context, c) {
        // The whole guess screen fills the height: hearts at the top, the gallows
        // sized to the room left, the word in the middle and the keyboard filling
        // the width at the bottom. No band of empty background anywhere.
        const pad = 16.0;
        const gap = 6.0;
        final usableW = c.maxWidth - pad * 2;
        final keySize = ((usableW - gap * 5) / 6).clamp(36.0, 62.0);
        final gallowsH = ((c.maxHeight - 330) * 0.62).clamp(150.0, 320.0);
        final gallowsW = (gallowsH * 1.15).clamp(0.0, usableW);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(pad, 10, pad, 10),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight - 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      engine.heartsLeft.toString(),
                      style: _t(22, w: FontWeight.w900),
                    ),
                    const SizedBox(width: 8),
                    for (var i = 0; i < engine.maxWrong; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Icon(
                          i < engine.heartsLeft
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 22,
                          color: i < engine.heartsLeft
                              ? const Color(0xFFE5484D)
                              : FlatColors.ink.withValues(alpha: 0.25),
                        ),
                      ),
                  ],
                ),
                SizedBox(
                  height: gallowsH,
                  width: gallowsW,
                  child: CustomPaint(
                    painter: _GallowsPainter(wrong: engine.wrongCount),
                    size: Size(gallowsW, gallowsH),
                  ),
                ),
                Column(
                  children: [
                    if (_picked != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          'التصنيف: ${_picked!.category}',
                          style: _t(
                            13,
                            color: FlatColors.ink.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                    Text(
                      engine.masked,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.center,
                      style: _t(34, w: FontWeight.w900),
                    ),
                    if (engine.wrongLetters.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'غلط: ${engine.wrongLetters.join(' ')}',
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.center,
                        style: _t(15, color: const Color(0xFFD93025)),
                      ),
                    ],
                  ],
                ),
                Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final letter in HangmanEngine.letters)
                      _key(letter, engine, keySize),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _key(String letter, HangmanEngine engine, double size) {
    final used = engine.alreadyGuessed(letter);
    final right = used && engine.word.contains(letter);
    return SizedBox(
      width: size,
      height: size,
      child: OutlinedButton(
        onPressed: used ? null : () => _guessLetter(letter),
        style: OutlinedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
          padding: EdgeInsets.zero,
          backgroundColor: used
              ? (right
                    ? Color(0xFF2FB36B).withValues(alpha: 0.18)
                    : FlatColors.ink.withValues(alpha: 0.08))
              : Colors.white,
          side: BorderSide(color: FlatColors.border, width: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(letter, style: _t(size * 0.42, w: FontWeight.w900)),
      ),
    );
  }

  Widget _roundOver() {
    final engine = _engine!;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              _wonThisRound ? '🎉' : '💀',
              style: const TextStyle(fontSize: 60),
            ),
            const SizedBox(height: 10),
            Text(
              _wonThisRound
                  ? '$_guesser خمّنها! الكلمة: ${engine.revealed}'
                  : 'خلاص، $_guesser خسر. الكلمة كانت: ${engine.revealed}',
              textAlign: TextAlign.center,
              style: _t(19, w: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              'غلطات: ${engine.wrongCount} من ${engine.maxWrong}',
              style: _t(14, color: FlatColors.ink.withValues(alpha: 0.65)),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 250,
              child: FilledButton(
                onPressed: _nextRound,
                child: Text(
                  _round == 0 ? 'الدور التاني 🔁' : 'شوف النتيجة 🏆',
                  style: _t(16, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _over() {
    final a = _wrongThisRound[0] ?? HangmanEngine.defaultMaxWrong;
    final b = _wrongThisRound[1] ?? HangmanEngine.defaultMaxWrong;
    final winner = a == b ? null : (a < b ? 0 : 1);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (winner == null)
              Text('تعادل! 🤝', style: _t(24, w: FontWeight.w900))
            else
              VictoryFriends(
                gameTitle: _title,
                winnerName: _players[winner],
                winnerSeats: [winner],
                playerCount: _players.length,
                roundId: 'hangman-${widget.seed}',
                players: _players,
              ),
            const SizedBox(height: 10),
            Text(
              '${_players[0]}: ${a} غلط · ${_players[1]}: ${b} غلط',
              textDirection: TextDirection.rtl,
              style: _t(14, color: FlatColors.ink.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 240,
              child: FilledButton(
                onPressed: () => setState(() {
                  _round = 0;
                  _picked = null;
                  _engine = null;
                  _wrongThisRound[0] = null;
                  _wrongThisRound[1] = null;
                  _choices = HangmanWords.pickThree(_rng);
                  _stage = _Stage.set;
                }),
                child: Text(
                  'العبوا تاني',
                  style: _t(16, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The gallows: base, post, beam and rope are always there; the figure is
/// drawn one part per wrong letter (head, body, two arms, two legs).
class _GallowsPainter extends CustomPainter {
  _GallowsPainter({required this.wrong});
  final int wrong;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = FlatColors.ink.withValues(alpha: 0.8)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final w = size.width;
    final h = size.height;
    // base + post + beam + rope
    canvas.drawLine(Offset(w * 0.1, h * 0.95), Offset(w * 0.6, h * 0.95), ink);
    canvas.drawLine(
      Offset(w * 0.25, h * 0.95),
      Offset(w * 0.25, h * 0.08),
      ink,
    );
    canvas.drawLine(Offset(w * 0.25, h * 0.08), Offset(w * 0.7, h * 0.08), ink);
    canvas.drawLine(Offset(w * 0.7, h * 0.08), Offset(w * 0.7, h * 0.2), ink);

    final figure = Paint()
      ..color = const Color(0xFFE5484D)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final head = Offset(w * 0.7, h * 0.3);
    if (wrong >= 1) canvas.drawCircle(head, h * 0.1, figure);
    if (wrong >= 2) {
      canvas.drawLine(
        Offset(w * 0.7, h * 0.4),
        Offset(w * 0.7, h * 0.68),
        figure,
      );
    }
    if (wrong >= 3) {
      canvas.drawLine(
        Offset(w * 0.7, h * 0.46),
        Offset(w * 0.55, h * 0.58),
        figure,
      );
    }
    if (wrong >= 4) {
      canvas.drawLine(
        Offset(w * 0.7, h * 0.46),
        Offset(w * 0.85, h * 0.58),
        figure,
      );
    }
    if (wrong >= 5) {
      canvas.drawLine(
        Offset(w * 0.7, h * 0.68),
        Offset(w * 0.58, h * 0.9),
        figure,
      );
    }
    if (wrong >= 6) {
      canvas.drawLine(
        Offset(w * 0.7, h * 0.68),
        Offset(w * 0.82, h * 0.9),
        figure,
      );
    }
  }

  @override
  bool shouldRepaint(_GallowsPainter old) => old.wrong != wrong;
}
