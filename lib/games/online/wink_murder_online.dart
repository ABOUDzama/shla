import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';

/// الغمّاز (أونلاين): الأدوار بتتوزع في السر عن طريق `__to` — كل لاعب بيوصله
/// دوره لوحده، والمضيف هو الوحيد اللي عارف مين الغمّاز ومين المحقق.
/// الغمّاز بيغمز ضحيته من موبايله (الحركة بتروح للمضيف بس، والمضيف بيبلّغ
/// الضحية لوحدها)، والضحية بتعلن موتها للكل. المحقق عنده 3 اتهامات.
class WinkMurderOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const WinkMurderOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<WinkMurderOnline> createState() => _WinkMurderOnlineState();
}

class _WinkMurderOnlineState extends State<WinkMurderOnline> {
  static const String _game = 'wink_murder';
  final Random _rng = Random();

  String _phase = 'lobby'; // lobby, role, play, over
  String _myRole = '';
  bool _roleSeen = false;
  bool _winked = false;
  String _winner = '';
  String _reason = '';
  String _note = '';
  String _detective = '';
  int _accusationsLeft = 3;
  final List<String> _alive = [];
  final List<String> _order = [];

  // Host-only secrets.
  String _hostWinker = '';
  String _hostDetective = '';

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

  /// A one-level copy of a move, so applying it locally cannot alias the
  /// host's own state: a handler that clears a map or list before refilling it
  /// from the move would otherwise wipe the very data it is reading.
  Map<String, dynamic> _ownMove(Map<String, dynamic> moveData) => {
        for (final e in moveData.entries)
          e.key: e.value is Map
              ? Map<String, dynamic>.from(e.value as Map)
              : e.value is List
                  ? List<dynamic>.from(e.value as List)
                  : e.value,
      };

