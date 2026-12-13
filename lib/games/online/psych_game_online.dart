import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../data/psych_data.dart';
import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/psych_game.dart';

/// أقنعهم أونلاين: same rules as the offline game, one phone each.
///
/// Host-authoritative. The question is public (everybody reads it while
/// writing), but the real answer stays on the host and is never published
/// before the reveal. Each player types their own lie on their own phone and
/// it travels to the host alone; the host refuses a lie that equals the truth
/// or repeats another lie (the offline checks) and answers the offender with
/// a targeted `__to`. The shuffled answers are published as TEXT ONLY - the
/// authorship is the secret the vote depends on - and each author is told
/// privately which answer is theirs so their phone can grey it out. Voting
/// for your own lie is refused by the host as well. Scoring, the round
/// multiplier and the final "أكدب واحد فيكم" screen are the offline ones
/// ([PsychGame.scoreRound] reused).
class PsychGameOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  /// Smallest room that can start (3 in the app, like the offline game).
  final int minPlayers;

  /// Test hook: fewer rounds than the offline three.
  final int? debugRounds;

  const PsychGameOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
    this.minPlayers = 3,
    this.debugRounds,
  });

  @override
  State<PsychGameOnline> createState() => PsychGameOnlineState();
}

class PsychGameOnlineState extends State<PsychGameOnline> {
  @visibleForTesting
  Map<String, dynamic>? get debugState => _state;

  @visibleForTesting
  String? get debugTruth => _truth;

  @visibleForTesting
  List<Map<String, String>> get debugAnswers => _answers;

  @visibleForTesting
  void debugApply(Map<String, dynamic> s) => setState(() => _state = s);

  late List<dynamic> _roster;
  final Random _rng = Random();
  final TextEditingController _lieController = TextEditingController();

  // Host only.
  List<String> _names = [];
  List<int> _order = [];
  final Map<String, int> _scores = {};
  int _round = 1;
  int _rounds = 3;
  Map<String, String> _question = const {'q': '', 'a': ''};
  String? _truth;
  final Map<String, String> _lies = {}; // seat -> text
  List<Map<String, String>> _answers = []; // {text, author: seat|truth}
  final Map<int, int> _votes = {}; // seat -> answer index
  int _revealIndex = 0;
  String _phase = 'lobby'; // lobby, lie, vote, reveal, roundEnd, over
  int _gameId = 0;
  int _rev = 0;

  // Everyone.
  Map<String, dynamic>? _state;
  String? _entryError;
  String? _myLie;

  bool get _host => widget.isHost;

  int get _multiplier =>
      _round == _rounds ? 3 : (_round == _rounds - 1 ? 2 : 1);

  @override
  void initState() {
    super.initState();
    _roster = List<dynamic>.from(widget.roomPlayers ?? const []);
    final s = SocketService().socket;
    s.on('game_move', _onMove);
    s.on('players_updated', _onPlayers);
  }

  @override
  void dispose() {
    _lieController.dispose();
    final s = SocketService().socket;
    s.off('game_move', _onMove);
    s.off('players_updated', _onPlayers);
    super.dispose();
  }

  // ------------------------------------------------------------ seats

  String _nameOf(dynamic p) =>
      ((p is Map ? (p['name'] ?? p['playerName']) : null) ?? '?').toString();

  int get _mySeat {
    final id = SocketService().socket.id;
    if (id == null) return _host ? 0 : -1;
    return _roster.indexWhere((p) => p is Map && p['id'] == id);
  }

  void _onPlayers(dynamic data) {
    List? list;
    if (data is List) {
      list = data;
    } else if (data is Map && data['players'] is List) {
      list = data['players'] as List;
    }
    if (list == null || !mounted) return;
    setState(() => _roster = List<dynamic>.from(list!));
  }

  int _seatOfSid(dynamic sid) {
    if (sid is! String) return -1;
    return _roster.indexWhere((p) => p is Map && p['id'] == sid);
  }

