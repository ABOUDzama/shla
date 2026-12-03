import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/blocade_logic.dart';

/// بلوكيد (أونلاين): نفس محرك الأوفلاين (Quoridor) بالحرف. المضيف هو الحكم
/// وبيتحقق من كل نقلة وحيطة، والغرفة بتشوف اللوحة بعد كل حركة.
class BlocadeOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const BlocadeOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<BlocadeOnline> createState() => _BlocadeOnlineState();
}

class _BlocadeOnlineState extends State<BlocadeOnline> {
  static const String _game = 'blocade';

  String _phase = 'lobby'; // lobby, play, over
  int _seat = -1;
  int _current = 0;
  int _winner = -1;
  List<String> _names = [];
  List<Cell> _pawns = const [];
  List<int> _wallsLeft = const [];
  List<Cell> _hWalls = const [];
  List<Cell> _vWalls = const [];
  bool _wallMode = false;
  bool _horizontal = true;
  String _note = '';

  BlocadeGame? _board;

  @override
  void initState() {
    super.initState();
    SocketService().socket.on('game_move', _onMove);
  }

  @override
  void dispose() {
    SocketService().socket.off('game_move', _onMove);
    super.dispose();
  }

  void _emit(Map<String, dynamic> moveData) {
    moveData['gameName'] = _game;
    if (widget.isHost) {
      _onMove({'moveData': _ownMove(moveData)});
    }
    SocketService().sendGameMove(widget.roomCode, moveData);
  }

  Map<String, dynamic> _ownMove(Map<String, dynamic> moveData) => {
        for (final e in moveData.entries)
          e.key: e.value is Map
              ? Map<String, dynamic>.from(e.value as Map)
              : e.value is List
                  ? List<dynamic>.from(e.value as List)
                  : e.value,
      };

  String? _hostSocketId() {
    for (final p in widget.roomPlayers ?? const []) {
      if (p is Map &&
          (p['isHost'] == true || p['isHost'] == 1 || p['isHost'] == 'true')) {
        final id = p['id'];
        if (id is String && id.isNotEmpty) return id;
      }
    }
    return null;
  }

  void _emitToHost(Map<String, dynamic> moveData) {
    final id = _hostSocketId();
    if (id == null) return;
    moveData['gameName'] = _game;
    moveData['__to'] = id;
    SocketService().sendGameMove(widget.roomCode, moveData);
  }

  void _onMove(dynamic data) {
    if (!mounted) return;
    final move = (data is Map && data['moveData'] != null)
        ? Map<String, dynamic>.from(data['moveData'])
        : Map<String, dynamic>.from(data);
    if (move['gameName'] != _game) return;

    switch (move['type']) {
      case 'state':
        _names = (move['names'] as List?)?.map((e) => e.toString()).toList() ??
            const [];
        _pawns = (move['pawns'] as List?)
                ?.map((e) => Cell(((e as List)[0] as num).toInt(),
                    (e[1] as num).toInt()))
                .toList() ??
            const [];
        _wallsLeft = (move['wallsLeft'] as List?)
                ?.map((e) => (e as num).toInt())
                .toList() ??
            const [];
        _hWalls = (move['h'] as List?)
                ?.map((e) => Cell(((e as List)[0] as num).toInt(),
                    (e[1] as num).toInt()))
                .toList() ??
            const [];
        _vWalls = (move['v'] as List?)
                ?.map((e) => Cell(((e as List)[0] as num).toInt(),
                    (e[1] as num).toInt()))
                .toList() ??
            const [];
        _current = (move['current'] as num?)?.toInt() ?? 0;
        _winner = (move['winner'] as num?)?.toInt() ?? -1;
        _note = move['note']?.toString() ?? '';
        final me = _names.indexOf(widget.playerName ?? '');
        _seat = me;
        if (_winner >= 0) {
          AudioService.playWinVoice();
          setState(() => _phase = 'over');
        } else {
          AudioService.playClick();
          setState(() => _phase = 'play');
        }
        break;
      case 'move':
        if (!widget.isHost) return;
        _hostMove(
          (move['r'] as num?)?.toInt() ?? -1,
          (move['c'] as num?)?.toInt() ?? -1,
        );
        break;
      case 'wall':
        if (!widget.isHost) return;
        _hostWall(
          (move['r'] as num?)?.toInt() ?? -1,
          (move['c'] as num?)?.toInt() ?? -1,
          move['horizontal'] == true,
        );
        break;
    }
  }

