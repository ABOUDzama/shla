import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import '../../services/player_names.dart';
import '../../services/results_service.dart';
import '../../services/resume_service.dart';
import '../../services/arcade_juice.dart';
import 'ludo_logic.dart';

/// لودو الشلة: classic Ludo for 2-4 seats on one phone. Original flat board
/// drawn in the app's cream/bright style; bots fill the empty seats.
class LudoGameScreen extends StatefulWidget {
  const LudoGameScreen({super.key, this.randomSeed});

  /// Fixed RNG seed for deterministic tests; null uses a live random source.
  final int? randomSeed;

  @override
  State<LudoGameScreen> createState() => _LudoGameScreenState();
}

enum _LudoPhase { pickPlayers, pickBots, playing, over }

class _LudoGameScreenState extends State<LudoGameScreen> {
  static const _emojiFallback = ['Noto Color Emoji'];

  bool _showIntro = true;
  _LudoPhase _phase = _LudoPhase.pickPlayers;
  late LudoGame _game;
  Timer? _botTimer;
  Timer? _rollBeat;
  int _humans = 2;
  String _roundId = '';
  bool _practice = false;

  /// Seat -> rolled value kept visible on that seat's die after the turn
  /// auto-passed (no legal move, or a third six). Without this the die
  /// never shows what was rolled and a tap looks dead.
  final Map<int, int> _shownRoll = {};

  /// One-shot notice for the current roll ('رمى 6 ويلعب تاني!' وغيرها).
  String _notice = '';

  /// Classic Ludo palette: red top-left, green top-right, yellow
  /// bottom-right, blue bottom-left (reference board colors, drawn as
  /// original flat art).
  static const List<Color> _colors = [
    Color(0xFFEF3437),
    Color(0xFF18A957),
    Color(0xFFF7C500),
    Color(0xFF1B96D3),
  ];

  String _seatLabel(int seat) =>
      _game.isBot(seat) ? 'بوت ${seat + 1}' : PlayerNames.name(seat);

  static const List<(int, int)> _path = LudoGeometry.path;
  static const List<List<(int, int)>> _homeCol = LudoGeometry.homeCol;
  static const List<(int, int)> _homeEnd = LudoGeometry.homeEnd;
  static const List<List<(int, int)>> _yardSpots = LudoGeometry.yardSpots;

  @visibleForTesting
  LudoGame get debugGame => _game;

  /// مفتاح الاستكمال — لازم يطابق اسم اللعبة في الريجستري.
  static const String _resumeKey = 'لودو';

  @override
  void initState() {
    super.initState();
    _restoreResume();
  }

  /// ماتش متوقف بيرجع على طول بدل شاشة اختيار اللاعبين.
  Future<void> _restoreResume() async {
    final saved = await ResumeService.instance.loadGame(_resumeKey);
    if (!mounted || saved == null) return;
    final raw = saved['g'];
    final game = raw is Map<String, dynamic> ? LudoGame.fromJson(raw) : null;
    if (game == null || game.isOver) {
      await ResumeService.instance.clear(_resumeKey);
      return;
    }
    setState(() {
      _game = game;
      _humans = (saved['h'] as int?) ?? game.playerCount;
      _practice = (saved['pr'] as bool?) ?? false;
      _phase = _LudoPhase.playing;
      _showIntro = false;
      _notice = '';
      _shownRoll.clear();
      _roundId = ResultsService.newRoundId();
    });
    _maybeBotTurn();
  }

  /// حفظ الماتش بعد كل رمية/نقلة، ومسحه أول ما يخلص.
  void _saveResume() {
    if (_game.isOver) {
      ResumeService.instance.clear(_resumeKey);
      return;
    }
    ResumeService.instance.save(_resumeKey, <String, dynamic>{
      'g': _game.toJson(),
      'h': _humans,
      'pr': _practice,
    });
  }

  @override
  void dispose() {
    _botTimer?.cancel();
    _rollBeat?.cancel();
    super.dispose();
  }

  void _juiceEnd() {
    final w = _game.winner;
    if (w == null) return;
    (w < _humans) ? ArcadeJuice.win() : ArcadeJuice.lose();
  }

