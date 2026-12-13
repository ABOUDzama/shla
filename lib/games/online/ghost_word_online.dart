import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/ghost_word_game.dart';

/// كلمة عالحبل (أونلاين): كل لاعب بيضيف حرف على الكلمة بالدور، وممنوع تكمل
/// كلمة حقيقية. اللي بيكمّل كلمة بيخسر قلب، واللي قلوبهم تخلص بيخرج.
class GhostWordOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const GhostWordOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<GhostWordOnline> createState() => _GhostWordOnlineState();
}

class _GhostWordOnlineState extends State<GhostWordOnline> {
  static const String _game = 'ghost_word';
  static const int _startLives = 3;

  static const List<String> _letters = [
    'ا',
    'ب',
    'ت',
    'ث',
    'ج',
    'ح',
    'خ',
    'د',
    'ذ',
    'ر',
    'ز',
    'س',
    'ش',
    'ص',
    'ض',
    'ط',
    'ظ',
    'ع',
    'غ',
    'ف',
    'ق',
    'ك',
    'ل',
    'م',
    'ن',
    'ه',
    'و',
    'ي',
  ];

  String _phase = 'lobby'; // lobby, play, over
  String _fragment = '';
  String _turn = '';
  String _note = '';
  String _winner = '';
  final Map<String, int> _lives = {};
  final List<String> _out = [];
  final List<String> _order = [];
  Set<String>? _words;

  Set<String> get _dict => _words ??= GhostWordGame.knownWords();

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
    // The server relays a move to everyone except its sender, so a host would
    // never see its own state changes. Apply it locally first, exactly the way
    // guests apply it when it arrives.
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

