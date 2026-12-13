import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../bluetooth/croc_engine.dart';
import '../bluetooth/gobblet_engine.dart';
import '../bluetooth/link_game_controller.dart';
import '../bluetooth/memory_engine.dart';
import '../bluetooth/penguins_engine.dart';
import '../bluetooth/seega_engine.dart';
import '../games/offline/penguins_game.dart' show PenguinPainter;
import '../games/offline/penguins_logic.dart';
import '../games/offline/pass_rule.dart';
import '../theme/flat_theme.dart';

const _emoji = ['Noto Color Emoji'];
const _red = Color(0xFFE5484D);
const _blue = Color(0xFF3E7BFA);

TextStyle _title(double s, {Color? color}) => FlatDecor.title(
  size: s,
  color: color ?? FlatColors.ink,
).copyWith(fontFamilyFallback: _emoji);
TextStyle _body(double s) =>
    FlatDecor.body(size: s).copyWith(fontFamilyFallback: _emoji);

String _result(bool iWon, bool draw) =>
    draw ? 'تعادل' : (iWon ? 'كسبت!' : 'خسرت');

// -------------------------------------------------------------- gobblet --

class GobbletLinkView extends StatelessWidget {
  final LinkGameController<GobbletEngine> c;
  const GobbletLinkView(this.c, {super.key});

