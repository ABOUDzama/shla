import 'dart:math';
import 'package:flutter/material.dart';
import '../bluetooth/blocade_engine.dart';
import '../bluetooth/link_game_controller.dart';
import '../bluetooth/ludo_engine.dart';
import '../bluetooth/never_have_engine.dart';
import '../bluetooth/password_engine.dart';
import '../games/offline/blocade_game.dart' show BlocadeBoardPainter;
import '../games/offline/blocade_logic.dart';
import '../games/offline/ludo_game.dart' show LudoCenterPainter, LudoDiceFace;
import '../games/offline/ludo_logic.dart';
import '../theme/flat_theme.dart';

const _emoji = ['Noto Color Emoji'];

TextStyle _title(double s, {Color? color}) => FlatDecor.title(
  size: s,
  color: color ?? FlatColors.ink,
).copyWith(fontFamilyFallback: _emoji);
TextStyle _body(double s) =>
    FlatDecor.body(size: s).copyWith(fontFamilyFallback: _emoji);

Widget _btn(Key k, String label, VoidCallback? onTap, {Color? color}) =>
    FilledButton(
      key: k,
      style: color == null
          ? null
          : FilledButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),backgroundColor: color),
      onPressed: onTap,
      child: Text(label, style: _title(16, color: Colors.white)),
    );

/// Scoreboard + winner text shared by the party games.
Widget _scores(List<String> names, List<int> scores, {int? highlight}) =>
    Column(
      children: [
        for (var i = 0; i < names.length && i < scores.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              '${names[i]}: ${scores[i]}',
              key: Key('bt_score_$i'),
              style: _title(i == highlight ? 20 : 17),
            ),
          ),
      ],
    );

// ------------------------------------------------------------- password --

class PasswordLinkView extends StatelessWidget {
  final LinkGameController<PasswordEngine> c;
  const PasswordLinkView(this.c, {super.key});

  @override
  Widget build(BuildContext context) {
    final e = c.engine;
    final me = c.mySeat;
    if (e.over) {
      final w = e.winners;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.emoji_events_rounded,
            size: 60,
            color: Color(0xFFFFB800),
          ),
          Text(
            w.length == 1 ? 'الفايز: ${e.names[w.first]}' : 'تعادل',
            key: const Key('bt_result'),
            style: _title(24),
          ),
          const SizedBox(height: 10),
          _scores(e.names, e.scores),
        ],
      );
    }
    final iGive = e.giver == me;
    final word = c.session.isHost ? e.wordFor(0) : e.mirrorWord;
    final other = e.names[e.giver == 0 ? 1 : 0];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('كلمة السر', style: _title(22)),
        Text('الجولة ${e.round + 1} من ${e.totalRounds}', style: _body(14)),
        const SizedBox(height: 14),
        if (iGive) ...[
          if (!e.wordSeen) ...[
            Text(
              'انت اللي بتدّي التلميحات. الكلمة هتظهر على موبايلك بس.',
              textAlign: TextAlign.center,
              style: _body(15),
            ),
            const SizedBox(height: 12),
            _btn(
              const Key('bt_pw_show'),
              'اعرض الكلمة',
              () => c.act({'a': 'seen'}),
            ),
          ] else ...[
            Text(word ?? '', key: const Key('bt_pw_word'), style: _title(40)),
            const SizedBox(height: 6),
            Text('لمّح من غير ما تقول الكلمة', style: _body(14)),
            const SizedBox(height: 14),
            _btn(
              const Key('bt_pw_guessed'),
              '$other خمّن صح',
              () => c.act({'a': 'guessed', 'by': me == 0 ? 1 : 0}),
            ),
            const SizedBox(height: 8),
            _btn(
              const Key('bt_pw_none'),
              'محدش عرف',
              () => c.act({'a': 'none'}),
              color: Colors.grey.shade600,
            ),
          ],
        ] else ...[
          Text('${e.names[e.giver]} بيدّيك تلميحات', style: _title(20)),
          const SizedBox(height: 6),
          Text('خمّن الكلمة. الكلمة مش بتظهر على موبايلك.', style: _body(14)),
        ],
        const SizedBox(height: 16),
        _scores(e.names, e.scores),
      ],
    );
  }
}

// ----------------------------------------------------------- never have I --

class NeverHaveLinkView extends StatelessWidget {
  final LinkGameController<NeverHaveEngine> c;
  const NeverHaveLinkView(this.c, {super.key});