  void _startGame(int humans, bool withBots) {
    ArcadeJuice.tap();
    _roundId = ResultsService.newRoundId();
    _botTimer?.cancel();
    _humans = humans;
    _practice = humans == 1 && !withBots;
    final seats = _practice ? 2 : (withBots ? 4 : humans);
    final bots = <int>{
      for (var i = humans; i < seats && (withBots || _practice); i++) i,
    };
    setState(() {
      _game = LudoGame(
        playerCount: seats,
        botSeats: bots,
        random: widget.randomSeed != null ? Random(widget.randomSeed!) : null,
      );
      _notice = '';
      _shownRoll.clear();
      _phase = _LudoPhase.playing;
    });
    ResumeService.instance.clear(_resumeKey);
    _maybeBotTurn();
  }

  bool get _currentIsBot =>
      _phase == _LudoPhase.playing && _game.isBot(_game.currentPlayer);

  void _maybeBotTurn() {
    _botTimer?.cancel();
    if (_phase != _LudoPhase.playing || !_currentIsBot || _game.isOver) return;
    _botTimer = Timer(const Duration(milliseconds: 650), _botStep);
  }

  void _botStep() {
    if (!mounted || _phase != _LudoPhase.playing) return;
    final seat = _game.currentPlayer;
    final finishedBefore = _finishedCount(seat);
    final oppYardBefore = _oppYardCount(seat);
    setState(() {
      if (_game.dice == null) {
        final thirdSix = _game.consecutiveSixes >= 2;
        final value = _game.rollDice();
        _notice = _rollNotice(value, thirdSix: thirdSix && value == 6);
        if (_game.dice == null) {
          // No move (or a third six): show the rolled face, then hand over.
          _shownRoll[seat] = value;
          _botTimer = Timer(const Duration(milliseconds: 900), () {
            if (!mounted) return;
            setState(() {
              _shownRoll.remove(seat);
              _notice = '';
            });
            _maybeBotTurn();
          });
          return;
        }
      } else {
        final move = _game.chooseBotMove();
        _game.moveToken(move);
        _notice = '';
      }
      _afterTurnStep();
    });
    // Bot capture / token home: same score cue as a human move.
    if (!_game.isOver &&
        (_finishedCount(seat) > finishedBefore ||
            _oppYardCount(seat) > oppYardBefore)) {
      ArcadeJuice.score();
    }
  }

  String _rollNotice(int value, {required bool thirdSix}) {
    if (thirdSix) return 'ثلاث ستات! الدور راح 😅';
    if (_game.dice == null) return 'مفيش حركة — الدور للي بعده';
    return value == 6 ? '٦! رمية كمان 🎲' : '';
  }

  void _afterTurnStep() {
    if (_game.isOver) {
      _botTimer?.cancel();
      _phase = _LudoPhase.over;
      ResumeService.instance.clear(_resumeKey);
      _juiceEnd();
      return;
    }
    _saveResume();
    _maybeBotTurn();
  }

  void _humanRoll() {
    if (_currentIsBot || _game.dice != null || _game.isOver) return;
    ArcadeJuice.tap();
    final seat = _game.currentPlayer;
    setState(() {
      final thirdSix = _game.consecutiveSixes >= 2;
      final value = _game.rollDice();
      _notice = _rollNotice(value, thirdSix: thirdSix && value == 6);
      if (_game.dice == null) {
        // Turn auto-passed (no legal move, or a third six): keep the rolled
        // face on the die for a beat so the tap never looks dead, then
        // move on.
        _shownRoll[seat] = value;
        final noticeSet = _notice;
        _rollBeat?.cancel();
        _rollBeat = Timer(const Duration(milliseconds: 1100), () {
          if (!mounted) return;
          setState(() {
            _shownRoll.remove(seat);
            if (_notice == noticeSet) _notice = '';
            _afterTurnStep();
          });
        });
      }
    });
    _saveResume();
  }

