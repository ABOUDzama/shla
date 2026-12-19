import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/player_names.dart';
import '../../services/resume_service.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/domino_tile.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import 'domino_logic.dart';

/// دومينو — double-six dominoes on one phone: one against one, or four
/// players in two teams of two (partners sit opposite).
class DominoGame extends StatefulWidget {
  const DominoGame({super.key, this.debugPlayers, this.debugSeed});

  /// Test hook: skip the intro and start straight into the game.
  final List<String>? debugPlayers;

  /// Test hook: fix the shuffle.
  final int? debugSeed;

  static const String gameTitle = 'دومينو';

  @override
  State<DominoGame> createState() => _DominoGameState();
}

class _DominoGameState extends State<DominoGame> {
  DominoEngine _game = DominoEngine();
  List<String> _players = const ['لاعب 1', 'لاعب 2'];
  bool _showIntro = true;

  /// True until the 2 / 4 player picker is answered.
  bool _picking = true;

  /// Four player mode: the hand is hidden until the phone has been passed to
  /// the seat whose turn it is.
  bool _covered = false;
  int _lastTurn = 1;

  /// Running team scores across rounds (four player mode).
  final List<int> _teamScore = [0, 0];
  bool _scored = false;
  DominoTile? _choosing;

  static const String _title = DominoGame.gameTitle;

  /// مفتاح الاستكمال — لازم يطابق اسم اللعبة في الريجستري.
  static const String _resumeKey = 'دومينو';

  @override
  void initState() {
    super.initState();
    final names = widget.debugPlayers;
    if (names != null && names.length >= 2) {
      _players = names;
      _showIntro = false;
      _picking = false;
      _game = DominoEngine(players: names.length >= 4 ? 4 : 2);
      _players = names.length >= 4 ? names.sublist(0, 4) : names.sublist(0, 2);
    } else {
      _players = [for (var i = 0; i < 4; i++) PlayerNames.name(i)];
    }
    _game.deal(seed: widget.debugSeed ?? 7);
    _covered = _game.players == 4 && !_picking;
    if (names == null) _restoreResume();
  }

  /// ماتش متوقف بيرجع زي ما كان بدل الإنترو واختيار اللاعبين.
  Future<void> _restoreResume() async {
    final saved = await ResumeService.instance.loadGame(_resumeKey);
    if (!mounted || saved == null) return;
    final engine = DominoEngine.fromJson(saved);
    if (engine == null || (engine.hands.every((h) => h.isEmpty))) {
      await ResumeService.instance.clear(_resumeKey);
      return;
    }
    setState(() {
      _game = engine;
      _players = [for (var i = 0; i < 4; i++) PlayerNames.name(i)];
      _picking = false;
      _showIntro = false;
      _choosing = null;
      // التليفون ممكن يكون في إيد حد تاني: بنخفي الورق لحد ما صاحب الدور
      // يدوس «أنا جاهز».
      _covered = !engine.isOver;
      _scored = engine.players == 4 && engine.isOver;
      _lastTurn = engine.turn;
    });
  }

  void _saveResume() {
    if (_game.isOver) {
      ResumeService.instance.clear(_resumeKey);
      return;
    }
    ResumeService.instance.save(_resumeKey, _game.toJson());
  }

  void _choose(int count) {
    setState(() {
      _game = DominoEngine(players: count)..deal(seed: widget.debugSeed ?? 7);
      _players = _players.sublist(0, count);
      _picking = false;
      _teamScore
        ..[0] = 0
        ..[1] = 0;
      _scored = false;
      _covered = count == 4;
      _lastTurn = 1;
    });
    ResumeService.instance.clear(_resumeKey);
  }

  /// After a move in four player mode, hide the hand until the next seat has
  /// the phone.
  void _afterMove() {
    // أي تغيير دور = فاصل «مرر الموبايل» قبل ما ورق اللاعب الجديد يبان،
    // في التلاتة والتلاتة اللي معاه (٢ لاعبين أو ٤).
    if (!_game.isOver && _game.turn != _lastTurn) {
      _covered = true;
    }
    _lastTurn = _game.turn;
    _saveResume();
    if (_game.isOver && !_scored && _game.players == 4) {
      final t = _game.winnerTeam;
      if (t != null) _teamScore[t] += _game.roundPoints;
      _scored = true;
    }
  }

