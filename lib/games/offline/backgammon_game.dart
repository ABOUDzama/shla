import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/player_names.dart';
import '../../theme/flat_theme.dart';
import '../../widgets/game_intro_widget.dart';
import '../../widgets/game_table_surface.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import 'backgammon_logic.dart';

/// Geometry shared by the painter and the tap handling.
class BgGeometry {
  BgGeometry(this.size) {
    barWidth = size.width * 0.07;
    half = (size.width - barWidth) / 2;
    pointWidth = half / 6;
    rowHeight = size.height / 2;
  }

  final Size size;
  late final double barWidth;
  late final double half;
  late final double pointWidth;
  late final double rowHeight;

  bool isTop(int index) => index >= 12;

  double leftOf(int index) {
    if (index < 6) return size.width - (index + 1) * pointWidth; // bottom right
    if (index < 12) return (11 - index) * pointWidth; // bottom left
    if (index < 18) return (index - 12) * pointWidth; // top left
    return half + barWidth + (index - 18) * pointWidth; // top right
  }

  Rect rectOf(int index) => Rect.fromLTWH(
    leftOf(index),
    isTop(index) ? 0 : rowHeight,
    pointWidth,
    rowHeight,
  );

  Rect get barRect => Rect.fromLTWH(half, 0, barWidth, size.height);

  /// The right-hand strip where borne-off pieces are counted.
  Rect get trayTop => Rect.fromLTWH(
    size.width - pointWidth * 0.55,
    0,
    pointWidth * 0.55,
    rowHeight * 0.5,
  );
  Rect get trayBottom => Rect.fromLTWH(
    size.width - pointWidth * 0.55,
    size.height - rowHeight * 0.5,
    pointWidth * 0.55,
    rowHeight * 0.5,
  );

  int? hitPoint(Offset p) {
    if (barRect.contains(p)) return -1;
    for (var i = 0; i < 24; i++) {
      if (rectOf(i).contains(p)) return i;
    }
    return null;
  }
}

class BackgammonGame extends StatefulWidget {
  const BackgammonGame({super.key, this.debugPlayers, this.debugRolls});

  /// Test hook: skip the intro and start straight into the game.
  final List<String>? debugPlayers;

  /// Test hook: dice values handed out in order instead of at random.
  final List<List<int>>? debugRolls;

  static const String gameTitle = 'الطاولة';

  @override
  State<BackgammonGame> createState() => _BackgammonGameState();
}

class _BackgammonGameState extends State<BackgammonGame> {
  final BackgammonEngine _game = BackgammonEngine();
  List<String> _players = const ['لاعب 1', 'لاعب 2'];
  bool _showIntro = true;
  int? _selected;
  List<BgMove> _targets = const [];
  String _msg = '';
  int _rollIndex = 0;

  static const String _title = BackgammonGame.gameTitle;
  static const Color _p1 = Color(0xFFF6E7CE); // cream pieces
  static const Color _p2 = Color(0xFF2B2140); // ink pieces
  static const Color _board = Color(0xFF8B6A4F);
  static const Color _boardDark = Color(0xFF7A5B42);
  static const Color _pointA = Color(0xFFF3DDBB);
  static const Color _pointB = Color(0xFFB4713C);

  @override
  void initState() {
    super.initState();
    final names = widget.debugPlayers;
    if (names != null && names.length >= 2) {
      _players = names;
      _showIntro = false;
    } else {
      _players = [PlayerNames.name(0), PlayerNames.name(1)];
    }
  }

  TextStyle _t(double size, {FontWeight w = FontWeight.w700, Color? color}) =>
      flatCairo(fontSize: size, fontWeight: w, color: color ?? FlatColors.ink);