  List<String> _allNames() {
    final names = <String>[];
    for (final p in widget.roomPlayers ?? const []) {
      if (p is Map) {
        final n = p['name']?.toString();
        if (n != null && n.isNotEmpty && !names.contains(n)) names.add(n);
      }
    }
    final me = widget.playerName;
    if (me != null && me.isNotEmpty && !names.contains(me)) names.add(me);
    if (names.isEmpty) names.addAll(['لاعب 1', 'لاعب 2']);
    return names;
  }

  // ---- Host ----

  void _hostStart() {
    if (!widget.isHost) return;
    final names = _allNames();
    // Two-player Quoridor (the offline game's 2-player mode, 10 walls each).
    final seats = names.length >= 4 ? 4 : 2;
    _board = BlocadeGame(playerCount: seats);
    _names = names.take(seats).toList();
    _hostPublish(note: 'يلا بينا');
  }

  void _hostPublish({String note = ''}) {
    final g = _board;
    if (g == null) return;
    _emit({
      'type': 'state',
      'names': List<String>.from(_names),
      'pawns': [
        for (final p in g.pawns) [p.r, p.c]
      ],
      'wallsLeft': List<int>.from(g.wallsLeft),
      'h': [
        for (final w in g.hWalls) [(w ~/ 8), (w % 8)]
      ],
      'v': [
        for (final w in g.vWalls) [(w ~/ 8), (w % 8)]
      ],
      'current': g.current,
      'winner': g.winner ?? -1,
      'note': note,
    });
  }

  void _hostMove(int r, int c) {
    final g = _board;
    if (g == null || g.winner != null) return;
    final ok = g.move(g.current, Cell(r, c));
    if (!ok) return;
    _hostPublish(
        note: g.winner != null ? '${_names[g.winner!]} وصل! 🏁' : '');
  }

  void _hostWall(int r, int c, bool horizontal) {
    final g = _board;
    if (g == null || g.winner != null) return;
    final wall = Wall(r, c, horizontal, g.current);
    final ok = g.placeWall(wall);
    if (!ok) return;
    _hostPublish(note: 'حيطة اتحطت');
  }

  // ---- Player ----

  bool get _myTurn =>
      _phase == 'play' && _seat >= 0 && _seat == _current && _winner < 0;

  List<Cell> get _legal {
    final g = _board;
    if (g != null) return _myTurn ? g.legalMoves(_seat) : const [];
    // Guests derive the same list from the published board.
    return _myTurn ? _guestLegal() : const [];
  }

  bool _blocked(Cell a, Cell b) {
    bool hasH(int r, int c) => _hWalls.any((w) => w.r == r && w.c == c);
    bool hasV(int r, int c) => _vWalls.any((w) => w.r == r && w.c == c);
    if (a.r == b.r) {
      final c = a.c < b.c ? a.c : b.c;
      return hasV(a.r, c) || (a.r > 0 && hasV(a.r - 1, c));
    }
    final r = a.r < b.r ? a.r : b.r;
    return hasH(r, a.c) || (a.c > 0 && hasH(r, a.c - 1));
  }

