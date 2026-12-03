import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/ai_real_data.dart';
import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';

/// حقيقي ولا AI (أونلاين): صورة واحدة على شاشة الكل، وكل واحد يصوّت حقيقية
/// ولا متولّدة بالذكاء الاصطناعي. الحقيقة عند المضيف بس.
class AiRealOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const AiRealOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<AiRealOnline> createState() => _AiRealOnlineState();
}

class _AiRealOnlineState extends State<AiRealOnline> {
  static const String _game = 'ai_real';

  final Random _rng = Random();
  String _phase = 'lobby'; // lobby, voting, results
  int _round = 1;
  int _totalRounds = 8;
  String _asset = '';
  bool _isReal = true;
  bool? _myVote;
  final Map<String, int> _totals = {};
  final Map<String, bool> _votes = {}; // host: name -> guessed real
  final List<int> _used = [];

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

  List<String> get _names {
    final out = <String>{};
    for (final p in widget.roomPlayers ?? const []) {
      if (p is Map) {
        final n = p['name']?.toString();
        if (n != null && n.isNotEmpty) out.add(n);
      }
    }
    if (widget.playerName != null) out.add(widget.playerName!);
    return out.toList();
  }

  int _playerCount() => _names.length < 2 ? 2 : _names.length;

  void _onMove(dynamic data) {
    if (!mounted) return;
    final move = (data is Map && data['moveData'] != null)
        ? Map<String, dynamic>.from(data['moveData'])
        : Map<String, dynamic>.from(data as Map);
    if (move['gameName'] != _game) return;

    switch (move['type']) {
      case 'round_start':
        _asset = move['asset']?.toString() ?? '';
        _round = (move['round'] as num?)?.toInt() ?? 1;
        _totalRounds = (move['totalRounds'] as num?)?.toInt() ?? 8;
        _myVote = null;
        _votes.clear();
        if (widget.isHost && move['isReal'] != null) {
          _isReal = move['isReal'] == true;
        }
        AudioService.playSuccess();
        setState(() => _phase = 'voting');
        break;
      case 'vote':
        if (!widget.isHost) return;
        final name = move['playerName']?.toString() ?? 'لاعب';
        _votes[name] = move['real'] == true;
        setState(() {});
        if (_votes.length >= _playerCount()) _hostReveal();
        break;
      case 'round_end':
        _isReal = move['isReal'] == true;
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

  void _hostStart() {
    if (!widget.isHost) return;
    int idx;
    do {
      idx = _rng.nextInt(aiRealItems.length);
    } while (_used.contains(idx) && _used.length < aiRealItems.length);
    _used.add(idx);
    final item = aiRealItems[idx];
    _asset = item['asset'] as String;
    _isReal = item['isAI'] != true;
    _votes.clear();
    _emit({
      'type': 'round_start',
      'asset': _asset,
      'isReal': _isReal,
      'round': _round,
      'totalRounds': _totalRounds,
    });
  }

  void _hostReveal() {
    if (!widget.isHost) return;
    final next = Map<String, int>.from(_totals);
    _votes.forEach((name, guess) {
      if (guess == _isReal) next[name] = (next[name] ?? 0) + 1;
    });
    _totals
      ..clear()
      ..addAll(next);
    _emit({'type': 'round_end', 'isReal': _isReal, 'totals': _totals});
  }

  void _hostNext() {
    if (!widget.isHost) return;
    if (_round >= _totalRounds) {
      _emit({'type': 'game_over', 'totals': _totals});
      return;
    }
    setState(() => _round += 1);
    _hostStart();
  }

  // ---- Player ----

  void _vote(bool real) {
    if (_myVote != null) return;
    AudioService.playClick();
    setState(() => _myVote = real);
    _emit({
      'type': 'vote',
      'playerName': widget.playerName ?? 'لاعب',
      'real': real,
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
      title: '🤖 حقيقي ولا AI (أونلاين)',
      backgroundColor: FunkyColors.violet,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: switch (_phase) {
          'voting' => _buildVoting(),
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
        const Text('🤖', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'حقيقي ولا AI',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'صورة واحدة على شاشة الكل: حقيقية ولا متولّدة بالذكاء الاصطناعي؟ كل واحد يصوّت، وكل تصويت صح بنقطة.',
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

  Widget _buildVoting() {
    return SingleChildScrollView(
      child: Column(
        children: [
          Text(
            'الجولة $_round من $_totalRounds',
            style: flatCairo(
              fontSize: 13,
              color: FlatColors.ink.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.asset(
              _asset,
              height: 300,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                height: 300,
                color: Colors.white,
                alignment: Alignment.center,
                child: Text(
                  'الصورة مش موجودة',
                  style: flatCairo(fontSize: 14, color: FlatColors.ink),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (_myVote == null) ...[
            FunkyButton(
              label: 'حقيقية 📷',
              accent: FlatColors.tilePastels[2],
              icon: Icons.photo_camera_rounded,
              onPressed: () => _vote(true),
            ),
            const SizedBox(height: 10),
            FunkyButton(
              label: 'ذكاء اصطناعي 🤖',
              accent: FunkyColors.violet,
              icon: Icons.auto_awesome_rounded,
              onPressed: () => _vote(false),
            ),
          ] else
            Text(
              'اخترت: ${_myVote == true ? 'حقيقية 📷' : 'ذكاء اصطناعي 🤖'}',
              style: flatCairo(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: FlatColors.ink,
              ),
            ),
          if (widget.isHost) ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: _hostReveal,
              child: Text(
                'اعرض النتيجة',
                style: flatCairo(fontSize: 13, color: FlatColors.ink),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResults() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _isReal ? 'كانت حقيقية 📷' : 'كانت ذكاء اصطناعي 🤖',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 22,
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
        const SizedBox(height: 18),
        if (widget.isHost)
          FunkyButton(
            label: _round >= _totalRounds ? 'النتيجة النهائية' : 'صورة جديدة',
            accent: FlatColors.tilePastels[2],
            icon: Icons.skip_next_rounded,
            onPressed: _hostNext,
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