  @override
  Widget build(BuildContext context) {
    final e = c.engine;
    final me = c.mySeat;
    final myTurn = !e.over && e.currentSeat == me;
    final mine = me == 0 ? _red : _blue;
    final status = e.over
        ? _result(e.winnerPlayer == me + 1, e.winnerPlayer == null)
        : myTurn
        ? (e.selected == null ? 'دورك: اختار حجر من إيدك' : 'دوس على الخانة')
        : 'دور ${e.names[e.currentSeat]}';
    return LayoutBuilder(
      builder: (context, bc) {
        final side = min(bc.maxWidth - 24, 330.0);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('جوبلت', style: _title(22)),
            Text(
              status,
              key: const Key('bt_status'),
              style: _title(18, color: mine),
            ),
            if (e.passedSeat != null && !e.over)
              Text(
                '${e.names[e.passedSeat!]}: ${PassRule.notice}',
                key: const Key('bt_pass_notice'),
                style: _body(13),
              ),
            const SizedBox(height: 10),
            SizedBox(
              width: side,
              height: side,
              child: GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < 9; i++)
                    GestureDetector(
                      key: Key('bt_gob_cell_$i'),
                      onTap: myTurn
                          ? () => c.act({'a': 'tap', 'r': i ~/ 3, 'c': i % 3})
                          : null,
                      child: Container(
                        decoration: BoxDecoration(
                          color: FlatColors.tileWhite,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: FlatColors.border,
                            width: 2,
                          ),
                        ),
                        child: Center(
                          child: _piece(e.top(i ~/ 3, i % 3), side / 3),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text('إيدك', style: _body(13)),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var s = 0; s < 3; s++)
                  GestureDetector(
                    key: Key('bt_gob_hand_$s'),
                    onTap: (myTurn && e.inventory[me][s] > 0)
                        ? () => c.act({'a': 'pick', 's': s})
                        : null,
                    child: Container(
                      margin: const EdgeInsets.all(6),
                      padding: const EdgeInsets.all(8),
                      width: 86,
                      decoration: BoxDecoration(
                        color: (myTurn && e.selected == s)
                            ? const Color(0xFFFFE08A)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: FlatColors.border, width: 2),
                      ),
                      child: Column(
                        children: [
                          _piece((me + 1) * 10 + s + 1, 90),
                          Text('× ${e.inventory[me][s]}', style: _title(15)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _piece(int? code, double cell) {
    if (code == null) return const SizedBox();
    final size = code % 10;
    final d = cell * (0.30 + 0.20 * size) * 0.9;
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        color: code ~/ 10 == 1 ? _red : _blue,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 3, offset: Offset(0, 2)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- seega --

class SeegaLinkView extends StatelessWidget {
  final LinkGameController<SeegaEngine> c;
  const SeegaLinkView(this.c, {super.key});

  @override
  Widget build(BuildContext context) {
    final e = c.engine;
    final me = c.mySeat;
    final myTurn = !e.over && e.currentSeat == me;
    final status = e.over
        ? _result(e.winnerPlayer == me + 1, e.winnerPlayer == null)
        : myTurn
        ? (e.placement
              ? 'دورك: حط حجر'
              : (e.selected == null ? 'دورك: اختار حجر' : 'اتحرك لخانة جنبك'))
        : 'دور ${e.names[e.currentSeat]}';
    return LayoutBuilder(
      builder: (context, bc) {
        final side = min(bc.maxWidth - 24, 330.0);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('السيجة', style: _title(22)),
            Text(
              status,
              key: const Key('bt_status'),
              style: _title(18, color: me == 0 ? _red : _blue),
            ),
            if (e.passedSeat != null && !e.over)
              Text(
                '${e.names[e.passedSeat!]}: ${PassRule.notice}',
                key: const Key('bt_pass_notice'),
                style: _body(13),
              ),
            if (e.drawn) Text(PassRule.drawNotice, style: _body(13)),
            const SizedBox(height: 10),
            SizedBox(
              width: side,
              height: side,
              child: GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < 9; i++)
                    GestureDetector(
                      key: Key('bt_seega_cell_$i'),
                      onTap: myTurn ? () => c.act({'a': 'tap', 'i': i}) : null,
                      child: Container(
                        decoration: BoxDecoration(
                          color: e.selected == i
                              ? const Color(0xFFFFE08A)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: FlatColors.border,
                            width: 2,
                          ),
                        ),
                        child: Center(
                          child: e.board[i] == 0
                              ? null
                              : Container(
                                  width: side / 3 * 0.6,
                                  height: side / 3 * 0.6,
                                  decoration: BoxDecoration(
                                    color: e.board[i] == 1 ? _red : _blue,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: FlatColors.tileWhite,
                                      width: 3,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// --------------------------------------------------------------- memory --

class MemoryLinkView extends StatefulWidget {
  final LinkGameController<MemoryEngine> c;
  const MemoryLinkView(this.c, {super.key});
  @override
  State<MemoryLinkView> createState() => _MemoryLinkViewState();
}

class _MemoryLinkViewState extends State<MemoryLinkView> {
  Timer? _t;

  @override
  void didUpdateWidget(covariant MemoryLinkView old) {
    super.didUpdateWidget(old);
    _arm();
  }

  @override
  void initState() {
    super.initState();
    widget.c.addListener(_arm);
  }

  // Host only: flip a mismatch back after the same 900 ms pause as offline.
  void _arm() {
    final c = widget.c;
    if (!c.session.isHost) return;
    if (c.engine.busy && _t == null) {
      _t = Timer(const Duration(milliseconds: 900), () {
        _t = null;
        if (mounted) c.act({'a': 'hide'});
      });
    }
  }

  @override
  void dispose() {
    widget.c.removeListener(_arm);
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final e = c.engine;
    final me = c.mySeat;
    final myTurn = !e.over && e.turn == me && !e.busy;
    final w = e.winners;
    final status = e.over
        ? (w.length == 2 ? 'تعادل' : _result(w.first == me, false))
        : (e.turn == me ? 'دورك' : 'دور ${e.names[e.turn]}');
    return LayoutBuilder(
      builder: (context, bc) {
        final side = min(bc.maxWidth - 24, 340.0);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('ذاكرة الشلة', style: _title(22)),
            Text(
              status,
              key: const Key('bt_status'),
              style: _title(18, color: me == 0 ? _red : _blue),
            ),
            Text(
              '${e.names[0]}: ${e.scores[0]}   •   ${e.names[1]}: ${e.scores[1]}',
              key: const Key('bt_mem_score'),
              style: _body(14),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: side,
              height: side,
              child: GridView.count(
                crossAxisCount: 4,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < 16; i++)
                    GestureDetector(
                      key: Key('bt_mem_$i'),
                      onTap: myTurn ? () => c.act({'a': 'flip', 'i': i}) : null,
                      child: Container(
                        decoration: BoxDecoration(
                          color: e.matched[i]
                              ? const Color(0xFFCDEFD8)
                              : e.shown[i] != null
                              ? Colors.white
                              : const Color(0xFF6C5CE7),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: FlatColors.border,
                            width: 2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: e.shown[i] == null
                            ? Icon(
                                Icons.question_mark_rounded,
                                size: side / 4 * 0.5,
                                color: Colors.white,
                              )
                            : Text(
                                e.shown[i]!,
                                style: TextStyle(
                                  fontSize: side / 4 * 0.5,
                                  fontFamilyFallback: _emoji,
                                ),
                              ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// ----------------------------------------------------------------- croc --

class CrocLinkView extends StatelessWidget {
  final LinkGameController<CrocEngine> c;
  const CrocLinkView(this.c, {super.key});

  @override
  Widget build(BuildContext context) {
    final e = c.engine;
    final me = c.mySeat;
    final g = e.game;
    final myTurn = !e.over && e.current == me;
    String status;
    if (e.over) {
      status = g.winner == me ? 'كسبت! التمساح قضم صاحبك' : 'اتقضمت!';
    } else {
      status = myTurn ? 'دورك: اسحب سنة' : 'دور ${e.names[e.current]}';
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.pets_rounded, size: 64, color: Color(0xFF2FB36B)),
        Text('تمساح الشلة', style: _title(22)),
        Text(
          status,
          key: const Key('bt_status'),
          style: _title(18, color: me == 0 ? _red : _blue),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (var t = 0; t < g.toothCount; t++)
              GestureDetector(
                key: Key('bt_croc_$t'),
                onTap: (myTurn && !g.pulled.contains(t))
                    ? () => c.act({'a': 'pull', 't': t})
                    : null,
                child: Container(
                  width: 52,
                  height: 64,
                  decoration: BoxDecoration(
                    color: g.pulled.contains(t)
                        ? Colors.grey.shade300
                        : Colors.white,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(18),
                      top: Radius.circular(6),
                    ),
                    border: Border.all(color: FlatColors.border, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: g.pulled.contains(t)
                      ? null
                      : const Icon(
                          Icons.expand_more_rounded,
                          size: 30,
                          color: Color(0xFF2FB36B),
                          key: Key('bt_tooth'),
                        ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- penguins --

class PenguinsLinkView extends StatefulWidget {
  final LinkGameController<PenguinsEngine> c;
  const PenguinsLinkView(this.c, {super.key});
  @override
  State<PenguinsLinkView> createState() => _PenguinsLinkViewState();
}

class _PenguinsLinkViewState extends State<PenguinsLinkView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final PenguinDuel _anim =
      PenguinDuel(); // display-only replay of the last shot
  Duration _last = Duration.zero;
  double _acc = 0;
  int _seenSeq = 0;
  bool _animating = false;
  String _banner = '';
  Offset? _aim, _dragStart;
  double _scale = 1;
  Offset _origin = Offset.zero;

  @override
  void initState() {
    super.initState();
    _seenSeq = widget.c.engine.shotSeq;
    _ticker = createTicker(_tick);
    widget.c.addListener(_onChange);
  }

  void _onChange() {
    final e = widget.c.engine;
    if (e.shotSeq != _seenSeq && e.shotSeq > 0) {
      _seenSeq = e.shotSeq;
      // Replay the throw on this phone (same physics, same fixed step).
      _anim.turn = e.shotSeat;
      _anim.winner = null;
      _anim.shoot(e.shotAngle, e.shotPower);
      _animating = true;
      _banner = '';
      _last = Duration.zero;
      _acc = 0;
      if (!_ticker.isActive) _ticker.start();
    }
    if (mounted) setState(() {});
  }

  void _tick(Duration t) {
    if (!_animating) return;
    // Real elapsed time drives fixed 1/60 s physics steps (same step the
    // host used), so 60 Hz and 120 Hz screens play at the same speed.
    _last = _last == Duration.zero ? t : _last;
    var due = (t - _last).inMicroseconds / 1e6;
    _last = t;
    due = due.clamp(0.0, 0.1);
    _acc += due;
    String? o;
    while (_acc >= PenguinsEngine.dt && o == null && _anim.flying) {
      _acc -= PenguinsEngine.dt;
      o = _anim.step(PenguinsEngine.dt);
    }
    if (o != null || !_anim.flying) {
      _animating = false;
      _ticker.stop();
      _banner = switch (widget.c.engine.shotOutcome) {
        'hit' => 'هدف مباشر!',
        'berg' => 'الجبل حجب الكرة',
        _ => 'وقعت في المية',
      };
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.c.removeListener(_onChange);
    _ticker.dispose();
    super.dispose();
  }

  Offset _world(Offset p) =>
      Offset((p.dx - _origin.dx) / _scale, (p.dy - _origin.dy) / _scale);

  bool get _canAim {
    final e = widget.c.engine;
    return !e.over && !_animating && e.turn == widget.c.mySeat;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final e = c.engine;
    final me = c.mySeat;
    String status;
    if (e.over) {
      status = _animating ? '...' : (e.duel.winner == me ? 'كسبت!' : 'خسرت');
    } else if (_animating) {
      status = '${e.names[e.shotSeat]} رمى...';
    } else {
      status = e.turn == me
          ? 'دورك: اسحب من البطريق'
          : 'دور ${e.names[e.turn]}';
    }
    // Show the live replay ball when animating, otherwise a resting duel.
    final shown = PenguinDuel()
      ..turn = e.turn
      ..winner = (_animating ? null : e.duel.winner);
    if (_animating) {
      shown.ballX = _anim.ballX;
      shown.ballY = _anim.ballY;
      shown.flying = true;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('حرب البطاريق', style: _title(22)),
        Text(
          status,
          key: const Key('bt_status'),
          style: _title(18, color: me == 0 ? _red : _blue),
        ),
        if (_banner.isNotEmpty)
          Text(_banner, key: const Key('bt_peng_banner'), style: _body(14)),
        const SizedBox(height: 6),
        SizedBox(
          height: 260,
          child: LayoutBuilder(
            builder: (context, bc) {
              _scale = min(
                bc.maxWidth / shown.worldWidth,
                bc.maxHeight / shown.worldHeight,
              );
              _origin = Offset(
                (bc.maxWidth - shown.worldWidth * _scale) / 2,
                (bc.maxHeight - shown.worldHeight * _scale) / 2,
              );
              return GestureDetector(
                key: const Key('bt_peng_field'),
                onPanStart: (d) {
                  if (!_canAim) return;
                  final w = _world(d.localPosition);
                  final p = shown.penguinPos(e.turn);
                  if ((Offset(p.$1, p.$2) - w).distance < 70) {
                    _dragStart = w;
                    setState(() => _aim = Offset.zero);
                  }
                },
                onPanUpdate: (d) {
                  if (_dragStart == null) return;
                  setState(() => _aim = _world(d.localPosition) - _dragStart!);
                },
                onPanEnd: (d) {
                  if (_dragStart == null) return;
                  final aim = _aim ?? Offset.zero;
                  _dragStart = null;
                  setState(() => _aim = null);
                  if (aim.distance < 12) return;
                  final dir = e.turn == 0 ? 1.0 : -1.0;
                  final dx = -aim.dx * dir;
                  final dy = -aim.dy;
                  if (dx <= 0 || dy >= 0) return;
                  final angle = atan2(-dy, dx.abs()) * 180 / pi;
                  final power = (aim.distance / 180).clamp(0.1, 1.0);
                  c.act({'a': 'shoot', 'ang': angle, 'pow': power});
                },
                child: CustomPaint(
                  size: Size(bc.maxWidth, bc.maxHeight),
                  painter: PenguinPainter(
                    duel: shown,
                    water: const Color(0xFFB9E4FF),
                    ice: Colors.white,
                    iceShade: const Color(0xFFDCEFF7),
                    colors: const [Color(0xFFFF8A5C), Color(0xFF4D8DFF)],
                    aim: _aim,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
