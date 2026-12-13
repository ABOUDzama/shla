import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/bus_complete_game.dart' show BusCompleteGame;

/// كلمة السر (أونلاين): المضيف بيعرف الكلمة السرية وبيبعتها في صورة تلميحات،
/// والباقي بيخمّنوا. أول تخمين صح بياخد النقطة.
class PasswordOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const PasswordOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<PasswordOnline> createState() => _PasswordOnlineState();
}

class _PasswordOnlineState extends State<PasswordOnline> {
  static const String _game = 'password';

  /// كلمات السر (محتوى عربي بسيط).
  static const List<String> words = [
    'شمس',
    'بحر',
    'قهوة',
    'مدرسة',
    'طيارة',
    'فرح',
    'ملعب',
    'شباك',
    'قمر',
    'ساعة',
    'مطبخ',
    'دراجة',
    'صحرا',
    'نيل',
    'قلم',
    'باب',
    'تليفون',
    'مفتاح',
    'ساندوتش',
    'مستشفى',
    'بنك',
    'جبل',
    'مطر',
    'نار',
    'سكر',
    'عسل',
    'ليمون',
    'شبشب',
    'كرسي',
    'مراية',
  ];

  final Random _rng = Random();
  String _phase = 'lobby'; // lobby, clue, results
  int _round = 1;
  String _word = '';
  final List<String> _clues = [];
  String? _winner;
  bool _guessed = false;
  final Map<String, int> _totals = {};
  final TextEditingController _ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    SocketService().socket.on('game_move', _onMove);
  }

  @override
  void dispose() {
    _ctrl.dispose();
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
        : Map<String, dynamic>.from(data as Map);
    if (move['gameName'] != _game) return;

    switch (move['type']) {
      case 'round_start':
        // The secret word never leaves the host.
        _round = (move['round'] as num?)?.toInt() ?? 1;
        _clues.clear();
        _winner = null;
        _guessed = false;
        _ctrl.clear();
        if (widget.isHost && move['word'] != null) {
          _word = move['word'].toString();
        }
        AudioService.playSuccess();
        setState(() => _phase = 'clue');
        break;
      case 'clue':
        final text = move['text']?.toString() ?? '';
        if (text.isEmpty) return;
        setState(() => _clues.add(text));
        break;
      case 'guess':
        if (!widget.isHost) return;
        final name = move['playerName']?.toString() ?? 'لاعب';
        final text = move['text']?.toString() ?? '';
        if (text.isEmpty || _winner != null) return;
        if (BusCompleteGame.normalizeForCompare(text) ==
            BusCompleteGame.normalizeForCompare(_word)) {
          _winner = name;
          _totals[name] = (_totals[name] ?? 0) + 1;
          _emit({
            'type': 'round_end',
            'winner': name,
            'word': _word,
            'totals': _totals,
          });
        }
        break;
      case 'round_end':
        _winner = move['winner']?.toString();
        _word = move['word']?.toString() ?? _word;
        if (move['totals'] is Map) {
          _totals
            ..clear()
            ..addAll(
              (move['totals'] as Map).map(
                (k, v) => MapEntry(k.toString(), (v as num).toInt()),
              ),
            );
        }
        HapticService.success();
        setState(() => _phase = 'results');
        break;
    }
  }

  // ---- Host ----

  void _hostStart() {
    if (!widget.isHost) return;
    final pool = words;
    final word = pool[_rng.nextInt(pool.length)];
    _word = word;
    _emit({'type': 'round_start', 'word': word, 'round': _round});
  }

  void _hostGiveClue(String text) {
    if (!widget.isHost) return;
    _clues.add(text);
    _emit({'type': 'clue', 'text': text});
    setState(() {});
  }

  void _hostNoWinner() {
    _emit({
      'type': 'round_end',
      'winner': null,
      'word': _word,
      'totals': _totals,
    });
  }

  // ---- Player ----

  void _sendGuess() {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _guessed) return;
    AudioService.playClick();
    setState(() => _guessed = true);
    _emit({
      'type': 'guess',
      'playerName': widget.playerName ?? 'لاعب',
      'text': text,
    });
  }

  String get _topPlayer {
    if (_totals.isEmpty) return '';
    final sorted = _totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.first.key;
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: _game,
      title: 'كلمة السر (أونلاين)',
      backgroundColor: FunkyColors.mint,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: switch (_phase) {
          'clue' => _buildClue(),
          'results' => _buildResults(),
          _ => _buildLobby(),
        },
      ),
    );
  }

  Widget _buildLobby() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🔑', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'كلمة السر',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'المضيف شايف الكلمة السرية وبيبعتها تلميحات (كلمة أو اتنين لكل تلميح)، والباقي بيخمّنوا. أول واحد يجيبها صح بياخد النقطة.',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 14,
            color: FlatColors.ink.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: 22),
        if (widget.isHost)
          FunkyButton(
            label: 'ابدأ',
            accent: FlatColors.tilePastels[2],
            icon: Icons.play_arrow_rounded,
            onPressed: _hostStart,
          )
        else
          Text(
            'مستنيين المضيف',
            style: flatCairo(fontSize: 15, color: FlatColors.ink),
          ),
      ],
    );
  }

  Widget _buildClue() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'جولة $_round',
          style: flatCairo(
            fontSize: 13,
            color: FlatColors.ink.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 10),
        if (widget.isHost)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: FlatColors.tileWhite,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: FunkyColors.mint, width: 2),
            ),
            child: Text(
              'الكلمة: $_word',
              style: flatCairo(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
          ),
        const SizedBox(height: 14),
        for (final c in _clues)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              '💡 $c',
              style: flatCairo(fontSize: 17, color: FlatColors.ink),
            ),
          ),
        const SizedBox(height: 18),
        if (widget.isHost)
          TextButton(
            onPressed: () async {
              final text = await _askClue(context);
              if (text != null && text.trim().isNotEmpty) {
                _hostGiveClue(text.trim());
              }
            },
            child: Text(
              'ابعت تلميح',
              style: flatCairo(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: FlatColors.ink,
              ),
            ),
          )
        else if (!_guessed) ...[
          TextField(
            controller: _ctrl,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: flatCairo(fontSize: 16, color: FlatColors.ink),
            decoration: InputDecoration(
              hintText: 'تخمينك...',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onSubmitted: (_) => _sendGuess(),
          ),
          const SizedBox(height: 10),
          FunkyButton(
            label: 'خمّن',
            accent: FlatColors.tilePastels[2],
            icon: Icons.send_rounded,
            onPressed: _sendGuess,
          ),
        ] else
          Text(
            'تخمينك وصل ✅',
            style: flatCairo(fontSize: 15, color: FlatColors.ink),
          ),
        if (widget.isHost) ...[
          const SizedBox(height: 12),
          TextButton(
            onPressed: _hostNoWinner,
            child: Text(
              'محدش عرف — اعرض الكلمة',
              style: flatCairo(fontSize: 13, color: FlatColors.ink),
            ),
          ),
        ],
      ],
    );
  }

  Future<String?> _askClue(BuildContext context) async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تلميح جديد', style: flatCairo(fontSize: 16)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textDirection: TextDirection.rtl,
          decoration: const InputDecoration(hintText: 'كلمة أو اتنين'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('ابعت'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return result;
  }

  Widget _buildResults() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _winner == null ? 'محدش عرف 😅' : '$_winner عرفها! 🎉',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'الكلمة كانت: $_word',
          style: flatCairo(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 16),
        for (final e
            in (_totals.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value))))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              '${e.key}: ${e.value}',
              style: flatCairo(fontSize: 15, color: FlatColors.ink),
            ),
          ),
        const SizedBox(height: 18),
        if (widget.isHost)
          FunkyButton(
            label: 'كلمة جديدة',
            accent: FlatColors.tilePastels[2],
            icon: Icons.refresh_rounded,
            onPressed: () {
              setState(() => _round += 1);
              _hostStart();
            },
          ),
      ],
    );
  }
}