  String? _socketIdOf(String name) {
    for (final p in widget.roomPlayers ?? const []) {
      if (p is Map && p['name']?.toString() == name) {
        final id = p['id'];
        if (id is String && id.isNotEmpty) return id;
      }
    }
    return null;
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

  void _emitToHost(Map<String, dynamic> moveData) {
    final id = _hostSocketId();
    if (id == null) return;
    moveData['gameName'] = _game;
    moveData['__to'] = id;
    SocketService().sendGameMove(widget.roomCode, moveData);
  }

  void _emitToPlayer(String name, Map<String, dynamic> moveData) {
    final id = _socketIdOf(name);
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
      case 'role':
        _myRole = move['role']?.toString() ?? '';
        _roleSeen = false;
        _winked = false;
        AudioService.playSuccess();
        setState(() => _phase = 'role');
        break;
      case 'state':
        _detective = move['detective']?.toString() ?? '';
        _accusationsLeft = (move['accusationsLeft'] as num?)?.toInt() ?? 3;
        _alive
          ..clear()
          ..addAll(
              (move['alive'] as List?)?.map((e) => e.toString()) ?? const []);
        _note = move['note']?.toString() ?? '';
        _winked = move['winked'] == true;
        // A role arrives first and the player leaves that screen himself;
        // only a player with no role at all falls straight to the table.
        if (_phase == 'lobby' && _myRole.isEmpty) _phase = 'play';
        setState(() {});
        break;
      case 'kill':
        if (!widget.isHost) return;
        final target = move['target']?.toString() ?? '';
        if (target.isEmpty || !_alive.contains(target)) return;
        if (target == _hostWinker) return;
        _note = 'حد اتعمزله 😉';
        _emitToPlayer(target, {'type': 'winked'});
        _hostBroadcast(note: _note);
        break;
      case 'winked':
        _winked = true;
        HapticService.success();
        setState(() {});
        break;
      case 'died':
        if (!widget.isHost) return;
        final who = move['playerName']?.toString() ?? '';
        if (who.isEmpty || !_alive.contains(who)) return;
        _alive.remove(who);
        if (_alive.length <= 2) {
          _winner = 'winker';
          _reason = 'الغمّاز قضى على الشلة كلها!';
          _emit({
            'type': 'game_over',
            'winner': _winner,
            'reason': _reason,
            'alive': List<String>.from(_alive),
          });
          return;
        }
        _note = '$who مات 💀';
        _hostBroadcast(note: _note);
        break;
      case 'accuse':
        if (!widget.isHost) return;
        final target = move['target']?.toString() ?? '';
        if (target.isEmpty || !_alive.contains(target)) return;
        if (target == _hostWinker) {
          _winner = 'group';
          _reason = 'المحقق مسك الغمّاز!';
          _emit({
            'type': 'game_over',
            'winner': _winner,
            'reason': _reason,
            'alive': List<String>.from(_alive),
            'winker': _hostWinker,
          });
          return;
        }
        _accusationsLeft--;
        if (_accusationsLeft <= 0) {
          _winner = 'winker';
          _reason = 'المحقق خلّص اتهاماته والغمّاز هرب!';
          _emit({
            'type': 'game_over',
            'winner': _winner,
            'reason': _reason,
            'alive': List<String>.from(_alive),
            'winker': _hostWinker,
          });
          return;
        }
        _note = '$target بريء.. فاضل $_accusationsLeft اتهامات';
        _hostBroadcast(note: _note);
        break;
      case 'game_over':
        _winner = move['winner']?.toString() ?? '';
        _reason = move['reason']?.toString() ?? '';
        _alive
          ..clear()
          ..addAll(
              (move['alive'] as List?)?.map((e) => e.toString()) ?? const []);
        AudioService.playWinVoice();
        setState(() => _phase = 'over');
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
    if (names.isEmpty) names.addAll(['لاعب 1', 'لاعب 2', 'لاعب 3', 'لاعب 4']);
    return names;
  }

  void _hostBroadcast({String note = ''}) {
    _emit({
      'type': 'state',
      'detective': _hostDetective,
      'accusationsLeft': _accusationsLeft,
      'alive': List<String>.from(_alive),
      'note': note,
    });
  }

  // ---- Host ----

  void _hostStart() {
    if (!widget.isHost) return;
    final names = _allNames();
    _order
      ..clear()
      ..addAll(names);
    _alive
      ..clear()
      ..addAll(names);
    _accusationsLeft = 3;
    _winner = '';
    _reason = '';

    final w = _rng.nextInt(names.length);
    var d = _rng.nextInt(names.length);
    while (d == w) {
      d = _rng.nextInt(names.length);
    }
    _hostWinker = names[w];
    _hostDetective = names[d];

    // كل لاعب بياخد دوره لوحده.
    for (final n in names) {
      final role = n == _hostWinker
          ? 'الغمّاز 😉'
          : n == _hostDetective
              ? 'المحقق 🕵️'
              : 'ضحية 😊';
      if (n == widget.playerName && widget.isHost) {
        _myRole = role;
        _roleSeen = false;
        setState(() => _phase = 'role');
      } else {
        _emitToPlayer(n, {'type': 'role', 'role': role});
      }
    }
    _hostBroadcast(note: 'المحقق أعلن نفسه: $_hostDetective');
  }

  // ---- Player ----

  bool get _isWinker => _myRole.startsWith('الغمّاز');
  bool get _isDetective => _myRole.startsWith('المحقق');
  void _wink(String target) {
    if (!_isWinker || _phase != 'play' || target == widget.playerName) return;
    AudioService.playClick();
    if (widget.isHost) {
      if (!_alive.contains(target)) return;
      _note = 'حد اتعمزله 😉';
      _emitToPlayer(target, {'type': 'winked'});
      _hostBroadcast(note: _note);
    } else {
      _emitToHost({'type': 'kill', 'target': target});
      setState(() => _note = 'غمزت $target 😉');
    }
  }

  void _die() {
    if (!_winked) return;
    AudioService.playClick();
    setState(() => _winked = false);
    if (widget.isHost) {
      _alive.remove(widget.playerName);
      if (_alive.length <= 2) {
        _emit({
          'type': 'game_over',
          'winner': 'winker',
          'reason': 'الغمّاز قضى على الشلة كلها!',
          'alive': List<String>.from(_alive),
        });
        return;
      }
      _note = '${widget.playerName} مات 💀';
      _hostBroadcast(note: _note);
    } else {
      _emit({'type': 'died', 'playerName': widget.playerName ?? 'لاعب'});
    }
  }

  void _accuse(String target) {
    if (!_isDetective || _phase != 'play' || _accusationsLeft <= 0) return;
    AudioService.playClick();
    if (widget.isHost) {
      if (target == _hostWinker) {
        _emit({
          'type': 'game_over',
          'winner': 'group',
          'reason': 'المحقق مسك الغمّاز!',
          'alive': List<String>.from(_alive),
          'winker': _hostWinker,
        });
        return;
      }
      _accusationsLeft--;
      if (_accusationsLeft <= 0) {
        _emit({
          'type': 'game_over',
          'winner': 'winker',
          'reason': 'المحقق خلّص اتهاماته والغمّاز هرب!',
          'alive': List<String>.from(_alive),
          'winker': _hostWinker,
        });
        return;
      }
      _note = '$target بريء.. فاضل $_accusationsLeft اتهامات';
      _hostBroadcast(note: _note);
    } else {
      _emit({'type': 'accuse', 'target': target});
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: _game,
      title: '😉 الغمّاز (أونلاين)',
      backgroundColor: FunkyColors.violet,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: switch (_phase) {
          'role' => _buildRole(),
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
        const Text('😉', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'الغمّاز',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'كل واحد بياخد دوره في السر على موبايله: غمّاز، محقق، أو ضحية. المحقق بيعلن نفسه، والغمّاز بيغمز ضحاياه من موبايله. المحقق عنده 3 اتهامات.',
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

  Widget _buildRole() {
    final desc = _isWinker
        ? 'اقتلهم بالغمز واحد واحد.. من غير ما المحقق يمسكك!'
        : _isDetective
            ? 'أعلن نفسك للكل، وراقب العيون.. عندك 3 اتهامات تمسك بيهم الغمّاز!'
            : 'طالع الناس.. لو وصلك إن حد غمزلك، استنى ثواني ومُت بدراما.';
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'دورك',
          style: flatCairo(
            fontSize: 14,
            color: FlatColors.ink.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: FlatColors.border),
          ),
          child: Column(
            children: [
              Text(
                _myRole,
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                desc,
                textAlign: TextAlign.center,
                style: flatCairo(fontSize: 14, color: FlatColors.ink),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FunkyButton(
          label: 'تمام، شفت دوري',
          accent: FlatColors.tilePastels[2],
          icon: Icons.visibility_rounded,
          onPressed: () => setState(() {
            _roleSeen = true;
            _phase = 'play';
          }),
        ),
        const SizedBox(height: 10),
        Text(
          _roleSeen ? '' : 'الدور سر بينك وبين نفسك',
          style: flatCairo(
            fontSize: 12,
            color: FlatColors.ink.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }

  Widget _buildPlay() {
    return SingleChildScrollView(
      child: Column(
        children: [
          Text(
            'المحقق: $_detective — فاضل $_accusationsLeft اتهامات',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: FlatColors.ink,
            ),
          ),
          if (_note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _note,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 13,
                color: FlatColors.ink.withValues(alpha: 0.7),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (_winked) ...[
            Text(
              'اتغمزلك! 😵',
              style: flatCairo(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: FunkyColors.coral,
              ),
            ),
            const SizedBox(height: 10),
            FunkyButton(
              label: 'مُت 💀',
              accent: FunkyColors.coral,
              icon: Icons.dangerous_rounded,
              onPressed: _die,
            ),
            const SizedBox(height: 16),
          ],
          for (final n in _alive)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(
                width: double.infinity,
                child: _isWinker && n != widget.playerName
                    ? FunkyButton(
                        label: 'غمز $n 😉',
                        accent: FunkyColors.coral,
                        onPressed: () => _wink(n),
                      )
                    : _isDetective && n != widget.playerName
                        ? FunkyButton(
                            label: 'اتهم $n 🕵️',
                            accent: FlatColors.tilePastels[3],
                            onPressed: () => _accuse(n),
                          )
                        : Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: FlatColors.border),
                            ),
                            child: Text(
                              n == widget.playerName ? '$n (انت)' : n,
                              style: flatCairo(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: FlatColors.ink,
                              ),
                            ),
                          ),
              ),
            ),
          if (_isWinker || _isDetective) ...[
            const SizedBox(height: 8),
            Text(
              _isWinker
                  ? 'اضغط على اسم الضحية اللي عايز تغمزلها'
                  : 'اضغط على اسم اللي شاكك فيه',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 12,
                color: FlatColors.ink.withValues(alpha: 0.6),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOver() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _winner == 'group' ? '🕵️' : '😉',
          style: const TextStyle(fontSize: 70),
        ),
        const SizedBox(height: 10),
        Text(
          _winner == 'group' ? 'الشلة كسبت!' : 'الغمّاز كسب!',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _reason,
          textAlign: TextAlign.center,
          style: flatCairo(fontSize: 15, color: FlatColors.ink),
        ),
      ],
    );
  }
}