  void _humanMove(int tokenIndex) {
    if (_currentIsBot || _game.dice == null || _game.isOver) return;
    if (!_game.legalMoves().contains(tokenIndex)) return;
    final seat = _game.currentPlayer;
    final finishedBefore = _finishedCount(seat);
    final oppYardBefore = _oppYardCount(seat);
    setState(() {
      _game.moveToken(tokenIndex);
      _notice = '';
      _afterTurnStep();
    });
    // Capture or a token reaching home: a score cue (tap would be cut by
    // it on the shared player, so pick one sound). The win jingle covers
    // the match-winning move instead.
    if (!_game.isOver &&
        (_finishedCount(seat) > finishedBefore ||
            _oppYardCount(seat) > oppYardBefore)) {
      ArcadeJuice.score();
    } else {
      ArcadeJuice.tap();
    }
  }

  /// Finished tokens of [seat] (for the capture/home score cue).
  int _finishedCount(int seat) =>
      _game.tokens[seat].where((t) => t == LudoGame.finished).length;

  /// Opponent tokens sitting in their yard (rises when one is captured).
  int _oppYardCount(int seat) {
    var n = 0;
    for (var p = 0; p < _game.playerCount; p++) {
      if (p == seat) continue;
      n += _game.tokens[p].where((t) => t == LudoGame.yard).length;
    }
    return n;
  }