  @override
  Widget build(BuildContext context) {
    final e = c.engine;
    if (e.over) {
      final w = e.winners;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.emoji_events_rounded,
            size: 60,
            color: Color(0xFFFFB800),
          ),
          Text(
            w.length == 1 ? 'أكتر واحد عمل: ${e.names[w.first]}' : 'تعادل',
            key: const Key('bt_result'),
            style: _title(22),
          ),
          const SizedBox(height: 10),
          _scores(e.names, e.confessions),
        ],
      );
    }
    final me = c.mySeat;
    final did = e.confessedNow.contains(me);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('أنا عمري ما', style: _title(22)),
          Text(
            '${e.turn + 1} من ${e.maxTurns} • القارئ: ${e.names[e.reader]}',
            style: _body(14),
          ),
          const SizedBox(height: 16),
          Text(
            e.statement,
            key: const Key('bt_nhi_statement'),
            textAlign: TextAlign.center,
            style: _title(24),
          ),
          const SizedBox(height: 18),
          _btn(
            const Key('bt_nhi_toggle'),
            did ? 'لا، تراجعت' : 'أنا عملتها',
            () => c.act({'a': 'toggle'}),
            color: did ? Colors.grey.shade600 : null,
          ),
          const SizedBox(height: 8),
          _btn(
            const Key('bt_nhi_next'),
            'العبارة اللي بعدها',
            () => c.act({'a': 'next', 'turn': e.turn}),
          ),
          const SizedBox(height: 16),
          _scores(e.names, e.confessions),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- ludo --

const _ludoColors = [Color(0xFFEF3437), Color(0xFF18A957)];

class LudoLinkView extends StatelessWidget {
  final LinkGameController<LudoEngine> c;
  const LudoLinkView(this.c, {super.key});

  @override
  Widget build(BuildContext context) {
    final e = c.engine;
    final me = c.mySeat;
    final myTurn = !e.over && e.current == me;
    final legal = myTurn ? e.legalMoves() : const <int>[];
    String status;
    if (e.over) {
      status = e.winner == me ? 'كسبت!' : 'خسرت';
    } else if (myTurn) {
      status = e.dice == null ? 'دورك: ارمي الزهر' : 'دوس على حجر يتحرك';
    } else {
      status = 'دور ${e.names[e.current]}';
    }
    final shown = e.dice ?? (e.lastRoll > 0 ? e.lastRoll : null);
    return LayoutBuilder(
      builder: (context, bc) {
        final side = min(
          bc.maxWidth - 16,
          bc.maxHeight - 130,
        ).clamp(200.0, 600.0);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              status,
              key: const Key('bt_status'),
              style: _title(
                20,
                color: _ludoColors[e.over ? (e.winner ?? 0) : e.current],
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: side,
              height: side,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: LayoutBuilder(
                  builder: (context, b) {
                    final cell = b.maxWidth / 15;
                    return Stack(
                      children: [
                        ..._cells(cell, e),
                        ..._tokens(cell, e, legal, c),
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  key: const Key('bt_ludo_die'),
                  onTap: (myTurn && e.dice == null)
                      ? () => c.act({'a': 'roll'})
                      : null,
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: FlatColors.tileWhite,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _ludoColors[e.lastRollSeat],
                        width: (myTurn && e.dice == null) ? 4 : 2,
                      ),
                    ),
                    child: shown == null
                        ? const Center(
                            child: Icon(
                              Icons.casino_rounded,
                              size: 30,
                              color: Colors.white,
                            ),
                          )
                        : LudoDiceFace(
                            value: shown,
                            color: _ludoColors[e.lastRollSeat],
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Text('انت: ${me == 0 ? 'الأحمر' : 'الأخضر'}', style: _body(14)),
              ],
            ),
          ],
        );
      },
    );
  }

  static int? _startOwner(int row, int col) {
    for (var p = 0; p < 4; p++) {
      if (LudoGeometry.path[(p * 13) % 52] == (row, col)) return p;
    }
    return null;
  }

  static const _yardRows = [(0, 5), (0, 5), (9, 14), (9, 14)];
  static const _yardCols = [(0, 5), (9, 14), (9, 14), (0, 5)];
  static const _allColors = [
    Color(0xFFEF3437),
    Color(0xFF18A957),
    Color(0xFFF7C500),
    Color(0xFF1B96D3),
  ];

