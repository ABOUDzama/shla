import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../../widgets/domino_tile.dart';
import '../offline/domino_logic.dart';
import '../shared/domino_link_engine.dart';

/// دومينو (أونلاين): نفس قواعد الأوفلاين بالحرف. المضيف هو الحكم: هو اللي
/// بيوزّع الحجارة، بيتحقق من كل نقلة، وبيبعت لكل كرسي شاشته هو بس، فحجر
/// الخصم يفضل مخفي. كرسيين = واحد ضد واحد بمخزن، وأربعة كراسي = فريقين
/// (الزميل قدامك) من غير مخزن.
class DominoOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  /// Tests and stills only: a fixed deal and a scripted opening, so a
  /// position that needs a draw can be reproduced on demand.
  final int? debugSeed;
  final List<Map<String, dynamic>>? debugMoves;

  const DominoOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
    this.debugSeed,
    this.debugMoves,
  });

  @override
  State<DominoOnline> createState() => _DominoOnlineState();
}

class _Seat {
  _Seat(this.name, this.id, this.isHost);
  final String name;
  final String id;
  final bool isHost;
}

class _DominoOnlineState extends State<DominoOnline> {
  static const String _game = 'domino';

  String _phase = 'lobby'; // lobby, play, over
  String _note = '';

  /// The view this phone renders: names, hand, counts, chain, ends. Guests
  /// only ever hold what the host sent them for their own seat.
  Map<String, dynamic> _v = const {};

  /// Host only.
  DominoLinkEngine? _eng;
  List<_Seat> _seats = [];

  DominoTile? _choosing;

  /// Guests learn their seat from the private view the host sends.
  int _mySeatSeen = -1;

  String get _myId => SocketService().socket.id ?? '';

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

  // ---- seats ----

  List<_Seat> _seatTable() {
    final out = <_Seat>[];
    final seen = <String>{};
    for (final p in widget.roomPlayers ?? const []) {
      if (p is! Map) continue;
      final id = p['id']?.toString() ?? '';
      final name = p['name']?.toString() ?? '';
      if (id.isEmpty || name.isEmpty || seen.contains(id)) continue;
      seen.add(id);
      final host =
          p['isHost'] == true || p['isHost'] == 1 || p['isHost'] == 'true';
      out.add(_Seat(name, id, host));
    }
    final me = widget.playerName ?? '';
    final myId = _myId;
    final alreadyThere =
        (myId.isNotEmpty && seen.contains(myId)) ||
        (widget.isHost && out.any((s) => s.isHost));
    if (!alreadyThere && me.isNotEmpty) out.add(_Seat(me, myId, widget.isHost));
    return out;
  }

  int get _mySeat {
    final myId = _myId;
    if (myId.isNotEmpty) {
      for (var i = 0; i < _seats.length; i++) {
        if (_seats[i].id == myId) return i;
      }
    }
    // Without a live socket id (tests, or a room we have not joined yet) the
    // host still owns the first seat it opened.
    if (widget.isHost) {
      for (var i = 0; i < _seats.length; i++) {
        if (_seats[i].isHost) return i;
      }
      if (_seats.isNotEmpty) return 0;
    }
    return -1;
  }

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

  // ---- wire ----