  TextStyle _t(
    double size, {
    Color? color,
    FontWeight w = FontWeight.w800,
    double? h,
  }) => flatCairo(
    fontSize: size,
    fontWeight: w,
    color: color ?? FlatColors.ink,
  ).copyWith(fontFamilyFallback: _emojiFallback, height: h);

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'لودو الشلة',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          icon: '🎲',
          title: 'لودو الشلة',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'لودو كلاسيك: رمي ٦ عشان تطلع من البيت، كُل اللي يقابلك يرجعه، ولازم الرقم بالظبط عشان تدخل البيت — وثلاث ستات ورا بعض تضيّع الدور. أول واحد يدخل أحجاره الأربعة البيت يكسب!',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    switch (_phase) {
      case _LudoPhase.pickPlayers:
        return OfflineGameScaffold(
          title: 'لودو الشلة',
          backgroundColor: FlatColors.bg,
          body: _pickPlayers(),
        );
      case _LudoPhase.pickBots:
        return OfflineGameScaffold(
          title: 'لودو الشلة',
          backgroundColor: FlatColors.bg,
          body: _pickBots(),
        );
      case _LudoPhase.playing:
        return OfflineGameScaffold(
          title: 'لودو الشلة',
          backgroundColor: FlatColors.bg,
          body: _playing(),
        );
      case _LudoPhase.over:
        return OfflineGameScaffold(
          title: 'لودو الشلة',
          backgroundColor: FlatColors.bg,
          body: _over(),
        );
    }
  }

  Widget _pickPlayers() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('كام لاعب؟ 🎲', style: _t(22, w: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(
            'كل واحد ليه 4 أحجار — الأول يوصّلهم البيت',
            style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
          ),
          const SizedBox(height: 20),
          for (final n in [1, 2, 3, 4])
            _bigChoice(n == 1 ? 'لاعب واحد' : '$n لاعبين', () {
              if (n == 4) {
                _startGame(4, false);
              } else {
                setState(() {
                  _humans = n;
                  _phase = _LudoPhase.pickBots;
                });
              }
            }),
        ],
      ),
    );
  }

  Widget _pickBots() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('البوتات تكمل المقاعد؟ 🤖', style: _t(20, w: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(
            _humans == 1
                ? 'لوحدك: تمرين ضد بوت واحد، من غير نتيجة'
                : 'الأماكن الفاضية تتملى بوتات',
            style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          _bigChoice('اه 🤖', () => _startGame(_humans, true)),
          _bigChoice('لا', () => _startGame(_humans, false)),
        ],
      ),
    );
  }

  Widget _bigChoice(String label, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: SizedBox(
      width: 220,
      child: FilledButton(
        onPressed: onTap,
        child: Text(label, style: _t(18, color: Colors.white)),
      ),
    ),
  );

  // ---------------------------------------------------------------- game ---

  Widget _playing() {
    final current = _game.currentPlayer;
    final legal = _game.legalMoves();
    return Column(
      children: [
        _turnBar(current),
        const SizedBox(height: 6),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Board centered with the dice OUTSIDE the square, one die at
              // each seat's corner (Ludo King reference layout).
              // Board as large as possible: dice shrink a touch and
              // straddle the board corners (still outside the square).
              final side = min(constraints.maxWidth, constraints.maxHeight);
              final dieSize = side * 0.12;
              final boardSide = side - dieSize * 1.05;
              final boardLeft = (constraints.maxWidth - boardSide) / 2;
              final boardTop = (constraints.maxHeight - boardSide) / 2;
              return Stack(
                children: [
                  Positioned(
                    left: boardLeft,
                    top: boardTop,
                    width: boardSide,
                    height: boardSide,
                    child: Container(
                      decoration: BoxDecoration(
                        color: FlatColors.tileWhite,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: FlatColors.border, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: FlatColors.ink.withValues(alpha: 0.06),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: LayoutBuilder(
                          builder: (context, bc) {
                            final cell = bc.maxWidth / 15;
                            return Stack(
                              children: [
                                ..._boardCells(cell),
                                ..._tokens(cell, legal),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  ..._cornerDice(
                    constraints.maxWidth,
                    constraints.maxHeight,
                    boardLeft,
                    boardTop,
                    boardSide,
                    dieSize,
                  ),
                ],
              );
            },
          ),
        ),
        if (_notice.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              _notice,
              style: _t(13, w: FontWeight.w900, color: _colors[current]),
              textDirection: TextDirection.rtl,
            ),
          ),
        if (!_currentIsBot && _game.dice != null && legal.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'دوس على حجر يتحرك 🎯',
              style: _t(13, w: FontWeight.w900, color: _colors[current]),
              textDirection: TextDirection.rtl,
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  /// One die per seat, OUTSIDE the board square at that seat's corner
  /// (reference Ludo layout). The active seat's die is full-size and
  /// colored; tapping it rolls (humans only). Bots' dice show their rolled
  /// pips while they play.
  List<Widget> _cornerDice(
    double maxW,
    double maxH,
    double boardLeft,
    double boardTop,
    double boardSide,
    double dieSize,
  ) {
    // Corner anchors: p0 top-left, p1 top-right, p2 bottom-right, p3
    // bottom-left; pushed diagonally outward from the board corners.
    final anchors = [
      (boardLeft - dieSize * 0.48, boardTop - dieSize * 0.48),
      (boardLeft + boardSide + dieSize * 0.48, boardTop - dieSize * 0.48),
      (
        boardLeft + boardSide + dieSize * 0.48,
        boardTop + boardSide + dieSize * 0.48,
      ),
      (boardLeft - dieSize * 0.48, boardTop + boardSide + dieSize * 0.48),
    ];
    final widgets = <Widget>[];
    for (var p = 0; p < _game.playerCount; p++) {
      final showing = _shownRoll.containsKey(p);
      final active = p == _game.currentPlayer && !_game.isOver;
      final rolled = _game.dice != null && active ? _game.dice : _shownRoll[p];
      final lit = active || showing;
      final isBot = _game.isBot(p);
      final size = dieSize;
      final cx = anchors[p].$1.clamp(4.0 + size / 2, maxW - 4.0 - size / 2);
      final cy = anchors[p].$2.clamp(4.0 + size / 2, maxH - 4.0 - size / 2);
      widgets.add(
        Positioned(
          left: cx - size / 2,
          top: cy - size / 2,
          width: size,
          height: size,
          child: GestureDetector(
            key: ValueKey('die_$p'),
            onTap: (active && !isBot && _game.dice == null) ? _humanRoll : null,
            child: AnimatedScale(
              duration: const Duration(milliseconds: 200),
              scale: lit ? 1.0 : 0.85,
              child: Opacity(
                opacity: lit ? 1 : 0.55,
                child: Container(
                  decoration: BoxDecoration(
                    color: rolled != null ? _colors[p] : Colors.white,
                    borderRadius: BorderRadius.circular(size * 0.22),
                    border: Border.all(
                      color: lit ? _colors[p] : FlatColors.border,
                      width: lit ? 3 : 2,
                    ),
                    boxShadow: lit
                        ? [
                            BoxShadow(
                              color: _colors[p].withValues(alpha: 0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: rolled != null
                        ? LudoDiceFace(value: rolled, color: Colors.white)
                        : isBot
                        ? Text(
                            '🤖',
                            style: TextStyle(
                              fontSize: size * 0.34,
                              fontFamilyFallback: _emojiFallback,
                            ),
                          )
                        : Icon(
                            Icons.casino_rounded,
                            color: active ? _colors[p] : FlatColors.border,
                            size: size * 0.5,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return widgets;
  }

  Widget _turnBar(int current) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _colors[current].withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _colors[current], width: 2),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, color: _colors[current], size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'دور ${_seatLabel(current)}${_game.isBot(current) ? ' 🤖' : ''}',
              style: _t(14, w: FontWeight.w900, color: _colors[current]),
              textDirection: TextDirection.rtl,
            ),
          ),
          for (var p = 0; p < _game.playerCount; p++) ...[
            if (p > 0)
              Text(
                '·',
                style: _t(
                  12,
                  w: FontWeight.w900,
                  color: FlatColors.ink.withValues(alpha: 0.3),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '${_game.tokens[p].where((t) => t == LudoGame.finished).length}/4',
                textDirection: TextDirection.ltr,
                style: _t(
                  12,
                  w: FontWeight.w900,
                  color: p < _humans
                      ? _colors[p]
                      : FlatColors.ink.withValues(alpha: 0.5),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------- board -----

  int? _yardOf(int row, int col) {
    const yardRows = [(0, 5), (0, 5), (9, 14), (9, 14)];
    const yardCols = [(0, 5), (9, 14), (9, 14), (0, 5)];
    for (var p = 0; p < 4; p++) {
      if (row >= yardRows[p].$1 &&
          row <= yardRows[p].$2 &&
          col >= yardCols[p].$1 &&
          col <= yardCols[p].$2) {
        return p;
      }
    }
    return null;
  }

  int? _startOwner(int row, int col) {
    for (var p = 0; p < 4; p++) {
      if (_path[(p * 13) % 52] == (row, col)) return p;
    }
    return null;
  }

  Color _cellColor(int row, int col) {
    // Home columns and ends: fully colored, like the reference board.
    for (var p = 0; p < 4; p++) {
      if (_homeCol[p].contains((row, col))) return _colors[p];
      if (_homeEnd[p] == (row, col)) return _colors[p];
    }
    // Player start squares: fully colored.
    final start = _startOwner(row, col);
    if (start != null) return _colors[start];
    return Colors.white;
  }

  List<Widget> _boardCells(double cell) {
    final cells = <Widget>[];
    for (var row = 0; row < 15; row++) {
      for (var col = 0; col < 15; col++) {
        if (_yardOf(row, col) != null) continue; // yards drawn as overlays
        final onTrack = _path.contains((row, col));
        final isHomeCol = _homeCol.any((c) => c.contains((row, col)));
        if (!onTrack && !isHomeCol) continue; // center drawn as overlay
        final trackIndex = onTrack ? _path.indexOf((row, col)) : -1;
        final start = _startOwner(row, col);
        final safe =
            onTrack && start == null && LudoGame.isSafeSquare(trackIndex);
        cells.add(
          Positioned(
            left: col * cell,
            top: row * cell,
            width: cell,
            height: cell,
            child: Container(
              decoration: BoxDecoration(
                color: _cellColor(row, col),
                border: Border.all(color: FlatColors.border, width: 0.6),
              ),
              child: safe
                  ? Center(
                      child: Text(
                        '⭐',
                        style: TextStyle(
                          fontSize: cell * 0.42,
                          fontFamilyFallback: _emojiFallback,
                        ),
                      ),
                    )
                  : start != null
                  ? Center(
                      child: Transform.rotate(
                        angle: [pi / 2, pi, -pi / 2, 0.0][start],
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          color: Colors.white,
                          size: cell * 0.5,
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        );
      }
    }
    // Yard overlays: saturated color block, white rounded inner square and
    // the four token pads (reference Ludo layout, original art).
    const yardOrigins = [(0, 0), (0, 9), (9, 9), (9, 0)];
    for (var pl = 0; pl < 4; pl++) {
      final (r0, c0) = yardOrigins[pl];
      cells.add(
        Positioned(
          left: c0 * cell,
          top: r0 * cell,
          width: cell * 6,
          height: cell * 6,
          child: Container(color: _colors[pl]),
        ),
      );
      cells.add(
        Positioned(
          left: (c0 + 1) * cell,
          top: (r0 + 1) * cell,
          width: cell * 4,
          height: cell * 4,
          child: Container(
            decoration: BoxDecoration(
              color: FlatColors.tileWhite,
              borderRadius: BorderRadius.circular(cell * 0.45),
            ),
          ),
        ),
      );
      // Seat name in white on the yard's outer edge (reference layout);
      // only for seats actually in this game.
      if (pl < _game.playerCount)
        cells.add(
          Positioned(
            left: c0 * cell,
            top: (pl <= 1 ? r0 + 0.08 : r0 + 5.05) * cell,
            width: cell * 6,
            height: cell * 0.9,
            child: Center(
              child: Text(
                _seatLabel(pl),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                style:
                    flatCairo(
                      fontSize: cell * 0.52,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ).copyWith(
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 3,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
              ),
            ),
          ),
        );
      for (final (sr, sc) in _yardSpots[pl]) {
        cells.add(
          Positioned(
            left: (sc + 0.12) * cell,
            top: (sr + 0.12) * cell,
            width: cell * 0.76,
            height: cell * 0.76,
            child: Container(
              decoration: BoxDecoration(
                color: _colors[pl].withValues(alpha: 0.22),
                shape: BoxShape.circle,
                border: Border.all(color: _colors[pl], width: 2),
              ),
            ),
          ),
        );
      }
    }
    // Center home: four colored triangles meeting in the middle (one per
    // player, pointing at their home column).
    cells.add(
      Positioned(
        left: 6 * cell,
        top: 6 * cell,
        width: cell * 3,
        height: cell * 3,
        child: CustomPaint(painter: LudoCenterPainter(_colors)),
      ),
    );
    return cells;
  }

  List<Widget> _tokens(double cell, List<int> legal) {
    final widgets = <Widget>[];
    // Group tokens occupying the same board cell so they fan out.
    final placed = <(int, int), int>{};
    for (var p = 0; p < _game.playerCount; p++) {
      for (var t = 0; t < 4; t++) {
        final steps = _game.tokens[p][t];
        final (int, int) spot;
        if (steps == LudoGame.yard) {
          spot = _yardSpots[p][t];
        } else if (steps >= 51) {
          // Steps 51..55 are the home column; step 56 is the center home
          // cell (57 = finished). HomeCol holds only 5 cells, so indexing
          // it with 56 used to throw a RangeError mid-game.
          spot = steps >= 56 ? _homeEnd[p] : _homeCol[p][steps - 51];
        } else {
          spot = _path[LudoGame.absoluteSquare(p, steps)!];
        }
        // Yard pads hold one token each: center it on the pad. Track cells
        // can stack, so fan those into the cell corners.
        final inYard = steps == LudoGame.yard;
        final index = inYard ? -1 : (placed[spot] ?? 0);
        if (!inYard) placed[spot] = index + 1;
        final isMovable =
            p == _game.currentPlayer && legal.contains(t) && !_currentIsBot;
        widgets.add(
          _tokenWidget(
            cell,
            spot,
            index,
            _colors[p],
            isMovable,
            () => _humanMove(t),
          ),
        );
      }
    }
    return widgets;
  }

  Widget _tokenWidget(
    double cell,
    (int, int) spot,
    int stackIndex,
    Color color,
    bool isMovable,
    VoidCallback onTap,
  ) {
    // Fan stacked tokens into the cell's corners.
    final offsets = [
      const Offset(0.28, 0.28),
      const Offset(0.72, 0.28),
      const Offset(0.28, 0.72),
      const Offset(0.72, 0.72),
    ];
    final o = stackIndex < 0 ? const Offset(0.5, 0.5) : offsets[stackIndex % 4];
    final size = cell * 0.66;
    return Positioned(
      left: (spot.$2 + o.dx) * cell - size / 2,
      top: (spot.$1 + o.dy) * cell - size / 2,
      width: size,
      height: size,
      child: GestureDetector(
        onTap: isMovable ? onTap : null,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 180),
          scale: isMovable ? 1.18 : 1.0,
          child: Container(
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: isMovable ? FlatColors.ink : Colors.white,
                width: isMovable ? 3 : 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.5),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Container(
                width: size * 0.34,
                height: size * 0.34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------- over -----

  Widget _over() {
    final w = _game.winner;
    // Defensive: _over() is only reached after isOver, but never crash on
    // a null winner — show a draw instead of force-unwrapping.
    if (w == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'تعادل!',
              style: _t(24, w: FontWeight.w900),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 20),
            _bigChoice(
              'العبوا تاني',
              () => setState(() {
                _phase = _LudoPhase.pickPlayers;
                _showIntro = false;
              }),
            ),
          ],
        ),
      );
    }
    final humanWin = w < _humans;
    if (!_practice && humanWin) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            VictoryFriends(
              gameTitle: 'لودو الشلة',
              winnerName: '${PlayerNames.name(w)}',
              winnerSeats: [w],
              playerCount: _game.playerCount,
              roundId: _roundId,
              players: [for (var i = 0; i < _humans; i++) PlayerNames.name(i)],
            ),
            const SizedBox(height: 20),
            _bigChoice(
              'العبوا تاني',
              () => setState(() {
                _phase = _LudoPhase.pickPlayers;
                _showIntro = false;
              }),
            ),
          ],
        ),
      );
    }
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _practice
              ? Text(
                  'تمرين خلص! 💪',
                  style: _t(24, w: FontWeight.w900),
                  textDirection: TextDirection.rtl,
                )
              : BotsWinLabel(
                  gameTitle: 'لودو الشلة',
                  style: _t(24, w: FontWeight.w900),
                  roundId: _roundId,
                  players: [
                    for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                  ],
                ),
          const SizedBox(height: 8),
          Text(
            _practice
                ? (w < _humans
                      ? 'وصّلت أحجارك الأربعة البيت — جاهز للشلة؟'
                      : 'البوت وصّل أحجاره الأول — جرّب تاني!')
                : 'بوت ${w + 1} دخل أحجاره الأول',
            style: _t(13, color: FlatColors.ink.withValues(alpha: 0.6)),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 20),
          _bigChoice(
            'العبوا تاني',
            () => setState(() {
              _phase = _LudoPhase.pickPlayers;
            }),
          ),
        ],
      ),
    );
  }
}

class LudoDiceFace extends StatelessWidget {
  const LudoDiceFace({required this.value, required this.color});

  final int value;
  final Color color;

  static const Map<int, List<int>> _pips = {
    1: [4],
    2: [0, 8],
    3: [0, 4, 8],
    4: [0, 2, 6, 8],
    5: [0, 2, 4, 6, 8],
    6: [0, 2, 3, 5, 6, 8],
  };

  @override
  Widget build(BuildContext context) {
    final lit = _pips[value]!;
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (var r = 0; r < 3; r++)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var c = 0; c < 3; c++)
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: lit.contains(r * 3 + c)
                                ? color
                                : Colors.transparent,
                          ),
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
}

/// The four colored home triangles at the board center (left = player 0,
/// top = player 1, right = player 2, bottom = player 3), matching the home
/// column that meets each one. Original flat art of the classic layout.
class LudoCenterPainter extends CustomPainter {
  const LudoCenterPainter(this.colors);

  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final paint = Paint()..style = PaintingStyle.fill;
    final tris = [
      // left triangle (player 0)
      [Offset(0, 0), Offset(0, h), center],
      // top triangle (player 1)
      [Offset(0, 0), Offset(w, 0), center],
      // right triangle (player 2)
      [Offset(w, 0), Offset(w, h), center],
      // bottom triangle (player 3)
      [Offset(0, h), Offset(w, h), center],
    ];
    for (var i = 0; i < 4; i++) {
      paint.color = colors[i];
      final path = Path()
        ..moveTo(tris[i][0].dx, tris[i][0].dy)
        ..lineTo(tris[i][1].dx, tris[i][1].dy)
        ..lineTo(tris[i][2].dx, tris[i][2].dy)
        ..close();
      canvas.drawPath(path, paint);
    }
    // Thin white separators between the triangles.
    final line = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset.zero, Offset(w, h), line);
    canvas.drawLine(Offset(0, h), Offset(w, 0), line);
  }

  @override
  bool shouldRepaint(LudoCenterPainter oldDelegate) => false;
}