  void _roll() {
    if (_game.isOver) return;
    final rolls = widget.debugRolls;
    if (rolls != null && _rollIndex < rolls.length) {
      final r = rolls[_rollIndex++];
      _game.roll(r[0], r[1]);
    } else {
      _game.roll();
    }
    AudioService.playClick();
    setState(() {
      if (!_game.turnHasMoves) {
        _msg = 'مفيش حركة لـ${_players[_game.turn - 1]}، الدور عدّى';
        _game.passTurn();
      } else {
        _msg = '';
      }
      _selected = null;
      _targets = const [];
    });
  }

  void _tap(Offset local, Size size) {
    if (_game.isOver || !_game.rolled) return;
    final geo = BgGeometry(size);
    final hit = geo.hitPoint(local);
    if (hit == null) return;

    // Bearing off: tap the tray on your own side while a piece is selected.
    final tray = _game.turn == 1 ? geo.trayBottom : geo.trayTop;
    if (_selected != null && tray.contains(local)) {
      final off = _targets.where((m) => m.bearOff).toList();
      if (off.isNotEmpty) {
        _playMove(off.first);
        return;
      }
    }

    if (_selected != null) {
      BgMove? move;
      for (final m in _targets) {
        if (!m.bearOff && m.to == hit) {
          move = m;
          break;
        }
      }
      if (move != null) {
        _playMove(move);
        return;
      }
    }

    // Select a piece of your own (or the bar).
    final from = hit;
    if (from == -1) {
      if (_game.barOf(_game.turn) == 0) return;
    } else {
      final c = _game.board[from];
      final mine = _game.turn == 1 ? c > 0 : c < 0;
      if (!mine) return;
    }
    final moves = _game.movesFrom(_game.turn, from);
    setState(() {
      if (moves.isEmpty) {
        _selected = null;
        _targets = const [];
      } else {
        _selected = from;
        _targets = moves;
      }
    });
  }

  void _playMove(BgMove move) {
    final before = _game.winner;
    _game.apply(move);
    AudioService.playClick();
    if (_game.winner != null && before == null) AudioService.playWinVoice();
    setState(() {
      _selected = null;
      _targets = const [];
      _msg = _game.winner == null && !_game.rolled
          ? 'دور ${_players[_game.turn - 1]}'
          : '';
    });
  }