  List<Cell> _guestLegal() {
    const size = 9;
    final me = _pawns[_seat];
    const dirs = [
      Cell(-1, 0),
      Cell(1, 0),
      Cell(0, -1),
      Cell(0, 1)
    ];
    bool inside(Cell p) =>
        p.r >= 0 && p.c >= 0 && p.r < size && p.c < size;
    bool occupied(Cell p) => _pawns.any((q) => q == p);
    final out = <Cell>[];
    for (final d in dirs) {
      final step = Cell(me.r + d.r, me.c + d.c);
      if (!inside(step) || _blocked(me, step)) continue;
      if (!occupied(step)) {
        out.add(step);
        continue;
      }
      // Jump over the adjacent pawn (straight, else diagonals).
      final jump = Cell(step.r + d.r, step.c + d.c);
      if (inside(jump) && !_blocked(step, jump) && !occupied(jump)) {
        out.add(jump);
      } else {
        final sides = d.r == 0
            ? [const Cell(-1, 0), const Cell(1, 0)]
            : [const Cell(0, -1), const Cell(0, 1)];
        for (final s in sides) {
          final diag = Cell(step.r + s.r, step.c + s.c);
          if (inside(diag) &&
              !_blocked(step, diag) &&
              !occupied(diag) &&
              !_blocked(me, step)) {
            out.add(diag);
          }
        }
      }
    }
    return out;
  }