  List<Widget> _cells(double cell, LudoEngine e) {
    final out = <Widget>[];
    for (var row = 0; row < 15; row++) {
      for (var col = 0; col < 15; col++) {
        var inYard = false;
        for (var p = 0; p < 4; p++) {
          if (row >= _yardRows[p].$1 &&
              row <= _yardRows[p].$2 &&
              col >= _yardCols[p].$1 &&
              col <= _yardCols[p].$2) {
            inYard = true;
          }
        }
        if (inYard) continue;
        final onTrack = LudoGeometry.path.contains((row, col));
        final homeOwner = [
          for (var p = 0; p < 4; p++)
            if (LudoGeometry.homeCol[p].contains((row, col)) ||
                LudoGeometry.homeEnd[p] == (row, col))
              p,
        ];
        if (!onTrack && homeOwner.isEmpty) continue;
        final start = _startOwner(row, col);
        final idx = onTrack ? LudoGeometry.path.indexOf((row, col)) : -1;
        final safe = onTrack && start == null && LudoGame.isSafeSquare(idx);
        out.add(
          Positioned(
            left: col * cell,
            top: row * cell,
            width: cell,
            height: cell,
            child: Container(
              decoration: BoxDecoration(
                color: homeOwner.isNotEmpty
                    ? _allColors[homeOwner.first]
                    : start != null
                    ? _allColors[start]
                    : Colors.white,
                border: Border.all(color: FlatColors.border, width: 0.6),
              ),
              child: safe
                  ? Center(
                      child: Icon(
                        Icons.star_rounded,
                        size: cell * 0.5,
                        color: const Color(0xFFFFB800),
                      ),
                    )
                  : null,
            ),
          ),
        );
      }
    }
    const origins = [(0, 0), (0, 9), (9, 9), (9, 0)];
    for (var p = 0; p < 4; p++) {
      final (r0, c0) = origins[p];
      out.add(
        Positioned(
          left: c0 * cell,
          top: r0 * cell,
          width: cell * 6,
          height: cell * 6,
          child: Container(color: _allColors[p]),
        ),
      );
      out.add(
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
      for (final (sr, sc) in LudoGeometry.yardSpots[p]) {
        out.add(
          Positioned(
            left: (sc + 0.12) * cell,
            top: (sr + 0.12) * cell,
            width: cell * 0.76,
            height: cell * 0.76,
            child: Container(
              decoration: BoxDecoration(
                color: _allColors[p].withValues(alpha: 0.22),
                shape: BoxShape.circle,
                border: Border.all(color: _allColors[p], width: 2),
              ),
            ),
          ),
        );
      }
      if (p < 2 && p < e.names.length) {
        out.add(
          Positioned(
            left: c0 * cell,
            top: (r0 + 0.08) * cell,
            width: cell * 6,
            height: cell * 0.9,
            child: Center(
              child: Text(
                e.names[p],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _title(cell * 0.5, color: Colors.white),
              ),
            ),
          ),
        );
      }
    }
    out.add(
      Positioned(
        left: 6 * cell,
        top: 6 * cell,
        width: cell * 3,
        height: cell * 3,
        child: CustomPaint(painter: LudoCenterPainter(_allColors)),
      ),
    );
    return out;
  }

  List<Widget> _tokens(
    double cell,
    LudoEngine e,
    List<int> legal,
    LinkGameController<LudoEngine> c,
  ) {
    final out = <Widget>[];
    final placed = <(int, int), int>{};
    const offs = [
      Offset(0.28, 0.28),
      Offset(0.72, 0.28),
      Offset(0.28, 0.72),
      Offset(0.72, 0.72),
    ];
    for (var p = 0; p < 2; p++) {
      for (var t = 0; t < 4; t++) {
        final steps = e.game.tokens[p][t];
        final (int, int) spot;
        if (steps == LudoGame.yard) {
          spot = LudoGeometry.yardSpots[p][t];
        } else if (steps >= 51) {
          spot = steps >= 56
              ? LudoGeometry.homeEnd[p]
              : LudoGeometry.homeCol[p][steps - 51];
        } else {
          spot = LudoGeometry.path[LudoGame.absoluteSquare(p, steps)!];
        }
        final inYard = steps == LudoGame.yard;
        final i = inYard ? -1 : (placed[spot] ?? 0);
        if (!inYard) placed[spot] = i + 1;
        final o = i < 0 ? const Offset(0.5, 0.5) : offs[i % 4];
        final size = cell * 0.66;
        final movable = p == e.current && p == c.mySeat && legal.contains(t);
        out.add(
          Positioned(
            left: (spot.$2 + o.dx) * cell - size / 2,
            top: (spot.$1 + o.dy) * cell - size / 2,
            width: size,
            height: size,
            child: GestureDetector(
              key: Key('bt_token_${p}_$t'),
              onTap: movable ? () => c.act({'a': 'move', 't': t}) : null,
              child: Container(
                decoration: BoxDecoration(
                  color: _ludoColors[p],
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: movable ? FlatColors.ink : Colors.white,
                    width: movable ? 3 : 2,
                  ),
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
    }
    return out;
  }
}

// ------------------------------------------------------------- blocade --

class BlocadeLinkView extends StatefulWidget {
  final LinkGameController<BlocadeEngine> c;
  const BlocadeLinkView(this.c, {super.key});
  @override
  State<BlocadeLinkView> createState() => _BlocadeLinkViewState();
}

class _BlocadeLinkViewState extends State<BlocadeLinkView> {
  bool wallMode = false;
  bool horizontal = true;
  Wall? preview;
  String? hint;

  Color _color(int seat) =>
      seat == 0 ? const Color(0xFFE5484D) : const Color(0xFF2FB36B);

  void _tap(Offset local, double px) {
    final e = widget.c.engine;
    if (e.over || e.current != widget.c.mySeat) return;
    final s = px / 9;
    if (wallMode) {
      _preview(local, s);
      return;
    }
    final cell = Cell(
      (local.dy / s).floor().clamp(0, 8),
      (local.dx / s).floor().clamp(0, 8),
    );
    if (e.game.legalMoves(e.current).contains(cell)) {
      widget.c.act({'a': 'move', 'r': cell.r, 'c': cell.c});
      setState(() => hint = null);
    } else {
      setState(() => hint = 'اضغط على نقطة من النقط الملونة عشان تتحرك');
    }
  }

  void _preview(Offset p, double s) {
    final gx = (p.dx / s).clamp(0.5, 8.5);
    final gy = (p.dy / s).clamp(0.5, 8.5);
    final ix = gx.round().clamp(1, 8);
    final iy = gy.round().clamp(1, 8);
    final dx = gx - ix, dy = gy - iy;
    final h = (dx.abs() - dy.abs()).abs() < 0.08
        ? horizontal
        : dx.abs() > dy.abs();
    horizontal = h;
    final w = Wall(iy - 1, ix - 1, h);
    setState(() {
      preview = w;
      hint = widget.c.engine.game.wallProblem(w);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final e = c.engine;
    final me = c.mySeat;
    final myTurn = !e.over && e.current == me;
    final wallOk =
        preview != null && myTurn && e.game.wallProblem(preview!) == null;
    String status;
    if (e.over) {
      status = e.winner == me ? 'كسبت!' : 'خسرت';
    } else if (myTurn) {
      status = wallMode ? 'حدد مكان الحيطة' : 'دورك: حرّك أو حط حيطة';
    } else {
      status = 'دور ${e.names[e.current]}';
    }
    return LayoutBuilder(
      builder: (context, bc) {
        final px = min(
          bc.maxWidth - 16,
          bc.maxHeight - 150,
        ).clamp(200.0, 600.0);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              status,
              key: const Key('bt_status'),
              style: _title(
                20,
                color: _color(e.over ? (e.winner ?? 0) : e.current),
              ),
            ),
            Text(
              'حيطانك: ${e.game.wallsLeft[me]}  •  حيطان ${e.names[me == 0 ? 1 : 0]}: ${e.game.wallsLeft[me == 0 ? 1 : 0]}',
              style: _body(13),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: px,
              height: px,
              child: GestureDetector(
                key: const Key('bt_blocade_board'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _tap(d.localPosition, px),
                onPanUpdate: (wallMode && myTurn)
                    ? (d) => _preview(d.localPosition, px / 9)
                    : null,
                child: CustomPaint(
                  painter: BlocadeBoardPainter(
                    game: e.game,
                    colorOf: _color,
                    legal: (!wallMode && myTurn)
                        ? e.game.legalMoves(e.current)
                        : const [],
                    preview: (wallMode && myTurn) ? preview : null,
                    previewOk: wallOk,
                    previewColor: _color(me),
                    lastFrom: null,
                    lastTo: null,
                  ),
                ),
              ),
            ),
            SizedBox(height: 22, child: Text(hint ?? '', style: _body(12))),
            if (myTurn)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    key: const Key('bt_blocade_move_mode'),
                    onPressed: () => setState(() {
                      wallMode = false;
                      hint = null;
                    }),
                    child: Text('تحرك', style: _title(14)),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: const Key('bt_blocade_wall_mode'),
                    onPressed: e.game.wallsLeft[me] > 0
                        ? () => setState(() => wallMode = true)
                        : null,
                    child: Text('حيطة', style: _title(14)),
                  ),
                  if (wallMode) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(
                      key: const Key('bt_blocade_rotate'),
                      onPressed: () => setState(() {
                        horizontal = !horizontal;
                        final p = preview;
                        if (p != null) {
                          preview = Wall(p.r, p.c, horizontal);
                          hint = e.game.wallProblem(preview!);
                        }
                      }),
                      child: Text('لف ↻', style: _title(14)),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const Key('bt_blocade_confirm'),
                      onPressed: wallOk
                          ? () {
                              final w = preview!;
                              c.act({
                                'a': 'wall',
                                'r': w.r,
                                'c': w.c,
                                'h': w.horizontal,
                              });
                              setState(() {
                                preview = null;
                                wallMode = false;
                                hint = null;
                              });
                            }
                          : null,
                      child: Text(
                        'ثبّت',
                        style: _title(14, color: Colors.white),
                      ),
                    ),
                  ],
                ],
              ),
          ],
        );
      },
    );
  }
}
