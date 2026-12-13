import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/pair_quiz_data.dart';
import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';

/// مين يعرف مين؟ (أونلاين): كل واحد بيبقى المحور مرة، بيجاوب سؤال عن نفسه،
/// والباقي بيخمّنوا إجابته. كل تخمينة صح بنقطة.
///
/// السرية هنا حقيقية: إجابة المحور وتخمينات اللاعبين بتتبعت للمضيف لوحده
/// عن طريق `__to` (السيرفر بيوصّلها لسوكت واحد بس)، والغرفة كلها بتشوف
/// النتيجة بعد الكشف فقط.
class PairQuizOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const PairQuizOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<PairQuizOnline> createState() => _PairQuizOnlineState();
}

class _PairQuizOnlineState extends State<PairQuizOnline> {
  static const String _game = 'pair_quiz';
  final Random _rng = Random();

  String _phase = 'lobby'; // lobby, asking, reveal, over
  int _round = 0;
  int _totalRounds = 0;
  String _subject = '';
  String _question = '';
  List<String> _options = [];
  int _subjectAnswer = -1;
  bool _answered = false;

  final Map<String, int> _scores = {};
  final Map<String, int> _pairs = {};
  final Map<String, int> _guesses = {};
  final List<String> _order = [];
  final List<int> _used = [];

  // Host-only secret bookkeeping.
  final Map<String, int> _hostGuesses = {};
  int _hostAnswer = -1;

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
    // The server relays a move to everyone except its sender, so the host
    // applies its own state locally.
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