  int _seatOfMsg(Map<String, dynamic> m) {
    final bySid = _seatOfSid(m['sid']);
    if (bySid >= 0) return bySid;
    final name = m['name']?.toString();
    if (name == null || name.isEmpty) return -1;
    final declared = m['seat'];
    if (declared is int &&
        declared >= 0 &&
        declared < _names.length &&
        _names[declared] == name) {
      return declared;
    }
    final hits = [
      for (var i = 0; i < _names.length; i++)
        if (_names[i] == name) i,
    ];
    return hits.length == 1 ? hits.first : -1;
  }

  String get _myName {
    final seat = _mySeat;
    if (seat >= 0 && seat < _roster.length) return _nameOf(_roster[seat]);
    return widget.playerName ?? '';
  }

  Map<String, dynamic> get _who => {
    'sid': SocketService().socket.id,
    'name': _myName,
    'seat': _mySeat,
  };

  String _norm(String s) => s
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .toLowerCase();

  // ------------------------------------------------------------ host

  void _startGame() {
    if (!_host || _roster.length < widget.minPlayers) return;
    AudioService.playClick();
    _names = [for (final p in _roster) _nameOf(p)];
    _order = List.generate(psychQuestions.length, (i) => i)..shuffle(_rng);
    _rounds = widget.debugRounds ?? 3;
    _round = 1;
    _scores.clear();
    for (final n in _names) {
      _scores[n] = 0;
    }
    _gameId = DateTime.now().microsecondsSinceEpoch;
    _resetRound();
    _publish();
  }

  void _resetRound() {
    _question = psychQuestions[_order[(_round - 1) % _order.length]];
    _truth = _question['a'];
    _lies.clear();
    _answers = [];
    _votes.clear();
    _revealIndex = 0;
    _entryError = null;
    _myLie = null;
    _lieController.clear();
    _phase = 'lie';
  }

  List<int> get _seats => [for (var i = 0; i < _names.length; i++) i];

  void _publish() {
    if (!_host) return;
    final snap = _snapshot();
    SocketService().sendGameMove(widget.roomCode, snap);
    setState(() => _state = snap);
  }

  Map<String, dynamic> _snapshot() {
    final revealPhase =
        _phase == 'reveal' || _phase == 'roundEnd' || _phase == 'over';
    return <String, dynamic>{
      'type': 'state',
      'game': _gameId,
      'rev': ++_rev,
      'phase': _phase,
      'round': _round,
      'rounds': _rounds,
      'multiplier': _multiplier,
      'names': List<String>.from(_names),
      'scores': Map<String, int>.from(_scores),
      'question': _question['q'] ?? '',
      'lieSubmitted': [
        for (final s in _seats)
          if (_lies.containsKey('$s')) s,
      ],
      'voteSubmitted': [
        for (final s in _seats)
          if (_votes.containsKey(s)) s,
      ],
      // Texts only: the authorship is the secret the vote rests on.
      if (_phase != 'lie' && _answers.isNotEmpty)
        'answers': [for (final a in _answers) a['text']],
      if (revealPhase)
        'revealed': [
          for (var i = 0; i <= _revealIndex && i < _answers.length; i++)
            {
              'text': _answers[i]['text'],
              'author': _answers[i]['author'] == 'truth'
                  ? 'الصح'
                  : _names[int.tryParse(_answers[i]['author']!) ?? 0],
              'truth': _answers[i]['author'] == 'truth',
              'pickedBy': [
                for (final v in _votes.entries)
                  if (v.value == i && v.key >= 0 && v.key < _names.length)
                    _names[v.key],
              ],
            },
        ],
      if (revealPhase) 'revealIndex': _revealIndex,
      if (_phase == 'over') 'winners': _winners(),
    };
  }

  List<String> _winners() {
    if (_scores.isEmpty) return const [];
    final best = _scores.values.reduce(max);
    return [
      for (final n in _names)
        if ((_scores[n] ?? 0) == best) n,
    ];
  }

