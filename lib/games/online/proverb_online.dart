import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/bus_complete_game.dart' show BusCompleteGame;
import '../offline/proverb_game.dart';

/// أكمل المثل (أونلاين): المضيف بيعرض أول المثل، الكل بيكتب باقيه، وأول
/// إجابة صح بتاخد النقطة. المقارنة بتتعمل عند المضيف عشان محدش يشوف الإجابة.
class ProverbOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const ProverbOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<ProverbOnline> createState() => _ProverbOnlineState();
}

class _ProverbOnlineState extends State<ProverbOnline> {
  static const String _game = 'proverb';
  final Random _rng = Random();

  String _phase = 'lobby'; // lobby, answering, results, over
  int _round = 0;
  int _totalRounds = 10;
  String _start = '';
  String _answer = '';
  String? _winner;
  bool _submitted = false;
  final Map<String, int> _totals = {};
  final List<int> _used = [];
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
        : Map<String, dynamic>.from(data);
    if (move['gameName'] != _game) return;

    switch (move['type']) {
      case 'round_start':
        _start = move['start']?.toString() ?? '';
        _round = (move['round'] as num?)?.toInt() ?? 1;
        _totalRounds = (move['totalRounds'] as num?)?.toInt() ?? 10;
        _winner = null;
        _submitted = false;
        _ctrl.clear();
        AudioService.playSuccess();
        setState(() => _phase = 'answering');
        break;
      case 'answer':
        if (!widget.isHost) return;
        final name = move['playerName']?.toString() ?? 'لاعب';
        final text = move['text']?.toString() ?? '';
        if (text.isEmpty || _winner != null) return;
        if (BusCompleteGame.normalizeForCompare(text) ==
            BusCompleteGame.normalizeForCompare(_answer)) {
          _winner = name;
          _totals[name] = (_totals[name] ?? 0) + 1;
          _emit({
            'type': 'round_end',
            'winner': name,
            'answer': _answer,
            'totals': _totals,
            'round': _round,
          });
        }
        break;
      case 'round_end':
        _winner = move['winner']?.toString();
        _answer = move['answer']?.toString() ?? '';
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
      case 'game_over':
        if (move['totals'] is Map) {
          _totals
            ..clear()
            ..addAll(
              (move['totals'] as Map).map(
                (k, v) => MapEntry(k.toString(), (v as num).toInt()),
              ),
            );
        }
        AudioService.playWinVoice();
        setState(() => _phase = 'over');
        break;
    }
  }

  // ---- Host ----

  void _hostStartRound() {
    if (!widget.isHost) return;
    int idx;
    do {
      idx = _rng.nextInt(ProverbGame.proverbsForGame.length);
    } while (_used.contains(idx) && _used.length < ProverbGame.proverbsForGame.length);
    _used.add(idx);
    final p = ProverbGame.proverbsForGame[idx];
    _answer = p.end;
    _winner = null;
    _emit({
      'type': 'round_start',
      'start': p.start,
      'round': _round + 1,
      'totalRounds': _totalRounds,
    });
  }

  void _hostNoWinner() {
    if (!widget.isHost) return;
    _emit({
      'type': 'round_end',
      'winner': null,
      'answer': _answer,
      'totals': _totals,
      'round': _round,
    });
  }

  void _hostNext() {
    if (!widget.isHost) return;
    if (_round >= _totalRounds) {
      _emit({'type': 'game_over', 'totals': _totals});
      return;
    }
    _hostStartRound();
  }

  // ---- Player ----

  void _submit() {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _submitted) return;
    AudioService.playClick();
    setState(() => _submitted = true);
    _emit({
      'type': 'answer',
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
      title: 'أكمل المثل (أونلاين)',
      backgroundColor: FunkyColors.lime,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: switch (_phase) {
          'answering' => _buildAnswering(),
          'results' => _buildResults(),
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
        const Text('📜', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'أكمل المثل',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'المضيف بيعرض أول المثل، وكل واحد يكتب باقيه. أول واحد يكتبه صح بياخد النقطة.',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 14,
            color: FlatColors.ink.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: 22),
        if (widget.isHost)
          FunkyButton(
            label: 'ابدأ الجولة',
            accent: FlatColors.tilePastels[2],
            icon: Icons.play_arrow_rounded,
            onPressed: _hostStartRound,
          )
        else
          Text(
            'مستنيين المضيف يبدأ',
            style: flatCairo(fontSize: 15, color: FlatColors.ink),
          ),
      ],
    );
  }

  Widget _buildAnswering() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'الجولة $_round من $_totalRounds',
          style: flatCairo(
            fontSize: 13,
            color: FlatColors.ink.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: FlatColors.border),
          ),
          child: Text(
            _start,
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 18),
        if (!_submitted) ...[
          TextField(
            controller: _ctrl,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: flatCairo(fontSize: 16, color: FlatColors.ink),
            decoration: InputDecoration(
              hintText: 'اكتب باقي المثل...',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          FunkyButton(
            label: 'ابعت',
            accent: FlatColors.tilePastels[2],
            icon: Icons.send_rounded,
            onPressed: _submit,
          ),
        ] else
          Text(
            'إجابتك وصلت ✅ مستنيين الباقي',
            style: flatCairo(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: FlatColors.ink,
            ),
          ),
        if (widget.isHost) ...[
          const SizedBox(height: 16),
          TextButton(
            onPressed: _hostNoWinner,
            child: Text(
              'محدش عرف — اعرض الإجابة',
              style: flatCairo(fontSize: 13, color: FlatColors.ink),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildResults() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _winner == null ? 'محدش جاوب صح 😅' : '$_winner عرفها! 🎉',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: FlatColors.border),
          ),
          child: Column(
            children: [
              Text(
                _start,
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontSize: 15,
                  color: FlatColors.ink.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _answer,
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink,
                ),
              ),
            ],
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
        const SizedBox(height: 20),
        if (widget.isHost)
          FunkyButton(
            label: _round >= _totalRounds
                ? 'النتيجة النهائية'
                : 'الجولة الجاية',
            accent: FlatColors.tilePastels[2],
            icon: Icons.skip_next_rounded,
            onPressed: _hostNext,
          )
        else
          Text(
            'مستنيين المضيف',
            style: flatCairo(fontSize: 14, color: FlatColors.ink),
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
          _topPlayer.isEmpty ? 'خلصنا!' : '$_topPlayer كسب!',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 14),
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
      ],
    );
  }
}
