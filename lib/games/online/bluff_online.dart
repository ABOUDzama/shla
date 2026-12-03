import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';

/// حقيقي ولا خدعة (أونلاين): المضيف بيعرض سؤال ويعرف الإجابة الحقيقية، كل
/// واحد بيكتب إجابة مزيفة مقنعة، وبعدين الكل يصوّت على الإجابة الحقيقية.
class BluffOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const BluffOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<BluffOnline> createState() => _BluffOnlineState();
}

class _BluffOnlineState extends State<BluffOnline> {
  static const String _game = 'bluff';

  /// سؤال + الإجابة الحقيقية (المضيف بس اللي بيشوفها).
  static const List<({String question, String answer})> questions = [
    (question: 'أطول نهر في العالم؟', answer: 'النيل'),
    (question: 'عاصمة اليابان؟', answer: 'طوكيو'),
    (question: 'أكبر صحرا في العالم؟', answer: 'الصحرا الكبرى في أفريقيا'),
    (question: 'كوكب عليه حلقات مشهورة؟', answer: 'زحل'),
    (question: 'أسرع حيوان بري؟', answer: 'الفهد'),
    (question: 'أكبر محيط؟', answer: 'المحيط الهادي'),
    (question: 'عدد أضلاع المسدس؟', answer: '6'),
    (question: 'أول دولة عربية استضافت كأس العالم؟', answer: 'قطر'),
    (question: 'الهرم الأكبر في أي مدينة؟', answer: 'الجيزة'),
    (question: 'أطول برج في العالم؟', answer: 'برج خليفة'),
    (question: 'عدد أيام السنة الكبيسة؟', answer: '366'),
    (question: 'أكبر عضو في جسم الإنسان؟', answer: 'الجلد'),
    (question: 'حاجة بتتكتب ومبتتقريش؟', answer: 'التوقيع'),
    (question: 'فيلم كرتون أول ما نزل 1995؟', answer: 'حكاية لعبة'),
    (question: 'أبرد قارة؟', answer: 'أنتاركتيكا'),
  ];

  final Random _rng = Random();
  String _phase = 'lobby'; // lobby, writing, voting, results
  int _round = 1;
  String _question = '';
  String _truth = '';
  List<String> _options = const [];
  String? _myVote;
  bool _wrote = false;
  final Map<String, int> _totals = {};
  final Map<String, String> _fakes = {}; // host: name -> fake
  final Map<String, String> _votes = {}; // host: name -> chosen option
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

