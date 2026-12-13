import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/who_said_game.dart';

/// مين قالها؟ (أونلاين): المضيف بيختار السؤال واللي جاوب، الكل بيصوّت مين
/// صاحب الإجابة، والمضيف بيجمع الأصوات وينشر النتيجة. اللاعب اللي جاوب
/// بيفضل مخفي لحد النتيجة عشان محدش يغش.
class WhoSaidOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const WhoSaidOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<WhoSaidOnline> createState() => _WhoSaidOnlineState();
}

class _WhoSaidOnlineState extends State<WhoSaidOnline> {
  static const String _game = 'who_said';
  final Random _rng = Random();

  String _phase = 'lobby'; // lobby, guessing, results, over
  int _round = 0;
  int _totalRounds = 8;
  String _question = '';
  List<String> _options = const [];
  String _answerText = '';
  String _answerer = '';
  String? _accused;
  bool _identified = false;
  String? _myVote;
  final Map<String, int> _totals = {};
  final Map<String, String> _votes = {}; // host side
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

  void _onMove(dynamic data) {
    if (!mounted) return;
    final move = (data is Map && moveDataOf(data) != null)
        ? Map<String, dynamic>.from(moveDataOf(data)!)
        : Map<String, dynamic>.from(data as Map);
    if (move['gameName'] != _game) return;

    switch (move['type']) {
      case 'round_start':
        _question = move['question']?.toString() ?? '';
        _options =
            (move['options'] as List?)?.map((e) => e.toString()).toList() ??
            const [];
        _answerText = move['answer']?.toString() ?? '';
        _answerer = move['answerer']?.toString() ?? '';
        _round = (move['round'] as num?)?.toInt() ?? 1;
        _totalRounds = (move['totalRounds'] as num?)?.toInt() ?? 8;
        _myVote = null;
        _accused = null;
        _votes.clear();
        AudioService.playSuccess();
        setState(() => _phase = 'guessing');
        break;
      case 'vote':
        if (!widget.isHost) return;
        final who = move['playerName']?.toString() ?? 'لاعب';
        final target = move['target']?.toString() ?? '';
        if (target.isEmpty) return;
        _votes[who] = target;
        setState(() {});
        if (_votes.length >= _playerCount()) _hostReveal();
        break;
      case 'round_end':
        _accused = move['accused']?.toString();
        _identified = move['identified'] == true;
        _answerer = move['answerer']?.toString() ?? _answerer;
        _answerText = move['answer']?.toString() ?? _answerText;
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

  Map<String, dynamic>? moveDataOf(dynamic data) {
    if (data is Map && data['moveData'] != null) {
      return Map<String, dynamic>.from(data['moveData']);
    }
    return null;
  }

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

  // ---- Host ----

  void _hostStartRound() {
    if (!widget.isHost) return;
    int idx;
    do {
      idx = _rng.nextInt(WhoSaidGame.questions.length);
    } while (_used.contains(idx) &&
        _used.length < WhoSaidGame.questions.length);
    _used.add(idx);
    final q = WhoSaidGame.questions[idx];
    final names = _names;
    final answerer = names.isEmpty
        ? (widget.playerName ?? 'لاعب')
        : names[_round % names.length];
    final answer = q.options[_rng.nextInt(q.options.length)];
    _answerer = answerer;
    _answerText = answer;
    _votes.clear();
    _emit({
      'type': 'round_start',
      'question': q.question,
      'options': q.options,
      'answer': answer,
      'answerer': answerer,
      'round': _round + 1,
      'totalRounds': _totalRounds,
    });
  }

  void _hostReveal() {
    if (!widget.isHost) return;
    // Most accused player wins the guess.
    final tally = <String, int>{};
    for (final t in _votes.values) {
      tally[t] = (tally[t] ?? 0) + 1;
    }
    String? accused;
    var best = 0;
    tally.forEach((k, v) {
      if (v > best) {
        best = v;
        accused = k;
      }
    });
    final identified = accused == _answerer;
    _totals
      ..clear()
      ..addAll(
        WhoSaidGame.scoreRound(
          _totals,
          answerer: _answerer,
          identified: identified,
        ),
      );
    _emit({
      'type': 'round_end',
      'accused': accused,
      'identified': identified,
      'answerer': _answerer,
      'answer': _answerText,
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

  void _vote(String target) {
    if (_myVote != null) return;
    AudioService.playClick();
    setState(() => _myVote = target);
    _emit({
      'type': 'vote',
      'playerName': widget.playerName ?? 'لاعب',
      'target': target,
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
      title: 'مين قالها؟ (أونلاين)',
      backgroundColor: FunkyColors.amber,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: switch (_phase) {
          'guessing' => _buildGuessing(),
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
        const Text('🗣️', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'مين قالها؟',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'المضيف بيعرض إجابة واحدة من غير ما يقول مين صاحبها. كل واحد يصوّت مين اللي قالها. لو الشلة عرفت: كلهم +2، ولو غلطوا: صاحب الإجابة +3.',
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

  Widget _buildGuessing() {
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
        const SizedBox(height: 10),
        Text(
          _question,
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: FlatColors.border),
          ),
          child: Text(
            '«$_answerText»',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _myVote == null ? 'مين صاحب الإجابة؟' : 'اخترت $_myVote ✅',
          style: flatCairo(fontSize: 15, color: FlatColors.ink),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final n in _names)
              GestureDetector(
                onTap: _myVote == null ? () => _vote(n) : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: _myVote == n
                        ? FlatColors.tilePastels[2]
                        : Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: FlatColors.border),
                  ),
                  child: Text(
                    n,
                    style: flatCairo(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: FlatColors.ink,
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (widget.isHost) ...[
          const SizedBox(height: 14),
          TextButton(
            onPressed: _hostReveal,
            child: Text(
              'اعرض النتيجة',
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
          _identified ? 'الشلة عرفتها! 🎯' : 'حد ضحك عليكم 😈',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'الإجابة كانت لـ $_answerer: «$_answerText»',
          textAlign: TextAlign.center,
          style: flatCairo(fontSize: 15, color: FlatColors.ink),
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