  TextStyle _t(double size, {FontWeight w = FontWeight.w700, Color? color}) =>
      flatCairo(fontSize: size, fontWeight: w, color: color ?? FlatColors.ink);

  void _tapTile(DominoTile tile) {
    if (_game.isOver) return;
    final sides = _game.sidesFor(tile);
    if (sides.isEmpty) return;
    if (sides.length == 1) {
      _play(tile, sides.single);
    } else {
      setState(() => _choosing = tile);
    }
  }

  void _play(DominoTile tile, DominoSide side) {
    final before = _game.winner;
    if (!_game.play(tile, side)) {
      AudioService.playFailure();
      return;
    }
    AudioService.playClick();
    if (_game.winner != null && before == null) AudioService.playWinVoice();
    setState(() {
      _choosing = null;
      _afterMove();
    });
  }

  void _drawTile() {
    setState(() {
      _game.drawTile();
      AudioService.playClick();
    });
    _saveResume();
  }

  void _pass() {
    setState(() {
      _game.pass();
      _afterMove();
    });
  }

  void _restart() {
    setState(() {
      _game.deal(seed: widget.debugSeed ?? 7);
      _showIntro = false;
      _choosing = null;
      _scored = false;
      _lastTurn = 1;
      _covered = _game.players == 4;
    });
    ResumeService.instance.clear(_resumeKey);
  }

  @override
  Widget build(BuildContext context) {
    return OfflineGameScaffold(
      title: _title,
      backgroundColor: FlatColors.bg,
      body: _showIntro
          ? GameIntroWidget(
              icon: '🎲',
              title: _title,
              playersLabel: '٢ أو ٤ لاعبين على موبايل واحد',
              description:
                  '٢٨ حجر من ٠ لـ٦، كل واحد ٧ والباقي في المخزن؛ العب حجر طرفه بيطابق طرف السلسلة، ولو مفيش اسحب.\nاللي يخلص حجره الأول يكسب، ولو اتقفلت اللعبة اللي نقاطه أقل يكسب.\nفي ٤ لاعبين بتتلعب فريقين والزميل قدامك.',
              onStart: () => setState(() => _showIntro = false),
            )
          : _picking
          ? _picker()
          : _game.isOver
          ? _over()
          : _covered
          ? _handover()
          : _board(),
    );
  }

