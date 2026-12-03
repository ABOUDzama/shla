import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../offline/ludo_board.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/ludo_logic.dart';

/// لودو (أونلاين): نفس محرك الأوفلاين (LudoGame) بالحرف. المضيف هو الحكم:
/// بيولّد النرد، بيتحقق من النقلات، وبيوزّع الحالة على الغرفة.
class LudoOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const LudoOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<LudoOnline> createState() => _LudoOnlineState();
}

class _LudoOnlineState extends State<LudoOnline> {
  static const String _game = 'ludo';

  String _phase = 'lobby'; // lobby, play, over
  int _seat = -1;
  int _current = 0;
  int? _dice;
  int _winner = -1;
  List<String> _names = [];
  List<List<int>> _tokens = [];
  List<int> _legal = [];
  String _note = '';

  LudoGame? _board;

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
        _names =
            (move['names'] as List?)?.map((e) => e.toString()).toList() ??
            const [];
        _tokens =
            (move['tokens'] as List?)
                ?.map(
                  (p) => (p as List).map((t) => (t as num).toInt()).toList(),
                )
                .toList() ??
            const [];
        _current = (move['current'] as num?)?.toInt() ?? 0;
        _dice = (move['dice'] as num?)?.toInt();
        _winner = (move['winner'] as num?)?.toInt() ?? -1;
        _legal =
            (move['legal'] as List?)?.map((e) => (e as num).toInt()).toList() ??
            const [];
        _note = move['note']?.toString() ?? '';
        _seat = _names.indexOf(widget.playerName ?? '');
        if (_winner >= 0) {
          AudioService.playWinVoice();
          setState(() => _phase = 'over');
        } else {
          AudioService.playClick();
          setState(() => _phase = 'play');
        }
        break;
      case 'roll':
        if (!widget.isHost) return;
        _hostRoll();
        break;
      case 'move':
        if (!widget.isHost) return;
        _hostMove((move['token'] as num?)?.toInt() ?? -1);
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
    final seats = names.length.clamp(2, 4);
    _board = LudoGame(playerCount: seats);
    _names = names.take(seats).toList();
    _hostPublish(note: 'ارمي النرد');
  }

  void _hostPublish({String note = ''}) {
    final g = _board;
    if (g == null) return;
    _emit({
      'type': 'state',
      'names': List<String>.from(_names),
      'tokens': [for (final p in g.tokens) List<int>.from(p)],
      'current': g.currentPlayer,
      'dice': g.dice,
      'winner': g.winner ?? -1,
      'legal': g.dice == null ? <int>[] : g.legalMoves(),
      'note': note,
    });
  }

  void _hostRoll() {
    final g = _board;
    if (g == null || g.isOver || g.dice != null) return;
    final v = g.rollDice();
    _hostPublish(note: 'النرد: $v');
    // No legal move: the engine has already passed the turn.
    if (g.dice == null) _hostPublish(note: 'مفيش نقلة، الدور عدّى');
  }

  void _hostMove(int token) {
    final g = _board;
    if (g == null || g.isOver) return;
    final ok = g.moveToken(token);
    if (!ok) return;
    _hostPublish(note: g.isOver ? '${_names[g.winner!]} كسب! 🏆' : '');
  }

  // ---- Player ----

  bool get _myTurn =>
      _phase == 'play' && _seat >= 0 && _seat == _current && _winner < 0;

  void _roll() {
    if (!_myTurn || _dice != null) return;
    AudioService.playClick();
    if (widget.isHost) {
      _hostRoll();
    } else {
      _emitToHost({'type': 'roll'});
    }
  }

  void _move(int token) {
    if (!_myTurn || !_legal.contains(token)) return;
    AudioService.playClick();
    if (widget.isHost) {
      _hostMove(token);
    } else {
      _emitToHost({'type': 'move', 'token': token});
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: _game,
      title: '🎲 لودو (أونلاين)',
      backgroundColor: FunkyColors.amber,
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
        const Text('🎲', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'لودو',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'نفس قواعد الأوفلاين: ارمي النرد، طلّع قطعك من البيت، ولف بيهم لحد ما توصل. الستة بتديك دور تاني.',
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
            child: LayoutBuilder(
              builder: (context, c) {
                final side = c.maxWidth < c.maxHeight
                    ? c.maxWidth
                    : c.maxHeight;
                return SizedBox(
                  width: side,
                  height: side,
                  child: LudoBoard(
                    tokens: _tokens,
                    playerCount: _names.isEmpty ? 2 : _names.length,
                    currentPlayer: _current,
                    seatLabel: (seat) =>
                        seat < _names.length ? _names[seat] : '',
                    legal: _myTurn ? _legal : const <int>[],
                    onTokenTap: _myTurn ? _move : null,
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_myTurn && _dice == null)
              FunkyButton(
                label: 'ارمي النرد 🎲',
                accent: FunkyColors.coral,
                onPressed: _roll,
              )
            else
              Text(
                _dice == null ? 'مستنيين الرمية' : 'النرد: $_dice',
                style: flatCairo(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_myTurn && _legal.isNotEmpty)
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final t in _legal)
                FunkyButton(
                  label: 'قطعة ${t + 1}',
                  accent: FlatColors.tilePastels[2],
                  onPressed: () => _move(t),
                ),
            ],
          ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 10,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < _names.length; i++)
              Text(
                '${_names[i]}: ${i < _tokens.length ? _tokens[i].where((s) => s == LudoGame.finished).length : 0}/4',
                style: flatCairo(fontSize: 12, color: FlatColors.ink),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildOver() {
    final name = _winner >= 0 && _winner < _names.length ? _names[_winner] : '';
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🏆', style: TextStyle(fontSize: 70)),
        const SizedBox(height: 10),
        Text(
          name.isEmpty ? 'خلصنا!' : '$name كسب اللودو!',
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

/// Board: a 52-square ring with four coloured home zones and home columns.