  void _tapCell(int r, int c) {
    if (!_myTurn) return;
    if (_wallMode) {
      AudioService.playClick();
      if (widget.isHost) {
        _hostWall(r, c, _horizontal);
      } else {
        _emitToHost({'type': 'wall', 'r': r, 'c': c, 'horizontal': _horizontal});
      }
      return;
    }
    final target = Cell(r, c);
    if (!_legal.any((m) => m == target)) return;
    AudioService.playClick();
    if (widget.isHost) {
      _hostMove(r, c);
    } else {
      _emitToHost({'type': 'move', 'r': r, 'c': c});
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: _game,
      title: '🧱 بلوكيد (أونلاين)',
      backgroundColor: FunkyColors.violet,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: switch (_phase) {
          'play' => _buildPlay(),
          'over' => _buildOver(),
          _ => _buildLobby(),
        },
      ),
    );
  }

  Widget _buildLobby() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🧱', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'بلوكيد',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'اللي بيوصل للناحية التانية من اللوحة الأول يكسب، وبتقدر تحط حيطان تعطّل اللي قدامك. نفس قواعد الأوفلاين.',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 14,
            color: FlatColors.ink.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: 22),
        if (widget.isHost)
          FunkyButton(
            label: 'ابدأ اللعبة',
            accent: FlatColors.tilePastels[2],
            icon: Icons.play_arrow_rounded,
            onPressed: _hostStart,
          )
        else
          Text(
            'مستنيين المضيف يبدأ',
            style: flatCairo(fontSize: 15, color: FlatColors.ink),
          ),
      ],
    );
  }

  Widget _buildPlay() {
    final turnName = _current >= 0 && _current < _names.length
        ? _names[_current]
        : '';
    return Column(
      children: [
        Text(
          _myTurn ? 'دورك' : 'الدور على $turnName',
          style: flatCairo(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        if (_note.isNotEmpty)
          Text(
            _note,
            style: flatCairo(
              fontSize: 12,
              color: FlatColors.ink.withValues(alpha: 0.65),
            ),
          ),
        const SizedBox(height: 8),
        Expanded(
          child: Center(
            child: LayoutBuilder(builder: (context, c) {
              final side =
                  c.maxWidth < c.maxHeight ? c.maxWidth : c.maxHeight;
              return SizedBox(
                width: side,
                height: side,
                child: GestureDetector(
                  onTapUp: (d) {
                    const n = 9;
                    final cell = side / n;
                    final col = (d.localPosition.dx / cell).floor();
                    final row = (d.localPosition.dy / cell).floor();
                    if (row < 0 || col < 0 || row >= n || col >= n) return;
                    _tapCell(row, col);
                  },
                  child: CustomPaint(
                    painter: _BoardPainter(
                      pawns: _pawns,
                      hWalls: _hWalls,
                      vWalls: _vWalls,
                      legal: _legal,
                      seat: _seat,
                      wallMode: _wallMode,
                      horizontal: _horizontal,
                    ),
                    size: Size.square(side),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 8),
        if (_myTurn)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FunkyButton(
                label: _wallMode ? 'حرّك بدل الحيطة' : 'حط حيطة',
                accent: _wallMode
                    ? FunkyColors.coral
                    : FlatColors.tilePastels[3],
                onPressed: () => setState(() => _wallMode = !_wallMode),
              ),
              const SizedBox(width: 10),
              if (_wallMode)
                FunkyButton(
                  label: _horizontal ? 'أفقية' : 'عمودية',
                  accent: FlatColors.tilePastels[1],
                  onPressed: () => setState(() => _horizontal = !_horizontal),
                ),
            ],
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < _names.length; i++)
              Text(
                '${_names[i]}: ${i < _wallsLeft.length ? _wallsLeft[i] : 0} حيطة',
                style: flatCairo(fontSize: 12, color: FlatColors.ink),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildOver() {
    final name = _winner >= 0 && _winner < _names.length
        ? _names[_winner]
        : '';
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🏁', style: TextStyle(fontSize: 70)),
        const SizedBox(height: 10),
        Text(
          name.isEmpty ? 'خلصنا!' : '$name وصل وكسب!',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
      ],
    );
  }
}

class _BoardPainter extends CustomPainter {
  final List<Cell> pawns;
  final List<Cell> hWalls;
  final List<Cell> vWalls;
  final List<Cell> legal;
  final int seat;
  final bool wallMode;
  final bool horizontal;

  _BoardPainter({
    required this.pawns,
    required this.hWalls,
    required this.vWalls,
    required this.legal,
    required this.seat,
    required this.wallMode,
    required this.horizontal,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const n = 9;
    final cell = size.width / n;
    final bg = Paint()..color = Colors.white;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bg);

    final grid = Paint()
      ..color = const Color(0xFFE6E1D8)
      ..strokeWidth = 1;
    for (var i = 0; i <= n; i++) {
      canvas.drawLine(Offset(i * cell, 0), Offset(i * cell, size.height), grid);
      canvas.drawLine(Offset(0, i * cell), Offset(size.width, i * cell), grid);
    }

    // Legal move hints.
    final hint = Paint()..color = const Color(0x3333CC88);
    for (final m in legal) {
      canvas.drawCircle(
        Offset((m.c + 0.5) * cell, (m.r + 0.5) * cell),
        cell * 0.28,
        hint,
      );
    }

    // Walls.
    final wall = Paint()
      ..color = const Color(0xFF5B4636)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (final w in hWalls) {
      final y = (w.r + 1) * cell;
      canvas.drawLine(
          Offset(w.c * cell, y), Offset((w.c + 2) * cell, y), wall);
    }
    for (final w in vWalls) {
      final x = (w.c + 1) * cell;
      canvas.drawLine(
          Offset(x, w.r * cell), Offset(x, (w.r + 2) * cell), wall);
    }

    // Pawns.
    const colors = [
      Color(0xFF2E86DE),
      Color(0xFFFF6B57),
      Color(0xFF3DDC97),
      Color(0xFFFFC233),
    ];
    for (var i = 0; i < pawns.length; i++) {
      final p = pawns[i];
      canvas.drawCircle(
        Offset((p.c + 0.5) * cell, (p.r + 0.5) * cell),
        cell * 0.34,
        Paint()..color = colors[i % colors.length],
      );
      if (i == seat) {
        canvas.drawCircle(
          Offset((p.c + 0.5) * cell, (p.r + 0.5) * cell),
          cell * 0.34,
          Paint()
            ..color = Colors.black26
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => true;
}