  void _onMove(dynamic data) {
    if (!mounted) return;
    final move = (data is Map && data['moveData'] != null)
        ? Map<String, dynamic>.from(data['moveData'])
        : Map<String, dynamic>.from(data as Map);
    if (move['gameName'] != _game) return;

    switch (move['type']) {
      case 'round_start':
        _question = move['question']?.toString() ?? '';
        _round = (move['round'] as num?)?.toInt() ?? 1;
        _wrote = false;
        _myVote = null;
        _fakes.clear();
        _votes.clear();
        _options = const [];
        _ctrl.clear();
        if (widget.isHost && move['truth'] != null) {
          _truth = move['truth'].toString();
        }
        AudioService.playSuccess();
        setState(() => _phase = 'writing');
        break;
      case 'fake':
        if (!widget.isHost) return;
        final name = move['playerName']?.toString() ?? 'لاعب';
        final text = move['text']?.toString() ?? '';
        if (text.isEmpty) return;
        _fakes[name] = text;
        setState(() {});
        if (_fakes.length >= _playerCount()) _hostOpenVoting();
        break;
      case 'voting':
        _options =
            (move['options'] as List?)?.map((e) => e.toString()).toList() ??
            const [];
        _myVote = null;
        AudioService.playClick();
        setState(() => _phase = 'voting');
        break;
      case 'vote':
        if (!widget.isHost) return;
        final who = move['playerName']?.toString() ?? 'لاعب';
        final pick = move['text']?.toString() ?? '';
        if (pick.isEmpty) return;
        _votes[who] = pick;
        setState(() {});
        if (_votes.length >= _playerCount()) _hostReveal();
        break;
      case 'round_end':
        if (move['options'] is List) {
          _options = (move['options'] as List)
              .map((e) => e.toString())
              .toList();
        }
        _truth = move['truth']?.toString() ?? _truth;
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

  int _playerCount() => _names.length < 2 ? 2 : _names.length;

  // ---- Host ----

  void _hostStart() {
    if (!widget.isHost) return;
    int idx;
    do {
      idx = _rng.nextInt(questions.length);
    } while (_used.contains(idx) && _used.length < questions.length);
    _used.add(idx);
    final q = questions[idx];
    _truth = q.answer;
    _emit({
      'type': 'round_start',
      'question': q.question,
      'truth': q.answer,
      'round': _round,
    });
  }

  void _hostOpenVoting() {
    if (!widget.isHost) return;
    final options = _fakes.values.toList()..shuffle(_rng);
    // The real answer is mixed in and nothing is labelled.
    options.add(_truth);
    options.shuffle(_rng);
    _emit({'type': 'voting', 'options': options});
    setState(() {
      _options = options;
      _phase = 'voting';
    });
  }

  void _hostReveal() {
    if (!widget.isHost) return;
    final next = Map<String, int>.from(_totals);
    _votes.forEach((who, pick) {
      if (pick == _truth) {
        next[who] = (next[who] ?? 0) + 2; // found the truth
      }
      // Every fake that fooled someone scores its author a point.
      for (final entry in _fakes.entries) {
        if (entry.value == pick && entry.key != who) {
          next[entry.key] = (next[entry.key] ?? 0) + 1;
        }
      }
    });
    _totals
      ..clear()
      ..addAll(next);
    _emit({
      'type': 'round_end',
      'options': _options,
      'truth': _truth,
      'totals': _totals,
    });
  }

  // ---- Player ----

  void _sendFake() {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _wrote) return;
    AudioService.playClick();
    setState(() => _wrote = true);
    _emit({
      'type': 'fake',
      'playerName': widget.playerName ?? 'لاعب',
      'text': text,
    });
  }

  void _vote(String option) {
    if (_myVote != null) return;
    AudioService.playClick();
    setState(() => _myVote = option);
    _emit({
      'type': 'vote',
      'playerName': widget.playerName ?? 'لاعب',
      'text': option,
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
      title: '🤥 حقيقي ولا خدعة (أونلاين)',
      backgroundColor: FunkyColors.coral,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: switch (_phase) {
          'writing' => _buildWriting(),
          'voting' => _buildVoting(),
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
        const Text('🤥', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'حقيقي ولا خدعة',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'سؤال، وإجابة واحدة حقيقية. كل واحد يكتب إجابة مزيفة مقنعة، وبعدين الكل يصوّت على الحقيقية. اللي يعرف الحقيقية +2، وكل واحد ضحك على حد بإجابته +1.',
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

  Widget _buildWriting() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _question,
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        if (widget.isHost) ...[
          const SizedBox(height: 8),
          Text(
            'الإجابة الحقيقية: $_truth',
            style: flatCairo(
              fontSize: 13,
              color: FlatColors.ink.withValues(alpha: 0.7),
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (!_wrote)
          TextField(
            controller: _ctrl,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: flatCairo(fontSize: 16, color: FlatColors.ink),
            decoration: InputDecoration(
              hintText: 'اكتب خدعتك...',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onSubmitted: (_) => _sendFake(),
          ),
        const SizedBox(height: 10),
        if (!_wrote)
          FunkyButton(
            label: 'ابعت',
            accent: FlatColors.tilePastels[2],
            icon: Icons.send_rounded,
            onPressed: _sendFake,
          )
        else
          Text(
            'خدعتك وصلت ✅',
            style: flatCairo(fontSize: 15, color: FlatColors.ink),
          ),
        if (widget.isHost) ...[
          const SizedBox(height: 14),
          TextButton(
            onPressed: _hostOpenVoting,
            child: Text(
              'افتح التصويت',
              style: flatCairo(fontSize: 13, color: FlatColors.ink),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildVoting() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _question,
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _myVote == null ? 'اختار الإجابة الحقيقية' : 'اخترت: $_myVote',
          style: flatCairo(fontSize: 14, color: FlatColors.ink),
        ),
        const SizedBox(height: 10),
        for (final o in _options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GestureDetector(
              onTap: _myVote == null ? () => _vote(o) : null,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _myVote == o
                      ? FlatColors.tilePastels[2]
                      : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: FlatColors.border),
                ),
                child: Text(
                  o,
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: FlatColors.ink,
                  ),
                ),
              ),
            ),
          ),
        if (widget.isHost) ...[
          const SizedBox(height: 10),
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
          'الحقيقية كانت: $_truth',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 20,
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
            label: 'سؤال جديد',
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