  void _onMove(dynamic data) {
    if (!mounted) return;
    final move = (data is Map && data['moveData'] != null)
        ? Map<String, dynamic>.from(data['moveData'])
        : Map<String, dynamic>.from(data);
    if (move['gameName'] != _game) return;

    switch (move['type']) {
      case 'state':
        _fragment = move['fragment']?.toString() ?? '';
        _turn = move['turn']?.toString() ?? '';
        _note = move['note']?.toString() ?? '';
        if (move['lives'] is Map) {
          _lives
            ..clear()
            ..addAll(
              (move['lives'] as Map).map(
                (k, v) => MapEntry(k.toString(), (v as num).toInt()),
              ),
            );
        }
        _out
          ..clear()
          ..addAll(
            (move['out'] as List?)?.map((e) => e.toString()) ?? const [],
          );
        AudioService.playClick();
        setState(() => _phase = 'play');
        break;
      case 'letter':
        if (!widget.isHost) return;
        _hostLetter(
          move['playerName']?.toString() ?? 'لاعب',
          move['letter']?.toString() ?? '',
        );
        break;
      case 'game_over':
        _winner = move['winner']?.toString() ?? '';
        if (move['lives'] is Map) {
          _lives
            ..clear()
            ..addAll(
              (move['lives'] as Map).map(
                (k, v) => MapEntry(k.toString(), (v as num).toInt()),
              ),
            );
        }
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
    if (names.isEmpty) names.addAll(['لاعب 1', 'لاعب 2']);
    return names;
  }

  // ---- Host ----

  void _hostStart() {
    if (!widget.isHost) return;
    final names = _allNames();
    _order
      ..clear()
      ..addAll(names);
    _lives
      ..clear()
      ..addAll({for (final n in names) n: _startLives});
    _out.clear();
    _fragment = '';
    _turn = _order.first;
    _note = 'ابدأوا بحرف.. وممنوع تكمّلوا كلمة!';
    _hostBroadcast();
  }

  void _hostBroadcast() {
    _emit({
      'type': 'state',
      'fragment': _fragment,
      'turn': _turn,
      'note': _note,
      'lives': _lives,
      'out': _out,
    });
  }

  String _nextAlive(String from) {
    if (_order.isEmpty) return '';
    var i = _order.indexOf(from);
    if (i < 0) i = 0;
    for (var step = 1; step <= _order.length; step++) {
      final cand = _order[(i + step) % _order.length];
      if (!_out.contains(cand)) return cand;
    }
    return '';
  }

  void _hostLetter(String name, String letter) {
    if (!widget.isHost) return;
    if (_phase != 'play' && _phase != 'lobby') return;
    if (name != _turn || _out.contains(name)) return;
    if (!_letters.contains(letter)) return;

    final next = _fragment + letter;
    final norm = GhostWordGame.norm(next);

    // ممنوع تكمل كلمة حقيقية: لو كمّلت، اللاعب بيخسر قلب.
    if (GhostWordGame.isCompleteWord(next, _dict)) {
      _lives[name] = (_lives[name] ?? _startLives) - 1;
      _note = '$name كمّل "$next" وخسر قلب 💔';
      HapticService.success();
      if ((_lives[name] ?? 0) <= 0) {
        _out.add(name);
        _note = '$name خرج من اللعبة 💀';
      }
      _fragment = '';
      if (_out.length >= _order.length - 1) {
        final alive = _order.where((n) => !_out.contains(n)).toList();
        _winner = alive.isEmpty ? '' : alive.first;
        _emit({'type': 'game_over', 'winner': _winner, 'lives': _lives});
        setState(() => _phase = 'over');
        return;
      }
      _turn = _nextAlive(name);
      _hostBroadcast();
      return;
    }

    // الحروف لازم تفضل بداية كلمة موجودة (بعد 3 حروف على الأقل).
    if (norm.length >= 3) {
      final ok = _dict.any((w) => GhostWordGame.startsWithFragment(w, next));
      if (!ok) {
        _note = '"$next" مش بداية كلمة.. جرّب حرف تاني';
        _hostBroadcast();
        return;
      }
    }

    _fragment = next;
    _note = '$name كتب "$letter"';
    _turn = _nextAlive(name);
    _hostBroadcast();
  }

  // ---- Player ----

  void _pick(String letter) {
    if (_phase != 'play') return;
    if (_turn != (widget.playerName ?? '')) return;
    if (_out.contains(widget.playerName)) return;
    AudioService.playClick();
    _emit({
      'type': 'letter',
      'playerName': widget.playerName ?? 'لاعب',
      'letter': letter,
    });
  }

  bool get _myTurn =>
      _phase == 'play' &&
      _turn == (widget.playerName ?? '') &&
      !_out.contains(widget.playerName);

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: _game,
      title: 'كلمة عالحبل (أونلاين)',
      backgroundColor: FunkyColors.mint,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(20),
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
        const Text('👻', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'كلمة عالحبل',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'كل واحد بيضيف حرف على الكلمة بالدور. ممنوع تكمّل كلمة حقيقية: اللي يكمّلها بيخسر قلب من ٣ قلوب، واللي قلوبه تخلص بيخرج.',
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
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: FlatColors.border),
          ),
          child: Column(
            children: [
              Text(
                _fragment.isEmpty ? '—' : _fragment,
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _myTurn ? 'دورك انت 👇' : 'دور $_turn',
                style: flatCairo(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: FlatColors.ink.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_note.isNotEmpty)
          Text(
            _note,
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 13,
              color: FlatColors.ink.withValues(alpha: 0.7),
            ),
          ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final e in _lives.entries)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: FlatColors.tileWhite,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: _out.contains(e.key)
                        ? FlatColors.border
                        : FunkyColors.coral,
                  ),
                ),
                child: Text(
                  '${e.key} ${_out.contains(e.key) ? '💀' : '❤️' * e.value.clamp(0, 3)}',
                  style: flatCairo(fontSize: 12, color: FlatColors.ink),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (_myTurn)
          Expanded(
            child: SingleChildScrollView(
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final l in _letters)
                    GestureDetector(
                      onTap: () => _pick(l),
                      child: Container(
                        width: 46,
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: FlatColors.tileWhite,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: FlatColors.border),
                        ),
                        child: Text(
                          l,
                          style: flatCairo(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: FlatColors.ink,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          )
        else
          Text(
            'مستنيين دورك...',
            style: flatCairo(
              fontSize: 12,
              color: FlatColors.ink.withValues(alpha: 0.6),
            ),
          ),
      ],
    );
  }

  Widget _buildOver() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🏆', style: TextStyle(fontSize: 70)),
        const SizedBox(height: 10),
        Text(
          _winner.isEmpty ? 'خلصنا!' : '$_winner كسب اللعبة!',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 14),
        for (final e in _lives.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              '${e.key}: ${_out.contains(e.key) ? 'خرج 💀' : '${e.value} قلوب ❤️'}',
              style: flatCairo(fontSize: 15, color: FlatColors.ink),
            ),
          ),
      ],
    );
  }
}
