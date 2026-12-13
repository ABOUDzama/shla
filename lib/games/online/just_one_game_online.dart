import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../data/justone_data.dart';
import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/justone_game.dart';

/// كلمة واحدة أونلاين: same rules as the offline game, one phone each.
///
/// Host-authoritative. The mystery word is drawn on the host and reaches only
/// the clue-givers, each with a targeted `__to`; the guesser's phone never
/// gets it. Every clue is typed on its writer's own phone and travels to the
/// host alone, which cancels duplicates and same-family clues with
/// [JustOneGame.clashes] exactly like the offline game. The guess is the
/// guesser's own, checked with [JustOneGame.norm]. Cooperative score, the
/// wrong-guess double loss, the skip, the 13-card deck and the official
/// [JustOneGame.rating] table are the offline ones. The pass-the-phone step
/// has no meaning when everyone holds a phone, so the reveal and the clue
/// entry are one screen here.
class JustOneGameOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  /// Smallest room that can start (3 in the app, like the offline game).
  final int minPlayers;

  /// Test hook: a shorter deck than the offline 13 cards.
  final int? debugCards;

  const JustOneGameOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
    this.minPlayers = 3,
    this.debugCards,
  });

  @override
  State<JustOneGameOnline> createState() => JustOneGameOnlineState();
}

class JustOneGameOnlineState extends State<JustOneGameOnline> {
  @visibleForTesting
  Map<String, dynamic>? get debugState => _state;

  @visibleForTesting
  String? get debugMystery => _mystery;

  @visibleForTesting
  Map<String, dynamic>? get debugSecret => _secret;

  @visibleForTesting
  void debugApply(Map<String, dynamic> s) => setState(() => _state = s);

  @visibleForTesting
  void debugApplySecret(Map<String, dynamic> s) => setState(() => _secret = s);

  late List<dynamic> _roster;
  final Random _rng = Random();
  final TextEditingController _clueController = TextEditingController();
  final TextEditingController _guessController = TextEditingController();

  // Host only.
  List<String> _names = [];
  List<String> _deck = [];
  int _guesser = 0;
  int _won = 0;
  final Map<String, int> _personalWins = {};
  String? _mystery;
  final List<Map<String, String>> _clues = []; // {seat, text}
  List<Map<String, String>> _kept = [];
  List<Map<String, String>> _cancelled = [];
  String? _lastResult; // correct, wrong, skip
  int _turn = 0;
  int _gameId = 0;
  int _rev = 0;
  String _phase = 'lobby'; // lobby, clue, compare, guess, turnEnd, over

  // Everyone.
  Map<String, dynamic>? _state;
  Map<String, dynamic>? _secret; // {game, turn, mystery}
  String? _entryError;
  int _myClues = 0; // how many I submitted this turn
  bool _guessed = false;
  int _lastAsk = 0;

  bool get _host => widget.isHost;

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
    _clueController.dispose();
    _guessController.dispose();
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

  // ------------------------------------------------------------ host

  int get _cluesPerWriter => _names.length == 3 ? 2 : 1;

  List<int> get _givers => [
    for (var i = 0; i < _names.length; i++)
      if (i != _guesser) i,
  ];

  int _cluesBy(int seat) => _clues.where((c) => c['seat'] == '$seat').length;

  void _startGame() {
    if (!_host || _roster.length < widget.minPlayers) return;
    AudioService.playClick();
    _names = [for (final p in _roster) _nameOf(p)];
    _deck = List.of(justOneWords)..shuffle(_rng);
    _deck = _deck.take(widget.debugCards ?? 13).toList();
    _guesser = 0;
    _won = 0;
    _personalWins.clear();
    _turn = 0;
    _gameId = DateTime.now().microsecondsSinceEpoch;
    _resetTurn();
    _publish();
    _sendMystery();
    setState(() => _secret = _secretFor());
  }

  void _resetTurn() {
    _mystery = _deck.isNotEmpty ? _deck.first : null;
    _clues.clear();
    _kept = [];
    _cancelled = [];
    _lastResult = null;
    _entryError = null;
    _guessed = false;
    _myClues = 0;
    _clueController.clear();
    _guessController.clear();
    _phase = 'clue';
  }

  Map<String, dynamic>? _secretFor() {
    if (_mystery == null) return null;
    return {'game': _gameId, 'turn': _turn, 'mystery': _mystery};
  }

