import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/never_have_i_game.dart';

/// أنا عمري ما (أونلاين): المضيف بيقرا الجملة، كل لاعب بيصوّت اعتراف أو لا،
/// والمضيف بيجمع الأصوات وينشر النتيجة. كل اعتراف = نقطة خبث.
class NeverHaveIOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const NeverHaveIOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<NeverHaveIOnline> createState() => _NeverHaveIOnlineState();
}

class _NeverHaveIOnlineState extends State<NeverHaveIOnline> {
  static const String _game = 'never_have_i';
  final Random _rng = Random();

  String _phase = 'lobby'; // lobby, voting, results, over
  int _round = 0;
  int _totalRounds = 10;
  String _statement = '';
  bool? _myVote;
  bool _submitted = false;
  List<String> _admitted = [];
  int _admitCount = 0;
  int _voters = 0;
  final Map<String, int> _totals = {};
  final List<int> _used = [];
  final Map<String, bool> _hostVotes = {};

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
      case 'round_start':
        _statement = move['statement']?.toString() ?? '';
        _round = (move['round'] as num?)?.toInt() ?? 1;
        _totalRounds = (move['totalRounds'] as num?)?.toInt() ?? 10;
        _myVote = null;
        _submitted = false;
        _admitted = [];
        _admitCount = 0;
        _voters = 0;
        AudioService.playSuccess();
        setState(() => _phase = 'voting');
        break;
      case 'vote':
        if (!widget.isHost) return;
        final name = move['playerName']?.toString() ?? 'لاعب';
        _hostVotes[name] = move['did'] == true;
        setState(() {});
        if (_hostVotes.length >= _playerCount()) _hostReveal();
        break;
      case 'round_end':
        _admitted =
            (move['admitted'] as List?)?.map((e) => e.toString()).toList() ??
            const [];
        _admitCount = (move['admitCount'] as num?)?.toInt() ?? 0;
        _voters = (move['voters'] as num?)?.toInt() ?? 0;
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

  int _playerCount() {
    final names = <String>{};
    for (final p in widget.roomPlayers ?? const []) {
      if (p is Map) {
        final n = p['name']?.toString();
        if (n != null && n.isNotEmpty) names.add(n);
      }
    }
    if (widget.playerName != null) names.add(widget.playerName!);
    return names.isEmpty ? 2 : names.length;
  }

  // ---- Host ----

  void _hostStartRound() {
    if (!widget.isHost) return;
    int idx;
    do {
      idx = _rng.nextInt(NeverHaveIGame.statements.length);
    } while (_used.contains(idx) &&
        _used.length < NeverHaveIGame.statements.length);
    _used.add(idx);
    _hostVotes.clear();
    _emit({
      'type': 'round_start',
      'statement': NeverHaveIGame.statements[idx],
      'round': _round + 1,
      'totalRounds': _totalRounds,
    });
  }

  void _hostReveal() {
    if (!widget.isHost) return;
    final admitted = <String>[];
    for (final entry in _hostVotes.entries) {
      if (entry.value) {
        admitted.add(entry.key);
        _totals[entry.key] = (_totals[entry.key] ?? 0) + 1;
      }
    }
    _emit({
      'type': 'round_end',
      'admitted': admitted,
      'admitCount': admitted.length,
      'voters': _hostVotes.length,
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

  void _vote(bool did) {
    if (_submitted) return;
    AudioService.playClick();
    setState(() {
      _myVote = did;
      _submitted = true;
    });
    _emit({
      'type': 'vote',
      'playerName': widget.playerName ?? 'لاعب',
      'did': did,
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
      title: 'أنا عمري ما (أونلاين)',
      backgroundColor: FunkyColors.violet,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(20),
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
        const Text('🙅', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'أنا عمري ما',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'المضيف بيقرا الجملة، وكل واحد يعترف لو عملها. كل اعتراف بنقطة خبث 😈',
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

  Widget _buildVoting() {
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
            _statement,
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 22),
        if (_submitted)
          Text(
            _myVote == true ? 'اعترفت 😈 (+1)' : 'معملهاش 🙅',
            style: flatCairo(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          )
        else ...[
          FunkyButton(
            label: 'عملتها 😈',
            accent: FunkyColors.coral,
            icon: Icons.pan_tool_rounded,
            onPressed: () => _vote(true),
          ),
          const SizedBox(height: 10),
          FunkyButton(
            label: 'معملهاش 🙅',
            accent: FlatColors.tilePastels[1],
            icon: Icons.block_rounded,
            onPressed: () => _vote(false),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'مستنيين باقي اللاعبين...',
          style: flatCairo(
            fontSize: 12,
            color: FlatColors.ink.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }

  Widget _buildResults() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _admitCount == 0
              ? 'محدش اعترف 😇'
              : '$_admitCount من $_voters اعترفوا 😈',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final n in _admitted)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: FlatColors.tileWhite,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: FunkyColors.coral),
                ),
                child: Text(
                  n,
                  style: flatCairo(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: FlatColors.ink,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        for (final e
            in (_totals.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value))))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              '${e.key}: ${e.value} 😈',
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
        const Text('😈', style: TextStyle(fontSize: 70)),
        const SizedBox(height: 10),
        Text(
          _topPlayer.isEmpty ? 'خلصنا!' : '$_topPlayer أكتر واحد عاش حياته!',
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
              '${e.key}: ${e.value} 😈',
              style: flatCairo(fontSize: 15, color: FlatColors.ink),
            ),
          ),
      ],
    );
  }
}