  void _sendTo(int seat, Map<String, dynamic> move) {
    if (seat <= 0 || seat >= _roster.length) return;
    final id = (_roster[seat] as Map)['id'];
    if (id is! String) return;
    SocketService().sendGameMove(widget.roomCode, {...move, '__to': id});
  }

  void _submitLie(int seat, String raw) {
    if (!_host || _phase != 'lie') return;
    if (seat < 0 || seat >= _names.length) return;
    if (_lies.containsKey('$seat')) return;
    final lie = raw.trim();
    String? err;
    if (lie.isEmpty) {
      err = 'اكتب إجابة الأول! ✍️';
    } else if (_norm(lie) == _norm(_truth ?? '')) {
      err = 'دي الإجابة الصح! اكتب كدبة مقنعة 😅';
    } else if (_lies.values.any((l) => _norm(l) == _norm(lie))) {
      err = 'حد كتب نفس الإجابة.. غيّرها شوية 🔁';
    }
    if (err != null) {
      _entryError = err;
      _sendTo(seat, {'type': 'lie_error', 'error': err});
      setState(() {});
      return;
    }
    AudioService.playClick();
    _lies['$seat'] = lie;
    if (_lies.length >= _names.length) {
      _buildAnswers();
    } else {
      _publish();
    }
  }

  void _buildAnswers() {
    _answers = [
      {'text': _truth ?? '', 'author': 'truth'},
      for (final e in _lies.entries) {'text': e.value, 'author': e.key},
    ]..shuffle(_rng);
    _phase = 'vote';
    _myLie = _lies['0'];
    _entryError = null; // the lie-stage error must not follow us to the vote
    _publish();
    // Each author learns which answer is theirs (their own lie, nothing else).
    for (final s in _seats) {
      final lie = _lies['$s'];
      if (lie == null) continue;
      final idx = _answers.indexWhere((a) => a['author'] == '$s');
      if (idx < 0) continue;
      _sendTo(s, {'type': 'own', 'index': idx, 'text': lie});
    }
  }

  void _submitVote(int seat, int idx) {
    if (!_host || _phase != 'vote') return;
    if (seat < 0 || seat >= _names.length) return;
    if (_votes.containsKey(seat)) return;
    if (idx < 0 || idx >= _answers.length) {
      _sendTo(seat, {'type': 'vote_error', 'error': 'اختار إجابة من القايمة'});
      return;
    }
    if (_answers[idx]['author'] == '$seat') {
      _sendTo(seat, {'type': 'vote_error', 'error': 'مش هتصوّت لكدبتك أنت 😅'});
      return;
    }
    AudioService.playClick();
    _votes[seat] = idx;
    if (_votes.length >= _names.length) {
      _applyScores();
      _phase = 'reveal';
      _revealIndex = 0;
      AudioService.playSuccess();
      _publish();
    } else {
      _publish();
    }
  }

  void _applyScores() {
    final byName = <String, int>{};
    for (final v in _votes.entries) {
      byName[_names[v.key]] = v.value;
    }
    final answers = [
      for (final a in _answers)
        {
          'text': a['text']!,
          'author': a['author'] == 'truth'
              ? 'الصح'
              : _names[int.tryParse(a['author']!) ?? 0],
        },
    ];
    final next = PsychGame.scoreRound(
      _scores,
      votes: byName,
      answers: answers,
      multiplier: _multiplier,
    );
    _scores
      ..clear()
      ..addAll(next);
  }

  void _nextReveal() {
    if (!_host || _phase != 'reveal') return;
    AudioService.playClick();
    if (_revealIndex + 1 < _answers.length) {
      _revealIndex++;
    } else {
      _phase = _round >= _rounds ? 'over' : 'roundEnd';
      AudioService.playWinVoice();
    }
    _publish();
  }