  Widget _scoreRow() {
    Widget team(int t) {
      final a = t == 0 ? 1 : 2;
      final color = t == 0 ? FlatColors.playerRed : FlatColors.playerBlue;
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'فريق ${t + 1}',
                      style: _t(12, w: FontWeight.w900, color: color),
                    ),
                    Text(
                      '${_players[a - 1]} و ${_players[a + 1]}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _t(11),
                    ),
                  ],
                ),
              ),
              Text(
                '${_teamScore[t]}',
                textDirection: TextDirection.ltr,
                style: _t(20, w: FontWeight.w900, color: color),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(children: [team(0), const SizedBox(width: 8), team(1)]),
    );
  }

  Widget _picker() {
    Widget option(String title, String sub, IconData icon, Color color, int n) {
      return GestureDetector(
        key: Key('domino_pick_$n'),
        onTap: () => _choose(n),
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(22),
            border: Border(
              bottom: BorderSide(
                color: HSLColor.fromColor(color)
                    .withLightness(
                      (HSLColor.fromColor(color).lightness - 0.18).clamp(
                        0.0,
                        1.0,
                      ),
                    )
                    .toColor(),
                width: 5,
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: Colors.white, size: 40),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: _t(22, w: FontWeight.w900, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(sub, style: _t(13, color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text('كام لاعب؟', style: _t(26, w: FontWeight.w900)),
            const SizedBox(height: 18),
            option(
              '٢ لاعبين',
              'واحد ضد واحد، ٧ أحجار ومخزن',
              Icons.person,
              const Color(0xFF35C99E),
              2,
            ),
            option(
              '٤ لاعبين',
              'فريقين، الزميل قدامك، من غير مخزن',
              Icons.groups_rounded,
              const Color(0xFF6C5CE7),
              4,
            ),
          ],
        ),
      ),
    );
  }

  /// اللعبة على تليفون واحد: الشاشة دي بتخفي الورق لحد ما صاحب الدور
  /// ياخد التليفون ويقول إنه جاهز.
  Widget _handover() {
    final seat = _game.turn;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _game.players == 4 ? _scoreRow() : _twoPlayerRow(),
            const SizedBox(height: 22),
            Icon(
              Icons.swap_horiz_rounded,
              size: 56,
              color: FlatColors.ink,
            ),
            const SizedBox(height: 10),
            Text(
              'ادّي الموبايل لـ ${_players[seat - 1]}',
              textAlign: TextAlign.center,
              style: _t(22, w: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              _game.players == 4
                  ? 'فريق ${_game.teamOf(seat) + 1}، الزميل ${_players[_game.partnerOf(seat) - 1]}'
                  : 'ورقك مستخبي لحد ما تدوس «أنا جاهز»',
              textAlign: TextAlign.center,
              style: _t(13, color: FlatColors.ink.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: 240,
              child: FilledButton(
                key: const Key('domino_ready'),
                onPressed: () => setState(() => _covered = false),
                child: Text('أنا جاهز', style: _t(16, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// في وضع اللاعبين: بدل صندوقين فرق، بنعرض اللاعبين وعدد أحجار كل واحد.
  Widget _twoPlayerRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var seat = 1; seat <= 2; seat++) ...<Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: seat == _game.turn
                  ? (seat == 1 ? FlatColors.playerRed : FlatColors.playerBlue)
                        .withValues(alpha: 0.14)
                  : FlatColors.tileWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: FlatColors.border, width: 1.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _players[seat - 1],
                  style: _t(13, w: FontWeight.w900),
                ),
                Text(
                  '${_game.handOf(seat).length} حجر',
                  style: _t(11, color: FlatColors.ink.withValues(alpha: 0.7)),
                ),
              ],
            ),
          ),
          if (seat == 1) const SizedBox(width: 10),
        ],
      ],
    );
  }

  Widget _endChip(String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFDCC29C), width: 1.5),
      ),
      child: Text(value, style: _t(12, w: FontWeight.w900)),
    );
  }

  Widget _board() {
    final hand = _game.handOf(_game.turn);
    final canPlay = _game.hasPlay(_game.turn);
    final chain = _game.chain;
    return Column(
      children: [
        const SizedBox(height: 4),
        if (_game.players == 4) ...[_scoreRow(), const SizedBox(height: 4)],
        // Every other hand is a row of face-down stones at the top of the
        // table; the stones are the count, so no counter text.
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            for (var seat = 1; seat <= _game.players; seat++)
              if (seat != _game.turn)
                DominoHiddenHand(
                  count: _game.handOf(seat).length,
                  name: _game.players == 4 ? _players[seat - 1] : null,
                  tileWidth: _game.players == 4 ? 15 : 20,
                ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'دور ${_players[_game.turn - 1]}',
          style: _t(15, w: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        // The board is the play area: it fills the room between the header and
        // the hand, and the chain is centred in it with tiles sized to span the
        // width. Long chains scroll inside the board.
        Expanded(
          child: Container(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFC98A5E), Color(0xFFB06C45)],
              ),
              borderRadius: BorderRadius.zero,
            ),
            child: Row(
              children: [
                // The boneyard sits at the side of the table, face down. It
                // lights up only when the player to move must draw.
                if (_game.stock.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Center(
                      child: DominoPile(
                        count: _game.stock.length,
                        active: !canPlay,
                        onTap: _drawTile,
                      ),
                    ),
                  ),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: chain.isEmpty
                            ? Center(
                                child: Text(
                                  'السلسلة فاضية، ابدأ بأي حجر',
                                  style: _t(
                                    13,
                                    // على خشب الطاولة الغامق، النص الغامق
                                    // الشفاف مش بيتقري.
                                    color: Colors.white.withValues(
                                      alpha: 0.92,
                                    ),
                                  ),
                                ),
                              )
                            : Center(
                                child: DominoChain(
                                  chain: chain,
                                  tileWidth: 88,
                                  onLeft: _choosing == null
                                      ? null
                                      : () =>
                                            _play(_choosing!, DominoSide.left),
                                  onRight: _choosing == null
                                      ? null
                                      : () =>
                                            _play(_choosing!, DominoSide.right),
                                ),
                              ),
                      ),
                      const SizedBox(height: 6),
                      // Open ends live on the board, next to the chain.
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'الأطراف',
                            style: _t(
                              11,
                              color: FlatColors.ink.withValues(alpha: 0.6),
                            ),
                          ),
                          const SizedBox(width: 6),
                          _endChip(chain.isEmpty ? '—' : '${_game.leftEnd}'),
                          const SizedBox(width: 4),
                          _endChip(chain.isEmpty ? '—' : '${_game.rightEnd}'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        // The hand sits directly under the board, inside the safe area.
        Padding(
          padding: EdgeInsets.fromLTRB(
            10,
            8,
            10,
            6 + MediaQuery.of(context).viewPadding.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'حجر ${_players[_game.turn - 1]}',
                style: _t(13, w: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              LayoutBuilder(
                builder: (context, c) {
                  final n = hand.length;
                  const spacing = 6.0;
                  // Shrink the tiles just enough that the whole hand fits with
                  // equal spacing and nothing is sliced at the screen edge.
                  final w = n == 0
                      ? 72.0
                      : ((c.maxWidth - spacing * (n - 1)) / n * 2)
                            .floorToDouble()
                            .clamp(56.0, 92.0);
                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final tile in hand)
                        GestureDetector(
                          onTap: () => _tapTile(tile),
                          child: DominoTileView(
                            tile: tile,
                            width: w,
                            height: w / 2,
                            vertical: true,
                            playable: _game.canPlay(tile),
                            selected:
                                _choosing != null &&
                                _choosing!.a == tile.a &&
                                _choosing!.b == tile.b,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        if (_choosing != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('ينزل فين؟', style: _t(13, w: FontWeight.w900)),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => _play(_choosing!, DominoSide.left),
                style: TextButton.styleFrom(backgroundColor: FlatColors.ink),
                child: Text('شمال', style: _t(13, color: Colors.white)),
              ),
              const SizedBox(width: 6),
              TextButton(
                onPressed: () => _play(_choosing!, DominoSide.right),
                style: TextButton.styleFrom(backgroundColor: FlatColors.ink),
                child: Text('يمين', style: _t(13, color: Colors.white)),
              ),
            ],
          )
        else if (!canPlay)
          Padding(
            padding: EdgeInsets.only(
              bottom: 8 + MediaQuery.of(context).viewPadding.bottom,
            ),
            child: _game.stock.isNotEmpty
                // Nothing to play but the pile still has stones: tap the pile.
                ? Text(
                    'دوس على الكومة اللي على الجنب',
                    style: _t(13, color: FlatColors.ink.withValues(alpha: 0.7)),
                  )
                : TextButton(
                    onPressed: _pass,
                    style: TextButton.styleFrom(
                      backgroundColor: FunkyColorsFor.domino,
                    ),
                    child: Text(
                      'مفيش حركة، عدّي الدور',
                      style: _t(13, color: Colors.white),
                    ),
                  ),
          )
        else
          const SizedBox(height: 8),
      ],
    );
  }

  Widget _over() {
    final w = _game.winner;
    final four = _game.players == 4;
    final teamNames = w == null
        ? ''
        : four
        ? '${_players[w - 1]} و ${_players[_game.partnerOf(w) - 1]}'
        : _players[w - 1];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (w == null)
              Text('تعادل!', style: _t(24, w: FontWeight.w900))
            else
              VictoryFriends(
                gameTitle: _title,
                winnerName: teamNames,
                winnerSeats: four ? [w - 1, _game.partnerOf(w) - 1] : [w - 1],
                playerCount: _players.length,
                roundId: 'domino-${_game.players}-$w-${_game.chain.length}',
                players: _players,
              ),
            const SizedBox(height: 10),
            Text(
              w == null
                  ? 'نفس النقاط في الإيد، الجولة تعادل'
                  : four
                  ? 'فريق ${_game.winnerTeam! + 1} كسب الجولة: $teamNames (+${_game.roundPoints} نقطة)'
                  : '${_players[w - 1]} خلّص حجره! (نقاط الخصم ${_game.pipsIn(w == 1 ? 2 : 1)})',
              textAlign: TextAlign.center,
              style: _t(14, color: FlatColors.ink.withValues(alpha: 0.7)),
            ),
            if (four) ...[const SizedBox(height: 10), _scoreRow()],
            const SizedBox(height: 20),
            SizedBox(
              width: 240,
              child: FilledButton(
                key: const Key('domino_again'),
                onPressed: _restart,
                child: Text('العبوا تاني', style: _t(16, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The app's domino accent, kept here so the screen has no theme import cycle.
class FunkyColorsFor {
  static const Color domino = Color(0xFF35C99E);
}