  void _sendMystery() {
    if (_mystery == null) return;
    for (final seat in _givers) {
      if (seat <= 0 || seat >= _roster.length) continue;
      final id = (_roster[seat] as Map)['id'];
      if (id is! String) continue;
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'secret',
        ..._secretFor()!,
        '__to': id,
      });
    }
  }

  Map<String, dynamic> _snapshot() {
    final revealClues =
        _phase == 'compare' ||
        _phase == 'guess' ||
        _phase == 'turnEnd' ||
        _phase == 'over';
    return <String, dynamic>{
      'type': 'state',
      'game': _gameId,
      'rev': ++_rev,
      'phase': _phase,
      'turn': _turn,
      'names': List<String>.from(_names),
      'guesser': _guesser,
      'won': _won,
      'deckLeft': _deck.length,
      'cards': widget.debugCards ?? 13,
      'cluesPerWriter': _cluesPerWriter,
      'submitted': [
        for (final i in _givers)
          if (_cluesBy(i) >= _cluesPerWriter) i,
      ],
      'counts': {for (final i in _givers) '$i': _cluesBy(i)},
      if (revealClues)
        'kept': [
          for (final c in _kept) {'seat': c['seat'], 'text': c['text']},
        ],
      if (revealClues)
        'cancelled': [
          for (final c in _cancelled) {'seat': c['seat'], 'text': c['text']},
        ],
      if (_lastResult != null) 'lastResult': _lastResult,
      if ((_phase == 'turnEnd' || _phase == 'over') && _mystery != null)
        'mystery': _mystery,
      if (_phase == 'over')
        'personalWins': Map<String, int>.from(_personalWins),
      if (_phase == 'over') 'rating': JustOneGame.rating(_won),
    };
  }

  void _publish() {
    if (!_host) return;
    final snap = _snapshot();
    SocketService().sendGameMove(widget.roomCode, snap);
    setState(() => _state = snap);
  }

  void _submitClue(int seat, String raw) {
    if (!_host || _phase != 'clue') return;
    if (!_givers.contains(seat)) return;
    if (_cluesBy(seat) >= _cluesPerWriter) return;
    final clue = raw.trim();
    String? err;
    if (clue.isEmpty) {
      err = 'اكتب التلميح الأول! ✍️';
    } else if (clue.contains(' ')) {
      err = 'كلمة واحدة بس! 1️⃣';
    }
    if (err != null) {
      _sendError(seat, err);
      setState(() {});
      return;
    }
    AudioService.playClick();
    _clues.add({'seat': '$seat', 'text': clue});
    final done = _givers.every((i) => _cluesBy(i) >= _cluesPerWriter);
    if (done) {
      _compareClues();
    } else {
      _publish();
    }
  }

  void _sendError(int seat, String msg) {
    _entryError = msg;
    if (seat == 0 || seat < 0 || seat >= _roster.length) return;
    final id = (_roster[seat] as Map)['id'];
    if (id is! String) return;
    SocketService().sendGameMove(widget.roomCode, {
      'type': 'clue_error',
      'error': msg,
      '__to': id,
    });
  }

  /// The offline comparison, rule for rule: a clue that clashes with the
  /// mystery or with an already-kept clue is cancelled, and identical pairs
  /// cancel BOTH.
  void _compareClues() {
    final kept = <Map<String, String>>[];
    final cancelled = <Map<String, String>>[];
    final keptTexts = <String>[];
    for (final c in _clues) {
      final bad = JustOneGame.clashes(c['text']!, _mystery!, keptTexts);
      if (bad) {
        cancelled.add(c);
      } else {
        kept.add(c);
        keptTexts.add(c['text']!);
      }
    }
    final counts = <String, int>{};
    for (final c in _clues) {
      final n = JustOneGame.norm(c['text']!);
      counts[n] = (counts[n] ?? 0) + 1;
    }
    final finalKept = <Map<String, String>>[];
    final finalCancelled = <Map<String, String>>[...cancelled];
    for (final c in kept) {
      if ((counts[JustOneGame.norm(c['text']!)] ?? 0) > 1) {
        finalCancelled.add(c);
      } else {
        finalKept.add(c);
      }
    }
    _kept = finalKept;
    _cancelled = finalCancelled;
    _phase = 'compare';
    _publish();
  }

  void _toGuess() {
    if (!_host || _phase != 'compare') return;
    AudioService.playClick();
    _phase = 'guess';
    _publish();
  }

  void _answer(int seat, {required bool skipped, String guess = ''}) {
    if (!_host || _phase != 'guess' || seat != _guesser) return;
    if (!skipped && guess.trim().isEmpty) {
      _sendError(seat, 'اكتب تخمينك أو اضغط تخطي');
      setState(() {});
      return;
    }
    final correct =
        !skipped && JustOneGame.norm(guess) == JustOneGame.norm(_mystery!);
    if (correct) {
      _won++;
      final name = _names[_guesser];
      _personalWins[name] = (_personalWins[name] ?? 0) + 1;
      _lastResult = 'correct';
      _deck.removeAt(0);
      AudioService.playSuccess();
    } else if (skipped) {
      _lastResult = 'skip';
      _deck.removeAt(0);
      AudioService.playClick();
    } else {
      // Wrong: lose this card AND the next one (official).
      _lastResult = 'wrong';
      _deck.removeAt(0);
      if (_deck.isNotEmpty) _deck.removeAt(0);
      AudioService.playFailure();
    }
    _phase = 'turnEnd';
    _publish();
  }

  void _nextTurn() {
    if (!_host || _phase != 'turnEnd') return;
    AudioService.playClick();
    if (_deck.isEmpty) {
      _phase = 'over';
      AudioService.playWinVoice();
      _publish();
      return;
    }
    _guesser = (_guesser + 1) % _names.length;
    _turn++;
    _resetTurn();
    _publish();
    _sendMystery();
    // The host draws the mystery itself; its own copy must follow the turn or
    // it would sit on "بيجيلك الكلمة" while it is a clue-giver.
    setState(() => _secret = _secretFor());
  }

  void _rematch() {
    if (!_host) return;
    SocketService().sendGameMove(widget.roomCode, {'type': 'reset'});
    setState(() {
      _phase = 'lobby';
      _state = null;
      _secret = null;
      _names = [];
      _deck = [];
      _clues.clear();
      _kept = [];
      _cancelled = [];
      _won = 0;
      _guesser = 0;
      _turn = 0;
      _personalWins.clear();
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
            _secret = null;
            _myClues = 0;
            _guessed = false;
            _entryError = null;
          }
          if (m['turn'] != cur?['turn']) {
            _myClues = 0;
            _guessed = false;
            _entryError = null;
            _clueController.clear();
            _guessController.clear();
          }
          _state = m;
        });
        _maybeAsk();
        break;
      case 'secret':
        if (!_host) {
          setState(
            () => _secret = {
              'game': m['game'],
              'turn': m['turn'],
              'mystery': m['mystery']?.toString(),
            },
          );
        }
        break;
      case 'clue_error':
        if (!_host) setState(() => _entryError = m['error']?.toString());
        break;
      case 'secret_request':
        if (_host && _phase != 'lobby') {
          final seat = _seatOfMsg(m);
          if (seat >= 0 && _givers.contains(seat)) _sendMystery();
        }
        break;
      case 'clue':
        if (_host) {
          final seat = _seatOfMsg(m);
          if (seat >= 0) _submitClue(seat, (m['clue'] ?? '').toString());
        }
        break;
      case 'guess':
        if (_host) {
          final seat = _seatOfMsg(m);
          if (seat >= 0) {
            _answer(
              seat,
              skipped: m['skip'] == true,
              guess: (m['guess'] ?? '').toString(),
            );
          }
        }
        break;
      case 'reset':
        if (!_host) {
          setState(() {
            _state = null;
            _secret = null;
          });
        }
        break;
    }
  }

  void _maybeAsk() {
    final s = _state;
    if (_host || s == null || s['phase'] == 'lobby' || s['phase'] == 'over') {
      return;
    }
    if (s['phase'] != 'clue') return;
    if (_mySeat == (s['guesser'] as int)) return; // the guesser must stay blind
    final sec = _secret;
    if (sec != null && sec['game'] == s['game'] && sec['turn'] == s['turn']) {
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastAsk < 2500) return;
    _lastAsk = now;
    SocketService().sendGameMove(widget.roomCode, {
      'type': 'secret_request',
      ..._who,
    });
  }

  void _sendClue() {
    final text = _clueController.text.trim();
    if (text.isEmpty) {
      setState(() => _entryError = 'اكتب التلميح الأول! ✍️');
      return;
    }
    if (text.contains(' ')) {
      setState(() => _entryError = 'كلمة واحدة بس! 1️⃣');
      return;
    }
    AudioService.playClick();
    setState(() {
      _entryError = null;
      _clueController.clear();
      _myClues++;
    });
    if (_host) {
      _submitClue(_mySeat < 0 ? 0 : _mySeat, text);
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'clue',
        ..._who,
        'clue': text,
      });
    }
  }

  void _sendGuess({required bool skip}) {
    final text = _guessController.text.trim();
    if (!skip && text.isEmpty) {
      setState(() => _entryError = 'اكتب تخمينك أو اضغط تخطي');
      return;
    }
    AudioService.playClick();
    setState(() {
      _guessed = true;
      _entryError = null;
    });
    if (_host) {
      _answer(_mySeat < 0 ? 0 : _mySeat, skipped: skip, guess: text);
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'guess',
        ..._who,
        'skip': skip,
        'guess': text,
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
      gameName: 'just_one',
      title: '1⃣ كلمة واحدة (أونلاين)',
      backgroundColor: FunkyColors.amber,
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
      case 'turnEnd':
        return _turnEnd(s);
      case 'guess':
        return _guessView(s);
      case 'compare':
        return _compare(s);
      default:
        return _clueView(s);
    }
  }

  Widget _lobby() {
    final enough = _roster.length >= widget.minPlayers;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('1️⃣', style: TextStyle(fontSize: 60)),
            const SizedBox(height: 10),
            Text('كلمة واحدة', style: _t(26)),
            const SizedBox(height: 8),
            Text(
              'لعبة تعاونية: كلكم فريق واحد ضد الكروت! واحد يغمّض، والباقي يشوفوا الكلمة ويكتبوا تلميح من كلمة واحدة في سرية. أي تلميحين متشابهين بيتلغوا الاتنين، والمغمّض عنده تخمين واحد بس.',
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
                key: const ValueKey('jo_start'),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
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
              'فاض ${s['deckLeft']} كارت',
              key: const ValueKey('jo_deck'),
              style: _t(14),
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
              'كسبتوا ${s['won']} ⭐',
              key: const ValueKey('jo_won'),
              style: _t(14, color: Colors.white),
              textDirection: TextDirection.rtl,
            ),
          ),
        ],
      ),
    );
  }

  Widget _clueView(Map<String, dynamic> s) {
    final names = _names0(s);
    final guesser = s['guesser'] as int;
    final guesserName = guesser < names.length ? names[guesser] : '';
    final mine = _mySeat < 0 ? 0 : _mySeat;
    final per = (s['cluesPerWriter'] as int?) ?? 1;
    if (mine == guesser) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _header(s),
              const Text('🙈', style: TextStyle(fontSize: 64)),
              const SizedBox(height: 12),
              Text(
                '$guesserName مغمّض!',
                key: const ValueKey('jo_blind'),
                textAlign: TextAlign.center,
                style: _t(24),
                textDirection: TextDirection.rtl,
              ),
              const SizedBox(height: 8),
              Text(
                'متبصش على الشاشة.. الباقي بيكتبوا تلميحاتهم في سرية',
                textAlign: TextAlign.center,
                style: _t(14, w: FontWeight.w600),
                textDirection: TextDirection.rtl,
              ),
            ],
          ),
        ),
      );
    }
    final sec = _secret;
    final haveSecret =
        sec != null && sec['game'] == s['game'] && sec['turn'] == s['turn'];
    final done = _myClues >= per;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(s),
          Text(
            '${names[mine]}، اكتب تلميحك${per == 2 ? ' (${_myClues + 1}/2)' : ''} 🤫',
            key: const ValueKey('jo_clue_title'),
            textAlign: TextAlign.center,
            style: _t(18),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 8),
          _card(
            Center(
              child: haveSecret
                  ? Text(
                      sec['mystery']?.toString() ?? '',
                      key: const ValueKey('jo_mystery'),
                      textAlign: TextAlign.center,
                      style: _t(34),
                    )
                  : Text('بيجيلك الكلمة.. ⏳', style: _t(18)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'كلمة واحدة بس.. وخليه أصلي عشان لو حد كتب زيك هيتلغوا!',
            textAlign: TextAlign.center,
            style: _t(12, w: FontWeight.w600),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 10),
          if (!done) ...[
            TextField(
              key: const ValueKey('jo_clue_field'),
              controller: _clueController,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: _t(20, w: FontWeight.w700),
              decoration: InputDecoration(
                hintText: 'التلميح...',
                hintStyle: _t(
                  16,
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
              onSubmitted: (_) => _sendClue(),
            ),
            if (_entryError != null) ...[
              const SizedBox(height: 6),
              Text(
                _entryError!,
                key: const ValueKey('jo_clue_error'),
                textAlign: TextAlign.center,
                style: _t(13, color: FlatColors.mafia, w: FontWeight.w800),
                textDirection: TextDirection.rtl,
              ),
            ],
            const SizedBox(height: 10),
            _btn(
              'ثبّت التلميح 🔐',
              _sendClue,
              key: const ValueKey('jo_clue_send'),
            ),
          ] else
            Text(
              'تمام ✅ استنى الباقي..',
              key: const ValueKey('jo_submitted'),
              textAlign: TextAlign.center,
              style: _t(15),
            ),
        ],
      ),
    );
  }

  Widget _clueList(Map<String, dynamic> s, String key, Color color) {
    final list = (s[key] as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final names = _names0(s);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final c in list)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: FlatColors.tileWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: color, width: 2),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      c['text'].toString(),
                      textAlign: TextAlign.center,
                      style: _t(18, color: color),
                    ),
                  ),
                  Text(
                    names[(int.tryParse('${c['seat']}') ?? 0).clamp(
                      0,
                      names.length - 1,
                    )],
                    style: _t(
                      11,
                      color: FlatColors.ink.withValues(alpha: 0.55),
                      w: FontWeight.w600,
                    ),
                    textDirection: TextDirection.rtl,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _compare(Map<String, dynamic> s) {
    final names = _names0(s);
    final guesser = s['guesser'] as int;
    final kept = (s['kept'] as List? ?? const []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(s),
        Text(
          'المقارنة! ⚖️',
          key: const ValueKey('jo_compare_title'),
          textAlign: TextAlign.center,
          style: _t(20),
        ),
        const SizedBox(height: 4),
        Text(
          '${guesser < names.length ? names[guesser] : ''} لسه مغمّض.. دي التلميحات بعد الإلغاء',
          textAlign: TextAlign.center,
          style: _t(12, w: FontWeight.w600),
          textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 8),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (kept.isEmpty)
                  Text(
                    'كل التلميحات اتلغت! 😱 الكارت ضاع',
                    textAlign: TextAlign.center,
                    style: _t(16, color: FlatColors.mafia, w: FontWeight.w800),
                    textDirection: TextDirection.rtl,
                  )
                else
                  _clueList(s, 'kept', FlatColors.mintDark),
                if ((s['cancelled'] as List? ?? const []).isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'اتلغوا:',
                    style: _t(13, w: FontWeight.w700),
                    textDirection: TextDirection.rtl,
                  ),
                  _clueList(
                    s,
                    'cancelled',
                    FlatColors.mafia.withValues(alpha: 0.7),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (_host)
          _btn('يلا يخمّن', _toGuess, key: const ValueKey('jo_to_guess'))
        else
          Text('استنى الهوست ⏳', textAlign: TextAlign.center, style: _t(14)),
      ],
    );
  }

  Widget _guessView(Map<String, dynamic> s) {
    final names = _names0(s);
    final guesser = s['guesser'] as int;
    final mine = _mySeat < 0 ? 0 : _mySeat;
    final kept = (s['kept'] as List? ?? const []);
    if (mine != guesser) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(s),
          Text(
            '${guesser < names.length ? names[guesser] : ''}، عينك على التلميحات! 👀',
            textAlign: TextAlign.center,
            style: _t(18),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 10),
          Expanded(
            child: SingleChildScrollView(
              child: kept.isEmpty
                  ? Text(
                      'مفيش تلميحات.. الكارت ضاع',
                      textAlign: TextAlign.center,
                      style: _t(
                        16,
                        color: FlatColors.mafia,
                        w: FontWeight.w800,
                      ),
                      textDirection: TextDirection.rtl,
                    )
                  : _clueList(s, 'kept', FlatColors.mintDark),
            ),
          ),
          Text('مستنيين تخمينه ⏳', textAlign: TextAlign.center, style: _t(14)),
        ],
      );
    }
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(s),
          Text(
            'تخمينك الوحيد.. إيه الكلمة؟ 🎯',
            textAlign: TextAlign.center,
            style: _t(18),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 10),
          if (kept.isEmpty)
            Text(
              'كل التلميحات اتلغت! 😱 الكارت ضاع',
              textAlign: TextAlign.center,
              style: _t(16, color: FlatColors.mafia, w: FontWeight.w800),
              textDirection: TextDirection.rtl,
            )
          else
            _clueList(s, 'kept', FlatColors.mintDark),
          const SizedBox(height: 12),
          if (!_guessed) ...[
            TextField(
              key: const ValueKey('jo_guess_field'),
              controller: _guessController,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: _t(20, w: FontWeight.w700),
              decoration: InputDecoration(
                hintText: 'تخمينك الوحيد...',
                hintStyle: _t(
                  16,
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
              onSubmitted: (_) => _sendGuess(skip: false),
            ),
            if (_entryError != null) ...[
              const SizedBox(height: 6),
              Text(
                _entryError!,
                textAlign: TextAlign.center,
                style: _t(13, color: FlatColors.mafia, w: FontWeight.w800),
                textDirection: TextDirection.rtl,
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _btn(
                    'تخطي ⏭️',
                    () => _sendGuess(skip: true),
                    key: const ValueKey('jo_skip'),
                    color: FlatColors.day,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _btn(
                    'خمّن! 🎯',
                    () => _sendGuess(skip: false),
                    key: const ValueKey('jo_guess_send'),
                  ),
                ),
              ],
            ),
          ] else
            Text(
              'اتبعت.. استنى النتيجة ⏳',
              textAlign: TextAlign.center,
              style: _t(15),
            ),
        ],
      ),
    );
  }

  Widget _turnEnd(Map<String, dynamic> s) {
    final result = s['lastResult']?.toString();
    final (emoji, head, sub) = switch (result) {
      'correct' => ('🎉', 'صح!', 'كارت في الجيب.. كملوا!'),
      'wrong' => (
        '💔',
        'غلط.. كانت "${s['mystery']}"',
        'الكارت ده واللي بعده راحوا',
      ),
      _ => ('⏭️', 'اتخطّت.. كانت "${s['mystery']}"', 'الكارت ده بس اللي راح'),
    };
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _header(s),
            Text(
              '$emoji  $head',
              key: const ValueKey('jo_result'),
              textAlign: TextAlign.center,
              style: _t(24),
            ).animate().scale(duration: 400.ms, curve: Curves.easeOutBack),
            const SizedBox(height: 6),
            Text(
              sub,
              textAlign: TextAlign.center,
              style: _t(14, w: FontWeight.w600),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 18),
            if (_host)
              _btn(
                (s['deckLeft'] as int) <= 0
                    ? 'النتيجة النهائية'
                    : 'الدور الجاي',
                _nextTurn,
                key: const ValueKey('jo_next'),
              )
            else
              Text('استنى الهوست ⏳', style: _t(14)),
          ],
        ),
      ),
    );
  }

  Widget _over(Map<String, dynamic> s) {
    final names = _names0(s);
    final personal = Map<String, dynamic>.from(
      s['personalWins'] as Map? ?? const {},
    );
    final won = s['won'] as int;
    final cards = (s['cards'] as int?) ?? 13;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '🏁',
              style: TextStyle(fontSize: 60),
            ).animate().scale(duration: 500.ms, curve: Curves.elasticOut),
            Text(
              '$won من $cards',
              key: const ValueKey('jo_over_score'),
              style: _t(30),
            ),
            const SizedBox(height: 6),
            Text(
              s['rating']?.toString() ?? '',
              key: const ValueKey('jo_over_title'),
              textAlign: TextAlign.center,
              style: _t(18, color: FlatColors.mintDark, w: FontWeight.w800),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 14),
            _card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'تخمين كل واحد:',
                    style: _t(14),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 6),
                  for (final n in names)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              n,
                              style: _t(15, w: FontWeight.w700),
                              textDirection: TextDirection.rtl,
                            ),
                          ),
                          Text(
                            '${personal[n] ?? 0} صح ⭐',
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
            ),
            const SizedBox(height: 14),
            if (_host)
              _btn('العبوا تاني!', _rematch, key: const ValueKey('jo_again')),
          ],
        ),
      ),
    );
  }
}