  void _restart() {
    setState(() {
      _game.reset();
      _showIntro = false;
      _selected = null;
      _targets = const [];
      _msg = '';
      _rollIndex = 0;
    });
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
              playersLabel: 'لاعبين على موبايل واحد',
              description:
                  '١٥ قطعة لكل واحد. ارمي الزهر وحرّك قطعتك ناحية بيتك، ولو نزلت على قطعة لوحدها بتتبعت للبار ولازم ترجعها الأول. لما كل قطعك تدخل البيت تبدأ تشيلها برة، واللي يشيل الـ١٥ الأول يكسب. 🎲',
              onStart: () => setState(() => _showIntro = false),
            )
          : _game.isOver
          ? _over()
          : _play(),
    );
  }

  Widget _scoreChip(int player) {
    final active = _game.turn == player;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active ? FlatColors.tileWhite : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? FlatColors.ink : FlatColors.border,
          width: 2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              color: player == 1 ? _p1 : _p2,
              shape: BoxShape.circle,
              border: Border.all(color: FlatColors.ink, width: 1),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '${_players[player - 1]} · ${_game.offOf(player)}',
            style: _t(13, w: active ? FontWeight.w900 : FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _die(int value) {
    return Container(
      width: 34,
      height: 34,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: FlatColors.ink, width: 2),
      ),
      alignment: Alignment.center,
      child: Text('$value', style: _t(17, w: FontWeight.w900)),
    );
  }

  Widget _play() {
    return Column(
      children: [
        const SizedBox(height: 4),
        Expanded(
          child: GameTableSurface(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
            child: LayoutBuilder(
              builder: (context, c) {
                const chrome = 168.0;
                final availH = (c.maxHeight - chrome).clamp(140.0, c.maxHeight);
                final boardW = (availH * 1.55).clamp(0.0, c.maxWidth);
                final boardH = boardW / 1.55;
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _scoreChip(1),
                          const SizedBox(width: 8),
                          _scoreChip(2),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'دور ${_players[_game.turn - 1]}',
                        style: _t(15, w: FontWeight.w900),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_game.rolled)
                            ..._game.dice.map(_die)
                          else
                            TextButton(
                              onPressed: _roll,
                              style: TextButton.styleFrom(
                                backgroundColor: FlatColors.ink,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 8,
                                ),
                              ),
                              child: Text(
                                'ارمِ الزهر',
                                style: _t(15, color: Colors.white),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: boardW,
                        height: boardH,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (d) =>
                              _tap(d.localPosition, Size(boardW, boardH)),
                          child: CustomPaint(
                            size: Size(boardW, boardH),
                            painter: _BgPainter(
                              board: _game.board,
                              bar1: _game.bar1,
                              bar2: _game.bar2,
                              off1: _game.off1,
                              off2: _game.off2,
                              selected: _selected,
                              targets: _targets,
                              p1: _p1,
                              p2: _p2,
                              boardColor: _board,
                              boardDark: _boardDark,
                              pointA: _pointA,
                              pointB: _pointB,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _msg.isNotEmpty
                            ? _msg
                            : 'اختار قطعة وبعدين المكان اللي تحبها',
                        textAlign: TextAlign.center,
                        style: _t(
                          12,
                          color: FlatColors.ink.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _over() {
    final w = _game.winner;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (w == null)
              Text('تعادل! 🤝', style: _t(24, w: FontWeight.w900))
            else
              VictoryFriends(
                gameTitle: _title,
                winnerName: _players[w - 1],
                winnerSeats: [w - 1],
                playerCount: _players.length,
                roundId: 'backgammon-$w-${_game.offOf(1)}-${_game.offOf(2)}',
                players: _players,
              ),
            const SizedBox(height: 10),
            Text(
              w == null ? 'الجولة خلصت' : '${_players[w - 1]} شال الـ١٥ قطعة!',
              textAlign: TextAlign.center,
              style: _t(14, color: FlatColors.ink.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 240,
              child: FilledButton(
                onPressed: _restart,
                child: Text(
                  'العبوا تاني 🔁',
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

class _BgPainter extends CustomPainter {
  _BgPainter({
    required this.board,
    required this.bar1,
    required this.bar2,
    required this.off1,
    required this.off2,
    required this.selected,
    required this.targets,
    required this.p1,
    required this.p2,
    required this.boardColor,
    required this.boardDark,
    required this.pointA,
    required this.pointB,
  });

  final List<int> board;
  final int bar1;
  final int bar2;
  final int off1;
  final int off2;
  final int? selected;
  final List<BgMove> targets;
  final Color p1;
  final Color p2;
  final Color boardColor;
  final Color boardDark;
  final Color pointA;
  final Color pointB;

  @override
  void paint(Canvas canvas, Size size) {
    final geo = BgGeometry(size);
    final frame = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(geo.pointWidth * 0.35),
    );
    canvas.drawRRect(frame, Paint()..color = boardColor);
    canvas.save();
    canvas.clipRRect(frame);

    // Points.
    for (var i = 0; i < 24; i++) {
      final r = geo.rectOf(i);
      final dark = i.isEven;
      final paint = Paint()..color = dark ? pointB : pointA;
      final path = Path();
      if (geo.isTop(i)) {
        path.moveTo(r.left, r.top);
        path.lineTo(r.right, r.top);
        path.lineTo(r.center.dx, r.bottom);
      } else {
        path.moveTo(r.left, r.bottom);
        path.lineTo(r.right, r.bottom);
        path.lineTo(r.center.dx, r.top);
      }
      path.close();
      canvas.drawPath(path, paint);
    }

    // The bar.
    canvas.drawRect(geo.barRect, Paint()..color = boardDark);

    // Tray strips on the right.
    canvas.drawRect(geo.trayTop, Paint()..color = boardDark);
    canvas.drawRect(geo.trayBottom, Paint()..color = boardDark);

    // Pieces.
    final radius = math.min(geo.pointWidth * 0.38, geo.rowHeight * 0.092);
    for (var i = 0; i < 24; i++) {
      final count = board[i];
      if (count == 0) continue;
      final n = count.abs();
      final isP1 = count > 0;
      final r = geo.rectOf(i);
      final top = geo.isTop(i);
      for (var k = 0; k < n; k++) {
        final slot = k < 5 ? k : 4;
        final cy = top
            ? r.top + radius + slot * radius * 1.9
            : r.bottom - radius - slot * radius * 1.9;
        final center = Offset(r.center.dx, cy);
        _piece(canvas, center, radius, isP1);
      }
      if (n > 5) {
        final slot = 4;
        final cy = top
            ? r.top + radius + slot * radius * 1.9
            : r.bottom - radius - slot * radius * 1.9;
        final tp = TextPainter(
          text: TextSpan(
            text: '$n',
            style: TextStyle(
              color: count > 0 ? FlatColors.ink : Colors.white,
              fontSize: radius * 1.1,
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(r.center.dx - tp.width / 2, cy - tp.height / 2),
        );
      }
    }

    // Pieces on the bar.
    void barStack(int count, bool isP1) {
      for (var k = 0; k < count; k++) {
        final slot = k < 5 ? k : 4;
        final cy =
            geo.rowHeight * 0.5 + geo.rowHeight * 0.15 + slot * radius * 1.9;
        _piece(canvas, Offset(geo.barRect.center.dx, cy), radius, isP1);
      }
    }

    barStack(bar1, true);
    barStack(bar2, false);

    // Selection ring and legal destinations.
    if (selected != null) {
      final Rect r = selected == -1 ? geo.barRect : geo.rectOf(selected!);
      canvas.drawRect(
        r.deflate(geo.pointWidth * 0.06),
        Paint()
          ..color = const Color(0xFF35C99E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = geo.pointWidth * 0.12,
      );
    }
    for (final m in targets) {
      if (m.bearOff) {
        final tray = m.from < 12 ? geo.trayBottom : geo.trayTop;
        canvas.drawRect(
          tray.deflate(2),
          Paint()
            ..color = const Color(0xFF35C99E)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4,
        );
        continue;
      }
      final r = geo.rectOf(m.to);
      canvas.drawCircle(
        Offset(r.center.dx, r.center.dy),
        geo.pointWidth * 0.24,
        Paint()..color = const Color(0xFF35C99E),
      );
    }

    // Borne-off counters.
    void offText(Rect area, int count, bool isP1) {
      if (count == 0) return;
      final tp = TextPainter(
        text: TextSpan(
          text: '$count',
          style: TextStyle(
            color: isP1 ? FlatColors.ink : Colors.white,
            fontSize: area.height * 0.42,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(area.center.dx - tp.width / 2, area.center.dy - tp.height / 2),
      );
    }

    offText(geo.trayTop, off2, false);
    offText(geo.trayBottom, off1, true);

    canvas.restore();
  }

  void _piece(Canvas canvas, Offset center, double radius, bool isP1) {
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = Colors.black.withValues(alpha: 0.22),
    );
    canvas.drawCircle(
      center.translate(0, -radius * 0.06),
      radius,
      Paint()..color = isP1 ? p1 : p2,
    );
    canvas.drawCircle(
      center.translate(0, -radius * 0.06),
      radius,
      Paint()
        ..color = isP1
            ? const Color(0xFF8B6A4F)
            : Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.16,
    );
  }

  @override
  bool shouldRepaint(covariant _BgPainter old) =>
      old.board != board ||
      old.bar1 != bar1 ||
      old.bar2 != bar2 ||
      old.off1 != off1 ||
      old.off2 != off2 ||
      old.selected != selected ||
      old.targets.length != targets.length;
}