  void _nextRound() {
    if (!_host || _phase != 'roundEnd') return;
    AudioService.playClick();
    _round++;
    _resetRound();
    _publish();
  }

  void _rematch() {
    if (!_host) return;
    SocketService().sendGameMove(widget.roomCode, {'type': 'reset'});
    setState(() {
      _phase = 'lobby';
      _state = null;
      _names = [];
      _scores.clear();
      _lies.clear();
      _answers = [];
      _votes.clear();
      _round = 1;
      _myLie = null;
    });
  }

  // -------------------------------------------------------- messages

  void _onMove(dynamic data) {
    if (!mounted) return;
    final Map<String, dynamic> m = (data is Map && data['moveData'] is Map)
        ? Map<String, dynamic>.from(data['moveData'])
        : (data is Map ? Map<String, dynamic>.from(data) : {});
    switch (m['type']) {
      case 'state':
        if (_host) return;
        final cur = _state;
        if (cur != null &&
            cur['game'] == m['game'] &&
            (m['rev'] as int? ?? 0) < (cur['rev'] as int? ?? 0)) {
          return;
        }
        setState(() {
          if (cur == null || cur['game'] != m['game']) {
            _myLie = null;
            _entryError = null;
          }
          if (m['round'] != cur?['round']) {
            _myLie = null;
            _entryError = null;
            _lieController.clear();
          }
          _state = m;
        });
        break;
      case 'own':
        if (!_host) {
          setState(() {
            _myLie = m['text']?.toString();
          });
        }
        break;
      case 'lie_error':
        if (!_host) setState(() => _entryError = m['error']?.toString());
        break;
      case 'vote_error':
        if (!_host) setState(() => _entryError = m['error']?.toString());
        break;
      case 'lie':
        if (_host) {
          final seat = _seatOfMsg(m);
          if (seat >= 0) _submitLie(seat, (m['lie'] ?? '').toString());
        }
        break;
      case 'vote':
        if (_host) {
          final seat = _seatOfMsg(m);
          if (seat >= 0) _submitVote(seat, (m['index'] as int?) ?? -1);
        }
        break;
      case 'reset':
        if (!_host) {
          setState(() {
            _state = null;
            _myLie = null;
            _entryError = null;
          });
        }
        break;
    }
  }

