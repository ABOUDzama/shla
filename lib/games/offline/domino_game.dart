import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/player_names.dart';
import '../../theme/flat_theme.dart';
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
  }

  /// After a move in four player mode, hide the hand until the next seat has
  /// the phone.
  void _afterMove() {
    if (_game.players == 4 && !_game.isOver && _game.turn != _lastTurn) {
      _covered = true;
    }
    _lastTurn = _game.turn;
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
    if (!_game.play(tile, side)) return;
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
  }

  @override
  Widget build(BuildContext context) {
    return OfflineGameScaffold(
      title: _title,
      backgroundColor: FlatColors.bg,
      body: _showIntro
          ? GameIntroWidget(
              icon: '🁣',
              title: _title,
              playersLabel: '٢ أو ٤ لاعبين على موبايل واحد',
              description:
                  '٢٨ حجر من ٠ لـ٦، كل واحد بياخد ٧ والباقي في المخزن. العب حجر طرفه بيطابق واحد من طرفي السلسلة. لو مفيش، اسحب من المخزن، ولو المخزن خلص عدّي الدور. اللي يخلص حجره الأول يكسب، ولو الاتنين اتقفلوا اللي نقاطه أقل يكسب. وفي أربعة لاعبين بتتلعب فريقين: الزميل قدامك، كل واحد ٧ أحجار من غير مخزن، ومعاك تعدّي لو مفيش حجر، ونقاط الفريق بتتجمع.',
              onStart: () => setState(() => _showIntro = false),
            )
          : _picking
              ? _picker()
              : _game.isOver
                  ? _over()
                  : (_game.players == 4 && _covered)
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
                    Text('فريق ${t + 1}',
                        style: _t(12, w: FontWeight.w900, color: color)),
                    Text('${_players[a - 1]} و ${_players[a + 1]}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _t(11)),
                  ],
                ),
              ),
              Text('${_teamScore[t]}',
                  textDirection: TextDirection.ltr,
                  style: _t(20, w: FontWeight.w900, color: color)),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [team(0), const SizedBox(width: 8), team(1)],
      ),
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
                            (HSLColor.fromColor(color).lightness - 0.18)
                                .clamp(0.0, 1.0))
                        .toColor(),
                    width: 5)),
          ),
          child: Row(
            children: [
              Icon(icon, color: Colors.white, size: 40),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: _t(22, w: FontWeight.w900, color: Colors.white)),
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
            option('٢ لاعبين', 'واحد ضد واحد، ٧ أحجار ومخزن', Icons.person,
                const Color(0xFF35C99E), 2),
            option('٤ لاعبين', 'فريقين، الزميل قدامك، من غير مخزن',
                Icons.groups_rounded, const Color(0xFF6C5CE7), 4),
          ],
        ),
      ),
    );
  }

  /// Four players share one phone: this screen hides the hand until the seat
  /// whose turn it is has the phone.
  Widget _handover() {
    final seat = _game.turn;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _scoreRow(),
            const SizedBox(height: 22),
            const Icon(Icons.swap_horiz_rounded, size: 56, color: FlatColors.ink),
            const SizedBox(height: 10),
            Text('ادّي الموبايل لـ ${_players[seat - 1]}',
                textAlign: TextAlign.center, style: _t(22, w: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(
                'فريق ${_game.teamOf(seat) + 1}، الزميل ${_players[_game.partnerOf(seat) - 1]}',
                style: _t(13, color: FlatColors.ink.withValues(alpha: 0.7))),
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

  Widget _chip(int player) {
    final active = _game.turn == player;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active ? FlatColors.tileWhite : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: active ? FlatColors.ink : FlatColors.border, width: 2),
      ),
      child: Text(
        '${_players[player - 1]} · ${_game.handOf(player).length}',
        style: _t(13, w: active ? FontWeight.w900 : FontWeight.w700),
      ),
    );
  }

  Widget _endChip(String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white,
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
        if (_game.players == 4) ...[
          _scoreRow(),
          const SizedBox(height: 4),
        ],
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            for (var seat = 1; seat <= _game.players; seat++) _chip(seat),
          ],
        ),
        const SizedBox(height: 4),
        Text('دور ${_players[_game.turn - 1]}', style: _t(15, w: FontWeight.w900)),
        const SizedBox(height: 8),
        // The board is the play area: it fills the room between the header and
        // the hand, and the chain is centred in it with tiles sized to span the
        // width. Long chains scroll inside the board.
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 10),
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFF6E7CF), Color(0xFFEAD5B4)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFDCC29C), width: 2),
            ),
            child: Column(
              children: [
                Expanded(
                  child: chain.isEmpty
                      ? Center(
                          child: Text('السلسلة فاضية، ابدأ بأي حجر',
                              style: _t(13,
                                  color: FlatColors.ink.withValues(alpha: 0.6))),
                        )
                      : LayoutBuilder(builder: (context, outer) {
                          return SingleChildScrollView(
                            child: ConstrainedBox(
                              constraints:
                                  BoxConstraints(minHeight: outer.maxHeight),
                              child: Center(
                                child: LayoutBuilder(builder: (context, c) {
                                  final n = chain.length;
                                  const spacing = 4.0;
                                  // Tiles sized so the chain spans the board
                                  // width instead of clustering in the middle.
                                  final usable = c.maxWidth;
                                  final w = ((usable - spacing * (n - 1)) / n)
                                      .clamp(52.0, 168.0);
                                  return Wrap(
                                    spacing: spacing,
                                    runSpacing: spacing,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      for (var i = 0; i < n; i++)
                                        _DominoTileView(
                                          tile: chain[i],
                                          end: i == 0 || i == n - 1,
                                          width: w,
                                          height: w / 2,
                                        ),
                                    ],
                                  );
                                }),
                              ),
                            ),
                          );
                        }),
                ),
                const SizedBox(height: 6),
                // Open ends live on the board, next to the chain.
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('الأطراف',
                        style: _t(11,
                            color: FlatColors.ink.withValues(alpha: 0.6))),
                    const SizedBox(width: 6),
                    _endChip(chain.isEmpty ? '—' : '${_game.leftEnd}'),
                    const SizedBox(width: 4),
                    _endChip(chain.isEmpty ? '—' : '${_game.rightEnd}'),
                  ],
                ),
              ],
            ),
          ),
        ),
        // The hand sits directly under the board, inside the safe area.
        Padding(
          padding: EdgeInsets.fromLTRB(
              10, 8, 10, 6 + MediaQuery.of(context).viewPadding.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('حجر ${_players[_game.turn - 1]}',
                  style: _t(13, w: FontWeight.w900)),
              const SizedBox(height: 6),
              LayoutBuilder(builder: (context, c) {
                final n = hand.length;
                const spacing = 6.0;
                // Shrink the tiles just enough that the whole hand fits with
                // equal spacing and nothing is sliced at the screen edge.
                final w = n == 0
                    ? 58.0
                    : ((c.maxWidth - spacing * (n - 1)) / n)
                        .floorToDouble()
                        .clamp(34.0, 58.0);
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final tile in hand)
                      GestureDetector(
                        onTap: () => _tapTile(tile),
                        child: _DominoTileView(
                          tile: tile,
                          width: w,
                          height: w / 2,
                          playable: _game.canPlay(tile),
                          selected: _choosing != null &&
                              _choosing!.a == tile.a &&
                              _choosing!.b == tile.b,
                        ),
                      ),
                  ],
                );
              }),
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
                bottom: 8 + MediaQuery.of(context).viewPadding.bottom),
            child: _game.stock.isNotEmpty
                ? TextButton(
                    onPressed: _drawTile,
                    style: TextButton.styleFrom(
                        backgroundColor: FunkyColorsFor.domino),
                    child: Text('اسحب من المخزن (${_game.stock.length})',
                        style: _t(13, color: Colors.white)),
                  )
                : TextButton(
                    onPressed: _pass,
                    style: TextButton.styleFrom(
                        backgroundColor: FunkyColorsFor.domino),
                    child: Text('مفيش حركة، عدّي الدور',
                        style: _t(13, color: Colors.white)),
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
            if (four) ...[
              const SizedBox(height: 10),
              _scoreRow(),
            ],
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

class _DominoTileView extends StatelessWidget {
  const _DominoTileView({
    required this.tile,
    this.width = 62,
    this.height = 31,
    this.playable = false,
    this.selected = false,
    this.end = false,
  });

  final DominoTile tile;
  final double width;
  final double height;
  final bool playable;
  final bool selected;
  final bool end;

  @override
  Widget build(BuildContext context) {
    final border = selected
        ? const Color(0xFFFFC233)
        : end
            ? const Color(0xFF35C99E)
            : playable
                ? FlatColors.ink
                : const Color(0xFFB9A184);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        // Every tile is white with a visible outline: a tile that can't be
        // played used to be cream-on-cream and read as a sliced tile.
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
            color: border, width: selected || end ? 2.5 : 1.8),
      ),
      child: Row(
        children: [
          Expanded(
            child: CustomPaint(
              painter: _PipsPainter(tile.a),
              child: const SizedBox.expand(),
            ),
          ),
          Container(width: 1.2, color: FlatColors.ink.withValues(alpha: 0.35)),
          Expanded(
            child: CustomPaint(
              painter: _PipsPainter(tile.b),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}

class _PipsPainter extends CustomPainter {
  _PipsPainter(this.value);

  final int value;

  @override
  void paint(Canvas canvas, Size size) {
    if (value == 0) return;
    final r = size.shortestSide * 0.09;
    final paint = Paint()..color = FlatColors.ink;
    final xs = [size.width * 0.28, size.width * 0.5, size.width * 0.72];
    final ys = [size.height * 0.26, size.height * 0.5, size.height * 0.74];
    final positions = <(int, int)>[];
    switch (value) {
      case 1:
        positions.add((1, 1));
      case 2:
        positions.addAll([(0, 0), (2, 2)]);
      case 3:
        positions.addAll([(0, 0), (1, 1), (2, 2)]);
      case 4:
        positions.addAll([(0, 0), (2, 0), (0, 2), (2, 2)]);
      case 5:
        positions.addAll([(0, 0), (2, 0), (1, 1), (0, 2), (2, 2)]);
      case 6:
        positions.addAll(
            [(0, 0), (2, 0), (0, 1), (2, 1), (0, 2), (2, 2)]);
    }
    for (final (xi, yi) in positions) {
      canvas.drawCircle(Offset(xs[xi], ys[yi]), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PipsPainter old) => old.value != value;
}