  /// A move for the host's eyes only.
  void _emitToHost(Map<String, dynamic> moveData) {
    moveData['gameName'] = _game;
    final hostId = _hostSocketId();
    if (hostId == null) return;
    moveData['__to'] = hostId;
    SocketService().sendGameMove(widget.roomCode, moveData);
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

  void _onMove(dynamic data) {
    if (!mounted) return;
    final move = (data is Map && data['moveData'] != null)
        ? Map<String, dynamic>.from(data['moveData'])
        : Map<String, dynamic>.from(data);
    if (move['gameName'] != _game) return;

    switch (move['type']) {
      case 'round_start':
        _subject = move['subject']?.toString() ?? '';
        _question = move['question']?.toString() ?? '';
        _options =
            (move['options'] as List?)?.map((e) => e.toString()).toList() ??
            const [];
        _round = (move['round'] as num?)?.toInt() ?? 1;
        _totalRounds = (move['totalRounds'] as num?)?.toInt() ?? 1;
        _subjectAnswer = -1;
        _answered = false;
        _guesses.clear();
        AudioService.playSuccess();
        setState(() => _phase = 'asking');
        break;
      case 'answer':
        if (!widget.isHost) return;
        _hostAnswer = (move['index'] as num?)?.toInt() ?? -1;
        setState(() {});
        _hostMaybeReveal();
        break;
      case 'guess':
        if (!widget.isHost) return;
        final who = move['playerName']?.toString() ?? '';
        final idx = (move['index'] as num?)?.toInt() ?? -1;
        if (who.isEmpty || idx < 0) return;
        _hostGuesses[who] = idx;
        setState(() {});
        _hostMaybeReveal();
        break;
      case 'reveal':
        _subjectAnswer = (move['subjectAnswer'] as num?)?.toInt() ?? -1;
        _guesses
          ..clear()
          ..addAll(
            ((move['guesses'] as Map?) ?? const {}).map(
              (k, v) => MapEntry(k.toString(), (v as num).toInt()),
            ),
          );
        if (move['scores'] is Map) {
          _scores
            ..clear()
            ..addAll(
              (move['scores'] as Map).map(
                (k, v) => MapEntry(k.toString(), (v as num).toInt()),
              ),
            );
        }
        if (move['pairs'] is Map) {
          _pairs
            ..clear()
            ..addAll(
              (move['pairs'] as Map).map(
                (k, v) => MapEntry(k.toString(), (v as num).toInt()),
              ),
            );
        }
        HapticService.success();
        setState(() => _phase = 'reveal');
        break;
      case 'game_over':
        if (move['scores'] is Map) {
          _scores
            ..clear()
            ..addAll(
              (move['scores'] as Map).map(
                (k, v) => MapEntry(k.toString(), (v as num).toInt()),
              ),
            );
        }
        if (move['pairs'] is Map) {
          _pairs
            ..clear()
            ..addAll(
              (move['pairs'] as Map).map(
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
    _order
      ..clear()
      ..addAll(_allNames());
    _scores
      ..clear()
      ..addAll({for (final n in _order) n: 0});
    _pairs.clear();
    _used.clear();
    _round = 0;
    _totalRounds = _order.length;
    _hostStartRound();
  }

  void _hostStartRound() {
    if (!widget.isHost) return;
    if (_round >= _totalRounds) {
      _emit({'type': 'game_over', 'scores': _scores, 'pairs': _pairs});
      return;
    }
    _hostAnswer = -1;
    _hostGuesses.clear();

    final subject = _order[_round];
    int idx;
    if (_used.length >= pairQuizQuestions.length) _used.clear();
    do {
      idx = _rng.nextInt(pairQuizQuestions.length);
    } while (_used.contains(idx));
    _used.add(idx);
    final q = pairQuizQuestions[idx];
    final text = (q['q'] as String).replaceAll('{n}', subject);
    final opts = (q['options'] as List).map((e) => e.toString()).toList();

    _emit({
      'type': 'round_start',
      'subject': subject,
      'question': text,
      'options': opts,
      'round': _round + 1,
      'totalRounds': _totalRounds,
    });
  }

  void _hostMaybeReveal() {
    if (!widget.isHost) return;
    if (_hostAnswer < 0) return;
    final guessers = _allNames().where((n) => n != _subject).toList();
    if (_hostGuesses.length < guessers.length) return;

    for (final e in _hostGuesses.entries) {
      if (e.value == _hostAnswer) {
        _scores[e.key] = (_scores[e.key] ?? 0) + 1;
        final a = e.key;
        final b = _subject;
        final k = a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';
        _pairs[k] = (_pairs[k] ?? 0) + 1;
      }
    }
    _emit({
      'type': 'reveal',
      'subjectAnswer': _hostAnswer,
      'guesses': _hostGuesses,
      'scores': _scores,
      'pairs': _pairs,
    });
  }

  void _hostNext() {
    if (!widget.isHost) return;
    _round++;
    _hostStartRound();
  }

  // ---- Player ----

  bool get _isSubject =>
      _subject.isNotEmpty && _subject == (widget.playerName ?? '');

  void _pick(int index) {
    if (_phase != 'asking' || _answered) return;
    AudioService.playClick();
    setState(() => _answered = true);
    if (_isSubject) {
      if (widget.isHost) {
        _hostAnswer = index;
        setState(() {});
        _hostMaybeReveal();
      } else {
        _emitToHost({
          'type': 'answer',
          'index': index,
          'playerName': widget.playerName ?? 'لاعب',
        });
      }
    } else {
      if (widget.isHost) {
        _hostGuesses[widget.playerName ?? 'لاعب'] = index;
        setState(() {});
        _hostMaybeReveal();
      } else {
        _emitToHost({
          'type': 'guess',
          'index': index,
          'playerName': widget.playerName ?? 'لاعب',
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: _game,
      title: 'مين يعرف مين؟ (أونلاين)',
      backgroundColor: FunkyColors.amber,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: switch (_phase) {
          'asking' => _buildAsking(),
          'reveal' => _buildReveal(),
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
        const Text('🤝', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'مين يعرف مين؟',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'كل واحد بيبقى المحور مرة: بيجاوب سؤال عن نفسه في السر، والباقي بيخمّنوا إجابته. كل تخمينة صح بنقطة.',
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

  Widget _buildAsking() {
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
          Text(
            _isSubject ? 'انت المحور 👑' : 'المحور: $_subject',
            style: flatCairo(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: FlatColors.tileWhite,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: FlatColors.border),
            ),
            child: Text(
              _question,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_answered)
            Text(
              _isSubject
                  ? 'جاوبت، مستنيين تخمينات الشلة'
                  : 'خمّنت، مستنيين الباقي',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: FlatColors.ink,
              ),
            )
          else
            for (var i = 0; i < _options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SizedBox(
                  width: double.infinity,
                  child: FunkyButton(
                    label: _options[i],
                    accent: FlatColors
                        .tilePastels[i % FlatColors.tilePastels.length],
                    onPressed: () => _pick(i),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildReveal() {
    final correct = _guesses.entries
        .where((e) => e.value == _subjectAnswer)
        .map((e) => e.key)
        .toList();
    return SingleChildScrollView(
      child: Column(
        children: [
          Text(
            'إجابة $_subject:',
            style: flatCairo(
              fontSize: 15,
              color: FlatColors.ink.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _subjectAnswer >= 0 && _subjectAnswer < _options.length
                ? _options[_subjectAnswer]
                : '—',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            correct.isEmpty
                ? 'محدش عرف الإجابة 😅'
                : '${correct.length} عرفوا: ${correct.join('، ')}',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: FlatColors.ink,
            ),
          ),
          const SizedBox(height: 18),
          for (final e
              in (_scores.entries.toList()
                ..sort((a, b) => b.value.compareTo(a.value))))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                '${e.key}: ${e.value} نقطة',
                style: flatCairo(fontSize: 15, color: FlatColors.ink),
              ),
            ),
          const SizedBox(height: 20),
          if (widget.isHost)
            FunkyButton(
              label: _round >= _totalRounds
                  ? 'النتيجة النهائية'
                  : 'المحور الجاي',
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
      ),
    );
  }

  Widget _buildOver() {
    final ranked = _scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    String duo = '';
    if (_pairs.isNotEmpty) {
      final best = _pairs.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      duo = best.first.key.replaceAll('|', ' + ');
    }
    return SingleChildScrollView(
      child: Column(
        children: [
          const Text('🏆', style: TextStyle(fontSize: 70)),
          const SizedBox(height: 10),
          Text(
            ranked.isEmpty
                ? 'خلصنا!'
                : '${ranked.first.key} عارف الشلة أكتر واحد!',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
          if (duo.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'أقرب ثنائي: $duo 🤝',
              textAlign: TextAlign.center,
              style: flatCairo(fontSize: 15, color: FlatColors.ink),
            ),
          ],
          const SizedBox(height: 14),
          for (final e in ranked)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                '${e.key}: ${e.value} نقطة',
                style: flatCairo(fontSize: 15, color: FlatColors.ink),
              ),
            ),
        ],
      ),
    );
  }
}