  void _sendLie() {
    final lie = _lieController.text.trim();
    if (lie.isEmpty) {
      setState(() => _entryError = 'اكتب إجابة الأول! ✍️');
      return;
    }
    AudioService.playClick();
    setState(() => _entryError = null);
    if (_host) {
      _submitLie(_mySeat < 0 ? 0 : _mySeat, lie);
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'lie',
        ..._who,
        'lie': lie,
      });
    }
  }

  void _sendVote(int idx) {
    AudioService.playClick();
    setState(() => _entryError = null);
    if (_host) {
      _submitVote(_mySeat < 0 ? 0 : _mySeat, idx);
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'vote',
        ..._who,
        'index': idx,
      });
    }
  }

  // ------------------------------------------------------------- UI

  TextStyle _t(double size, {Color? color, FontWeight w = FontWeight.w900}) =>
      flatCairo(
        fontSize: size,
        fontWeight: w,
        color: color ?? FlatColors.ink,
      ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']);

  Widget _btn(String label, VoidCallback? onTap, {Color? color, Key? key}) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        key: key,
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
          backgroundColor: color ?? FlatColors.mintDark,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
          elevation: 0,
        ),
        child: Text(label, style: _t(16), textDirection: TextDirection.rtl),
      ),
    );
  }

  Widget _card(Widget child, {Key? key}) => Container(
    key: key,
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: FlatDecor.card(radius: 24),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: 'psych',
      title: 'أقنعهم (أونلاين)',
      backgroundColor: FunkyColors.violet,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      showAi: false,
      light: true,
      body: ColoredBox(
        color: FlatColors.bg,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: _body(),
        ),
      ),
    );
  }

  Widget _body() {
    final s = _state;
    if (s == null) return _lobby();
    switch (s['phase']) {
      case 'over':
        return _over(s);
      case 'roundEnd':
        return _roundEnd(s);
      case 'reveal':
        return _reveal(s);
      case 'vote':
        return _voteView(s);
      default:
        return _lieView(s);
    }
  }

  Widget _lobby() {
    final enough = _roster.length >= widget.minPlayers;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🤥', style: TextStyle(fontSize: 60)),
            const SizedBox(height: 10),
            Text('أقنعهم', style: _t(26)),
            const SizedBox(height: 8),
            Text(
              'سؤال معلومة غريبة والإجابة الصح موجودة.. بس مخلوطة بإجاباتكم الكدب! كل واحد يكتب كدبة في سرية، وبعدين كلكم تصوّتوا على اللي شايفينها الصح. لو لقيت الصح = نقطتين، وكل واحد صدّق كدبتك = نقطة ليك. الجولة الأخيرة نقاطها ×3!',
              textAlign: TextAlign.center,
              style: _t(14, w: FontWeight.w600),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 8),
            Text(
              'اللاعبين: ${_roster.length} (أقل حاجة ${widget.minPlayers})',
              style: _t(13, w: FontWeight.w600),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 18),
            if (_host)
              _btn(
                'ابدأ اللعبة',
                enough ? _startGame : null,
                key: const ValueKey('ps_start'),
              )
            else
              Text('استنى الهوست يبدأ ⏳', style: _t(15)),
          ],
        ),
      ),
    );
  }

  List<String> _names0(Map<String, dynamic> s) =>
      (s['names'] as List).map((e) => e.toString()).toList();

  Widget _header(Map<String, dynamic> s) {
    final mult = (s['multiplier'] as int?) ?? 1;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: FlatColors.tileWhite,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: FlatColors.ink, width: 2),
              ),
              child: Text(
                'جولة ${s['round']} من ${s['rounds']}',
                key: const ValueKey('ps_round'),
                style: _t(13),
                textDirection: TextDirection.rtl,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: FlatColors.mintDark,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: FlatColors.ink, width: 2),
              ),
              child: Text(
                mult > 1 ? '×$mult 🔥' : '×1',
                key: const ValueKey('ps_mult'),
                style: _t(13, color: Colors.white),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _card(
          Text(
            s['question']?.toString() ?? '',
            key: const ValueKey('ps_question'),
            textAlign: TextAlign.center,
            style: _t(17),
            textDirection: TextDirection.rtl,
          ),
        ),
      ],
    );
  }

  Widget _lieView(Map<String, dynamic> s) {
    final mine = _mySeat < 0 ? 0 : _mySeat;
    final done = (s['lieSubmitted'] as List? ?? const []).contains(mine);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(s),
          const SizedBox(height: 10),
          Text(
            '$_myName، اكتب كدبتك 🤫',
            key: const ValueKey('ps_lie_title'),
            textAlign: TextAlign.center,
            style: _t(18),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 6),
          Text(
            'خليها مقنعة.. اللي يصوّت لكدبتك بيديك نقطة!',
            textAlign: TextAlign.center,
            style: _t(12, w: FontWeight.w600),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 10),
          if (!done) ...[
            TextField(
              key: const ValueKey('ps_lie_field'),
              controller: _lieController,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: _t(19, w: FontWeight.w700),
              decoration: InputDecoration(
                hintText: 'إجابة مقنعة تضحك بيها عليهم...',
                hintStyle: _t(
                  15,
                  color: FlatColors.ink.withValues(alpha: 0.4),
                  w: FontWeight.w600,
                ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: FlatColors.ink, width: 2),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: FlatColors.ink, width: 2),
                ),
              ),
              onSubmitted: (_) => _sendLie(),
            ),
            if (_entryError != null) ...[
              const SizedBox(height: 6),
              Text(
                _entryError!,
                key: const ValueKey('ps_lie_error'),
                textAlign: TextAlign.center,
                style: _t(13, color: FlatColors.mafia, w: FontWeight.w800),
                textDirection: TextDirection.rtl,
              ),
            ],
            const SizedBox(height: 10),
            _btn(
              'ثبّت الكدبة 😈',
              _sendLie,
              key: const ValueKey('ps_lie_send'),
            ),
          ] else
            Text(
              'تمام ✅ استنى الباقي..',
              key: const ValueKey('ps_lie_done'),
              textAlign: TextAlign.center,
              style: _t(15),
            ),
          const SizedBox(height: 10),
          Text(
            'كتبوا: ${(s['lieSubmitted'] as List? ?? const []).length} من ${_names0(s).length}',
            key: const ValueKey('ps_lie_count'),
            textAlign: TextAlign.center,
            style: _t(13, w: FontWeight.w600),
            textDirection: TextDirection.rtl,
          ),
        ],
      ),
    );
  }

  Widget _voteView(Map<String, dynamic> s) {
    final answers = (s['answers'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
    final mine = _mySeat < 0 ? 0 : _mySeat;
    final done = (s['voteSubmitted'] as List? ?? const []).contains(mine);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(s),
        const SizedBox(height: 6),
        Text(
          'إيه الإجابة الصح؟ ✅',
          key: const ValueKey('ps_vote_title'),
          textAlign: TextAlign.center,
          style: _t(18),
        ),
        const SizedBox(height: 4),
        Text(
          'صوّت واحدة بس.. وكدبتك مش هتقدر تصوّتلها',
          textAlign: TextAlign.center,
          style: _t(12, w: FontWeight.w600),
          textDirection: TextDirection.rtl,
        ),
        if (_entryError != null) ...[
          const SizedBox(height: 6),
          Text(
            _entryError!,
            key: const ValueKey('ps_vote_error'),
            textAlign: TextAlign.center,
            style: _t(13, color: FlatColors.mafia, w: FontWeight.w800),
            textDirection: TextDirection.rtl,
          ),
        ],
        const SizedBox(height: 8),
        Expanded(
          child: ListView.separated(
            key: const ValueKey('ps_answers'),
            itemCount: answers.length,
            separatorBuilder: (_, i) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final isMine =
                  _myLie != null && _norm(answers[i]) == _norm(_myLie!);
              return Opacity(
                opacity: isMine ? 0.45 : 1,
                child: ElevatedButton(
                  key: ValueKey('ps_answer_$i'),
                  onPressed: (isMine || done) ? null : () => _sendVote(i),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: FlatColors.ink,
                    disabledBackgroundColor: Colors.white,
                    disabledForegroundColor: FlatColors.ink,
                    padding: const EdgeInsets.all(14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: FlatColors.ink, width: 2),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    isMine ? '${answers[i]}  (إجابتك)' : answers[i],
                    textAlign: TextAlign.center,
                    style: _t(16, w: FontWeight.w800),
                    textDirection: TextDirection.rtl,
                  ),
                ),
              );
            },
          ),
        ),
        if (done)
          Text(
            'صوّتت ✅ مستنيين الباقي..',
            key: const ValueKey('ps_vote_done'),
            textAlign: TextAlign.center,
            style: _t(14),
          ),
      ],
    );
  }

  Widget _reveal(Map<String, dynamic> s) {
    final revealed = (s['revealed'] as List? ?? const [])
        .map((e) => Map.from(e as Map))
        .toList();
    final cur = revealed.isEmpty ? null : revealed.last;
    final isTruth = cur?['truth'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(s),
        const SizedBox(height: 8),
        Text(
          'الكشف! 👀',
          key: const ValueKey('ps_reveal_title'),
          textAlign: TextAlign.center,
          style: _t(20),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Center(
            child: _card(
              key: const ValueKey('ps_reveal_card'),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    cur?['text']?.toString() ?? '',
                    key: const ValueKey('ps_reveal_text'),
                    textAlign: TextAlign.center,
                    style: _t(22),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isTruth
                        ? '✅ دي الإجابة الصح!'
                        : '🤥 كدبة من ${cur?['author']}',
                    key: const ValueKey('ps_reveal_author'),
                    textAlign: TextAlign.center,
                    style: _t(
                      16,
                      color: isTruth ? FlatColors.mintDark : FlatColors.mafia,
                    ),
                    textDirection: TextDirection.rtl,
                  ),
                  if ((cur?['pickedBy'] as List? ?? const []).isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      isTruth
                          ? 'لقوها: ${(cur!['pickedBy'] as List).join('، ')} ⭐'
                          : 'اتضحك عليهم: ${(cur!['pickedBy'] as List).join('، ')} 😂',
                      textAlign: TextAlign.center,
                      style: _t(13, w: FontWeight.w600),
                      textDirection: TextDirection.rtl,
                    ),
                  ],
                ],
              ),
            ).animate().scale(duration: 300.ms, curve: Curves.easeOutBack),
          ),
        ),
        const SizedBox(height: 8),
        if (_host)
          _btn(
            revealed.length < ((s['answers'] as List?)?.length ?? 0)
                ? 'الإجابة الجاية 👉'
                : 'النقاط 📊',
            _nextReveal,
            key: const ValueKey('ps_next_reveal'),
          )
        else
          Text('استنى الهوست ⏳', textAlign: TextAlign.center, style: _t(14)),
      ],
    );
  }

  Widget _scoreboard(Map<String, dynamic> s) {
    final names = _names0(s);
    final scores = Map<String, dynamic>.from(s['scores'] as Map? ?? const {});
    final sorted = [...names]
      ..sort(
        (a, b) => ((scores[b] ?? 0) as int).compareTo((scores[a] ?? 0) as int),
      );
    return _card(
      key: const ValueKey('ps_scoreboard'),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sorted.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Text(
                    '${i + 1}',
                    style: _t(16),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      sorted[i],
                      style: _t(15, w: FontWeight.w700),
                      textDirection: TextDirection.rtl,
                    ),
                  ),
                  Text(
                    '${scores[sorted[i]] ?? 0} ⭐',
                    style: _t(
                      15,
                      color: FlatColors.mintDark,
                      w: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _roundEnd(Map<String, dynamic> s) {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'خلصت الجولة ${s['round']}! 📊',
              key: const ValueKey('ps_round_end'),
              style: _t(22),
            ),
            const SizedBox(height: 12),
            _scoreboard(s),
            const SizedBox(height: 14),
            if (_host)
              _btn(
                (s['round'] as int) + 1 == (s['rounds'] as int)
                    ? 'الجولة الأخيرة ×3 🔥'
                    : 'الجولة الجاية',
                _nextRound,
                key: const ValueKey('ps_next_round'),
              )
            else
              Text('استنى الهوست ⏳', style: _t(14)),
          ],
        ),
      ),
    );
  }

  Widget _over(Map<String, dynamic> s) {
    final winners = (s['winners'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
    final title = winners.isEmpty
        ? 'مفيش نتيجة!'
        : winners.length > 1
        ? '${winners.join(' و ')} أكدب ناس فيكم! 😈'
        : '${winners.first} أكدب واحد فيكم! 😈';
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '🏆',
              style: TextStyle(fontSize: 60),
            ).animate().scale(duration: 500.ms, curve: Curves.elasticOut),
            Text(
              title,
              key: const ValueKey('ps_over_title'),
              textAlign: TextAlign.center,
              style: _t(20),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 12),
            _scoreboard(s),
            const SizedBox(height: 14),
            if (_host)
              _btn('العبوا تاني!', _rematch, key: const ValueKey('ps_again')),
          ],
        ),
      ),
    );
  }
}