  void _emitToHost(Map<String, dynamic> moveData) {
    final id = _hostSocketId();
    if (id == null) return;
    moveData['gameName'] = _game;
    moveData['from'] = _myId;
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
      case 'view':
        // Private: only the seat it was addressed to renders it.
        if (widget.isHost) return;
        final seat = (move['seat'] as num?)?.toInt() ?? -1;
        if (seat < 0) return;
        _seats = _seatTable();
        _mySeatSeen = seat;
        final v = move['v'];
        if (v is! Map) return;
        _applyView(
          Map<String, dynamic>.from(v),
          move['note']?.toString() ?? '',
        );
        break;
      case 'act':
        if (!widget.isHost) return;
        _hostAct(move['from']?.toString() ?? '', move['a']);
        break;
      case 'again':
        if (!widget.isHost) return;
        _hostAgain();
        break;
    }
  }

  void _applyView(Map<String, dynamic> v, String note) {
    final win = v['win'];
    final hadWin = _v['win'] != null;
    setState(() {
      _v = v;
      _note = note;
      _choosing = null;
      _phase = win != null ? 'over' : 'play';
    });
    if (win != null && !hadWin) AudioService.playWinVoice();
  }

  // ---- host ----

  void _hostStart() {
    if (!widget.isHost) return;
    _seats = _seatTable();
    if (_seats.length != 2 && _seats.length != 4) {
      setState(() => _note = 'دومينو أونلاين بيحتاج ٢ أو ٤ لاعبين في الغرفة');
      return;
    }
    _eng = DominoLinkEngine(players: _seats.length)
      ..begin(Random(widget.debugSeed), [for (final s in _seats) s.name]);
    _hostPublish(
      note: _eng!.players == 4 ? 'فريقين: الزميل قدامك' : 'ارمي حجرك',
    );
    for (final m in widget.debugMoves ?? const <Map<String, dynamic>>[]) {
      final seat = (m['s'] as num?)?.toInt() ?? 0;
      _hostApply(seat, m['a']);
    }
  }

  void _hostPublish({String note = ''}) {
    final eng = _eng;
    if (eng == null) return;
    for (var s = 0; s < _seats.length; s++) {
      final v = eng.view(s);
      if (s == _mySeat) {
        _applyView(v, note);
      } else if (_seats[s].id.isNotEmpty) {
        SocketService().sendGameMove(widget.roomCode, {
          'gameName': _game,
          'type': 'view',
          'seat': s,
          'v': v,
          'note': note,
          '__to': _seats[s].id,
        });
      }
    }
  }

  void _hostAct(String from, dynamic a) {
    var seat = -1;
    final myId = _myId;
    if (myId.isNotEmpty && from == myId) {
      seat = _mySeat;
    } else {
      for (var i = 0; i < _seats.length; i++) {
        if (_seats[i].id == from) seat = i;
      }
    }
    if (seat < 0) return;
    _hostApply(seat, a);
  }

  void _hostApply(int seat, dynamic a) {
    final eng = _eng;
    if (eng == null || a is! Map) return;
    final act = Map<String, dynamic>.from(a);
    final before = eng.over;
    if (!eng.apply(seat, act)) {
      _hostPublish(note: 'النقلة دي مش مسموحة');
      return;
    }
    if (!before && eng.over) AudioService.playWinVoice();
    _hostPublish(note: eng.over ? '' : _turnNote(eng));
  }

  String _turnNote(DominoLinkEngine eng) {
    final passed = eng.passedSeat;
    if (passed != null && passed >= 0 && passed < eng.names.length) {
      return '${eng.names[passed]} مالوش حجر، الدور عدّى';
    }
    return '';
  }

  void _hostAgain() {
    final eng = _eng;
    if (eng == null || !eng.over) return;
    eng.nextRound(Random());
    _hostPublish(note: 'جولة جديدة');
  }

  // ---- player ----

  int get _turn => (_v['turn'] as num?)?.toInt() ?? 0;

  int get _n => (_v['n'] as num?)?.toInt() ?? 2;

  int get _myIndex {
    if (widget.isHost) return _mySeat;
    return _mySeatSeen >= 0 ? _mySeatSeen : (_v['seat'] as num?)?.toInt() ?? -1;
  }

  bool get _myTurn => _phase == 'play' && _myIndex >= 0 && _myIndex == _turn;

  List<DominoTile> get _hand {
    final raw = _v['hand'];
    if (raw is! List) return const [];
    return [
      for (final p in raw)
        if (p is List && p.length == 2)
          DominoTile((p[0] as num).toInt(), (p[1] as num).toInt()),
    ];
  }

  List<DominoTile> get _chain {
    final raw = _v['chain'];
    if (raw is! List) return const [];
    return [
      for (final p in raw)
        if (p is List && p.length == 2)
          DominoTile((p[0] as num).toInt(), (p[1] as num).toInt()),
    ];
  }

  int get _leftEnd => _chain.isEmpty ? -1 : _chain.first.a;

  int get _rightEnd => _chain.isEmpty ? -1 : _chain.last.b;

  int get _stock => (_v['stock'] as num?)?.toInt() ?? 0;

  List<String> get _names {
    final raw = _v['names'];
    if (raw is! List) return const [];
    return [for (final n in raw) n.toString()];
  }

  List<int> get _counts {
    final raw = _v['counts'];
    if (raw is! List) return const [];
    return [for (final c in raw) (c as num).toInt()];
  }

  List<int> get _score {
    final raw = _v['score'];
    if (raw is! List || raw.length < 2) return const [0, 0];
    return [(raw[0] as num).toInt(), (raw[1] as num).toInt()];
  }

  List<String> _sidesFor(DominoTile t) {
    if (_chain.isEmpty) return const ['r'];
    final sides = <String>[];
    if (t.a == _leftEnd || t.b == _leftEnd) sides.add('l');
    if (t.a == _rightEnd || t.b == _rightEnd) sides.add('r');
    return sides;
  }

  bool get _hasPlay => _hand.any((t) => _sidesFor(t).isNotEmpty);

  void _tapTile(DominoTile tile) {
    if (!_myTurn) return;
    final sides = _sidesFor(tile);
    if (sides.isEmpty) return;
    if (sides.length > 1) {
      setState(() => _choosing = tile);
      return;
    }
    _act({
      'a': 'play',
      't': [tile.a, tile.b],
      's': sides.single,
    });
  }

  void _drawTile() {
    if (!_myTurn || _hasPlay || _stock == 0) return;
    _act({'a': 'draw'});
  }

  void _act(Map<String, dynamic> act) {
    AudioService.playClick();
    setState(() => _choosing = null);
    if (widget.isHost) {
      _hostApply(_mySeat, act);
    } else {
      _emitToHost({'type': 'act', 'a': act});
    }
  }

  // ---- ui ----

  TextStyle _t(double size, {FontWeight w = FontWeight.w700, Color? color}) =>
      flatCairo(fontSize: size, fontWeight: w, color: color ?? FlatColors.ink);

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: _game,
      title: 'دومينو (أونلاين)',
      backgroundColor: const Color(0xFF35C99E),
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: switch (_phase) {
          'play' => _board(),
          'over' => _over(),
          _ => _lobby(),
        },
      ),
    );
  }

  Widget _lobby() {
    final seats = widget.isHost ? _seatTable() : const <_Seat>[];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const DominoTileView(tile: DominoTile(6, 6), width: 96, height: 48),
        const SizedBox(height: 14),
        Text(
          'دومينو',
          textAlign: TextAlign.center,
          style: _t(30, w: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Text(
          'نفس قواعد الأوفلاين: ٢٨ حجر، كل واحد ٧، واللي يخلص حجره الأول يكسب. '
          '٢ لاعبين: واحد ضد واحد بمخزن. ٤ لاعبين: فريقين والزميل قدامك، '
          'من غير مخزن، واللي يعدّي بيسيب الدور.',
          textAlign: TextAlign.center,
          style: _t(14, color: FlatColors.ink.withValues(alpha: 0.75)),
        ),
        if (_note.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            _note,
            textAlign: TextAlign.center,
            style: _t(13, color: Colors.red),
          ),
        ],
        const SizedBox(height: 22),
        if (widget.isHost)
          FunkyButton(
            label: 'ابدأ اللعبة',
            accent: FlatColors.tilePastels[2],
            icon: Icons.play_arrow_rounded,
            onPressed: _hostStart,
          )
        else
          Text('مستنيين المضيف يبدأ', style: _t(15, color: FlatColors.ink)),
        if (widget.isHost && seats.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('${seats.length} لاعبين في الغرفة', style: _t(12)),
        ],
      ],
    );
  }

  Widget _board() {
    final names = _names;
    final turnName = _turn < names.length ? names[_turn] : '';
    final chain = _chain;
    return Column(
      children: [
        if (_n == 4) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _teamChip('فريقي', _score[0], FlatColors.tilePastels[2]),
              const SizedBox(width: 8),
              _teamChip('الفريق التاني', _score[1], FlatColors.tilePastels[3]),
            ],
          ),
          const SizedBox(height: 6),
        ],
        // Every other phone is a row of face-down stones at the top of the
        // table; the stones are the count, so no counter text.
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            for (var s = 0; s < names.length; s++)
              if (s != _myIndex)
                DominoHiddenHand(
                  count: s < _counts.length ? _counts[s] : 0,
                  name: _n == 4 ? names[s] : null,
                  active: s == _turn,
                  tileWidth: _n == 4 ? 15 : 20,
                ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          _myTurn ? 'دورك' : 'الدور على $turnName',
          style: _t(15, w: FontWeight.w900),
        ),
        if (_note.isNotEmpty)
          Text(
            _note,
            textAlign: TextAlign.center,
            style: _t(11, color: FlatColors.ink.withValues(alpha: 0.7)),
          ),
        const SizedBox(height: 8),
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
                // The boneyard at the side of the table, face down; it lights
                // up only when this phone has nothing to play.
                if (_stock > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Center(
                      child: DominoPile(
                        count: _stock,
                        active: _myTurn && !_hasPlay,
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
                                  onLeft:
                                      _choosing != null &&
                                          _sidesFor(_choosing!).contains('l')
                                      ? () => _act({
                                          'a': 'play',
                                          't': [_choosing!.a, _choosing!.b],
                                          's': 'l',
                                        })
                                      : null,
                                  onRight:
                                      _choosing != null &&
                                          _sidesFor(_choosing!).contains('r')
                                      ? () => _act({
                                          'a': 'play',
                                          't': [_choosing!.a, _choosing!.b],
                                          's': 'r',
                                        })
                                      : null,
                                ),
                              ),
                      ),
                      const SizedBox(height: 6),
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
                          _endChip(chain.isEmpty ? '—' : '$_leftEnd'),
                          const SizedBox(width: 4),
                          _endChip(chain.isEmpty ? '—' : '$_rightEnd'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          // Room at the bottom for the room's floating emoji pill, so it
          // never sits on top of the hand.
          padding: EdgeInsets.fromLTRB(
            10,
            8,
            10,
            58 + MediaQuery.of(context).viewPadding.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _choosing == null ? 'حجرك' : 'فين تحطها؟',
                style: _t(13, w: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              if (_choosing != null)
                _sidePicker()
              else
                LayoutBuilder(
                  builder: (context, c) {
                    final hand = _hand;
                    final n = hand.length;
                    const spacing = 6.0;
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
                        for (var i = 0; i < hand.length; i++)
                          GestureDetector(
                            key: Key('on_domino_tile_$i'),
                            onTap: () => _tapTile(hand[i]),
                            child: DominoTileView(
                              tile: hand[i],
                              width: w,
                              height: w / 2,
                              vertical: true,
                              playable:
                                  _myTurn && _sidesFor(hand[i]).isNotEmpty,
                            ),
                          ),
                      ],
                    );
                  },
                ),
              if (_myTurn && !_hasPlay && _stock > 0) ...[
                const SizedBox(height: 6),
                Text(
                  'دوس على الكومة اللي على الجنب',
                  style: _t(13, color: FlatColors.ink.withValues(alpha: 0.7)),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _sidePicker() {
    final tile = _choosing!;
    final sides = _sidesFor(tile);
    return Wrap(
      spacing: 10,
      alignment: WrapAlignment.center,
      children: [
        if (sides.contains('l'))
          FunkyButton(
            label: 'شمال ($_leftEnd)',
            accent: FlatColors.tilePastels[0],
            icon: Icons.arrow_back_rounded,
            onPressed: () => _act({
              'a': 'play',
              't': [tile.a, tile.b],
              's': 'l',
            }),
          ),
        if (sides.contains('r'))
          FunkyButton(
            label: 'يمين ($_rightEnd)',
            accent: FlatColors.tilePastels[1],
            icon: Icons.arrow_forward_rounded,
            onPressed: () => _act({
              'a': 'play',
              't': [tile.a, tile.b],
              's': 'r',
            }),
          ),
        FunkyButton(
          label: 'إلغاء',
          accent: Colors.white,
          icon: Icons.close_rounded,
          onPressed: () => setState(() => _choosing = null),
        ),
      ],
    );
  }

  Widget _teamChip(String label, int value, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: FlatColors.ink, width: 1.6),
    ),
    child: Text('$label $value', style: _t(12, w: FontWeight.w900)),
  );

  Widget _endChip(String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: FlatColors.tileWhite,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFF35C99E), width: 1.6),
    ),
    child: Text(value, style: _t(13, w: FontWeight.w900)),
  );

  Widget _over() {
    final win = (_v['win'] as num?)?.toInt();
    final names = _names;
    final pts = (_v['pts'] as num?)?.toInt() ?? 0;
    final draw = _v['draw'] == true;
    String title;
    if (win != null && win >= 0 && win < names.length) {
      title = _n == 4 ? 'فريق ${names[win]} كسب الجولة' : '${names[win]} كسب!';
    } else {
      title = 'الجولة خلصت';
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const DominoTileView(tile: DominoTile(6, 6), width: 96, height: 48),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: _t(26, w: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        if (draw)
          Text(
            'السلسلة اتقفلت ومحدش كسب',
            style: _t(13, color: FlatColors.ink.withValues(alpha: 0.7)),
          )
        else
          Text('نقاط الجولة: $pts', style: _t(14)),
        if (_n == 4) ...[
          const SizedBox(height: 8),
          Text('النتيجة: ${_score[0]} — ${_score[1]}', style: _t(14)),
        ],
        const SizedBox(height: 20),
        if (widget.isHost)
          FunkyButton(
            label: 'جولة تانية',
            accent: FlatColors.tilePastels[2],
            icon: Icons.refresh_rounded,
            onPressed: _hostAgain,
          )
        else
          Text('مستنيين المضيف يبدأ جولة جديدة', style: _t(14)),
      ],
    );
  }
}
