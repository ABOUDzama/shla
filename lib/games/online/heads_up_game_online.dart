import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../data/heads_up_data.dart';
import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';

/// خمّنها أونلاين: same rules as the offline game, one phone each.
///
/// Host-authoritative like the other ports. The deck is built on the host from
/// the categories the host picked, and the current word is PUBLIC state: the
/// friends need it to describe, and the guesser's own screen shows it on their
/// forehead exactly like the offline game. Only the GUESSER's phone answers
/// (tilt down/up with the same -6.5 / +6.5 thresholds and the same 900ms
/// debounce, or the صح/تخطي buttons), and the host keeps the deck, the passed
/// queue that brings a skipped word back, the score and the clock. The host
/// runs the 3-2-1 countdown and the turn clock as absolute `startsAt`/`endsAt`
/// stamps so every phone counts down to the same moment.
class HeadsUpGameOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  /// Smallest room that can start (2 in the app, like the offline game).
  final int minPlayers;

  /// Test hook: shorten the turn instead of the 45/60/90 choices.
  final int? debugTurnSeconds;

  const HeadsUpGameOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
    this.minPlayers = 2,
    this.debugTurnSeconds,
  });

  @override
  State<HeadsUpGameOnline> createState() => HeadsUpGameOnlineState();
}

class HeadsUpGameOnlineState extends State<HeadsUpGameOnline> {
  @visibleForTesting
  Map<String, dynamic>? get debugState => _state;

  @visibleForTesting
  void debugApply(Map<String, dynamic> s) => setState(() => _state = s);

  late List<dynamic> _roster;
  Timer? _ticker;
  StreamSubscription? _accelSub;
  DateTime _lastAnswer = DateTime.fromMillisecondsSinceEpoch(0);

  // Host only.
  List<String> _names = [];
  List<int> _scores = [];
  final Set<int> _cats = {0};
  late int _turnSeconds;
  int _rounds = 1;
  List<String> _deck = [];
  int _deckPointer = 0;
  final List<String> _passedQueue = [];
  int _guesser = 0;
  int _round = 1;
  String? _word;
  int _turnScore = 0;
  final List<Map<String, dynamic>> _turnWords = [];
  int _startsAt = 0;
  int _endsAt = 0;
  String _phase = 'setup'; // setup, pass, play, summary, over
  int _gameId = 0;
  int _rev = 0;

  // Everyone.
  Map<String, dynamic>? _state;
  bool _tiltOn = false;

  bool get _host => widget.isHost;

  @override
  void initState() {
    super.initState();
    _roster = List<dynamic>.from(widget.roomPlayers ?? const []);
    _turnSeconds = widget.debugTurnSeconds ?? 60;
    final s = SocketService().socket;
    s.on('game_move', _onMove);
    s.on('players_updated', _onPlayers);
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _accelSub?.cancel();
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

  /// socket.io hands a reconnected phone a new id, so the player name is the
  /// stable fallback key (the server keeps the seat across a reconnect).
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

  void _buildDeck() {
    _deck = [];
    for (final i in _cats) {
      final words = headsUpCategories[i]['words'] as List;
      _deck.addAll(words.map((w) => w.toString()));
    }
    _deck.shuffle();
    _deckPointer = 0;
  }

  String _nextWord() {
    if (_deckPointer < _deck.length) return _deck[_deckPointer++];
    if (_passedQueue.isNotEmpty) return _passedQueue.removeAt(0);
    // Deck exhausted: reshuffle, like the offline game.
    _deck.shuffle();
    _deckPointer = 0;
    return _deck[_deckPointer++];
  }

  void _startGame() {
    if (!_host || _roster.length < widget.minPlayers) return;
    AudioService.playClick();
    _names = [for (final p in _roster) _nameOf(p)];
    _scores = List<int>.filled(_names.length, 0);
    _guesser = 0;
    _round = 1;
    _word = null;
    _turnWords.clear();
    _turnScore = 0;
    _passedQueue.clear();
    _gameId = DateTime.now().microsecondsSinceEpoch;
    _buildDeck();
    _phase = 'pass';
    _publish();
  }

  void _startTurn() {
    if (!_host || _phase != 'pass') return;
    AudioService.playClick();
    final now = DateTime.now().millisecondsSinceEpoch;
    _turnWords.clear();
    _passedQueue.clear();
    _turnScore = 0;
    _word = _nextWord();
    _startsAt = now + 3200; // 3-2-1
    _endsAt = _startsAt + _turnSeconds * 1000;
    _phase = 'play';
    _publish();
  }

  void _markAnswer(bool correct) {
    if (!_host || _phase != 'play' || _word == null) return;
    final now = DateTime.now();
    if (now.difference(_lastAnswer).inMilliseconds < 900) return;
    _lastAnswer = now;
    _turnWords.add({'word': _word, 'correct': correct});
    if (correct) {
      _turnScore++;
      AudioService.playSuccess();
    } else {
      _passedQueue.add(_word!);
      AudioService.playClick();
    }
    _word = _nextWord();
    _publish();
  }

  void _endTurn() {
    if (!_host || _phase != 'play') return;
    AudioService.playFailure();
    if (_guesser >= 0 && _guesser < _scores.length) {
      _scores[_guesser] += _turnScore;
    }
    _phase = 'summary';
    _publish();
  }

  void _nextTurn() {
    if (!_host || _phase != 'summary') return;
    AudioService.playClick();
    if (_guesser + 1 < _names.length) {
      _guesser++;
    } else {
      _guesser = 0;
      _round++;
      if (_round > _rounds) {
        _phase = 'over';
        AudioService.playWinVoice();
        _publish();
        return;
      }
    }
    _word = null;
    _phase = 'pass';
    _publish();
  }

  void _rematch() {
    if (!_host) return;
    SocketService().sendGameMove(widget.roomCode, {'type': 'reset'});
    setState(() {
      _phase = 'setup';
      _state = null;
      _names = [];
      _scores = [];
      _deck = [];
      _deckPointer = 0;
      _passedQueue.clear();
      _guesser = 0;
      _round = 1;
      _word = null;
      _turnWords.clear();
      _turnScore = 0;
    });
  }

  Map<String, dynamic> _snapshot() {
    return <String, dynamic>{
      'type': 'state',
      'game': _gameId,
      'rev': ++_rev,
      'phase': _phase,
      'round': _round,
      'rounds': _rounds,
      'turnSeconds': _turnSeconds,
      'names': List<String>.from(_names),
      'scores': List<int>.from(_scores),
      'guesser': _guesser,
      'cats': [for (final i in _cats) headsUpCategories[i]['name'].toString()],
      if (_word != null) 'word': _word,
      'startsAt': _startsAt,
      'endsAt': _endsAt,
      'turnScore': _turnScore,
      'turnWords': [for (final w in _turnWords) Map<String, dynamic>.from(w)],
    };
  }

  void _publish() {
    if (!_host) return;
    final snap = _snapshot();
    SocketService().sendGameMove(widget.roomCode, snap);
    setState(() => _state = snap);
  }

  /// The tilt only exists on a phone; the test and desktop hosts have no
  /// accelerometer channel and the buttons are the answer.
  bool get _tiltSupported {
    try {
      return Platform.isAndroid || Platform.isIOS;
    } catch (_) {
      return false;
    }
  }

  void _tick() {
    if (!mounted) return;
    _syncTilt();
    if (_host) {
      if (_phase == 'play' &&
          DateTime.now().millisecondsSinceEpoch >= _endsAt) {
        _endTurn();
        return;
      }
      if (_phase == 'play') setState(() {});
      return;
    }
    final s = _state;
    if (s != null && s['phase'] == 'play') setState(() {});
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
        setState(() => _state = m);
        _syncTilt();
        break;
      case 'start_turn':
        if (_host && _phase == 'pass') {
          final seat = _seatOfMsg(m);
          if (seat < 0 || seat == _guesser) _startTurn();
        }
        break;
      case 'answer':
        if (_host && _phase == 'play') {
          final seat = _seatOfMsg(m);
          if (seat == _guesser) _markAnswer(m['correct'] == true);
        }
        break;
      case 'reset':
        if (!_host) setState(() => _state = null);
        break;
    }
  }

  void _sendStartTurn() {
    AudioService.playClick();
    if (_host) {
      _startTurn();
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'start_turn',
        ..._who,
      });
    }
  }

  void _sendAnswer(bool correct) {
    AudioService.playClick();
    if (_host) {
      _markAnswer(correct);
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'answer',
        ..._who,
        'correct': correct,
      });
    }
  }

  /// Tilt down = correct, tilt up = pass, with the offline thresholds. Only
  /// the guesser's phone listens.
  void _syncTilt() {
    final s = _state;
    final mine = _mySeat < 0 ? 0 : _mySeat;
    final should =
        s != null && s['phase'] == 'play' && (s['guesser'] as int) == mine;
    if (should == _tiltOn) return;
    _tiltOn = should;
    _accelSub?.cancel();
    _accelSub = null;
    if (!should || !_tiltSupported) return;
    try {
      _accelSub = accelerometerEventStream().listen((e) {
        if (!mounted || !_tiltOn) return;
        if (e.z < -6.5) {
          _sendAnswer(true);
        } else if (e.z > 6.5) {
          _sendAnswer(false);
        }
      }, onError: (_) {});
    } catch (_) {
      // No accelerometer (desktop/test): the buttons still work.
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
    padding: const EdgeInsets.all(20),
    decoration: FlatDecor.card(radius: 26),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: 'heads_up',
      title: 'خمّنها (أونلاين)',
      backgroundColor: FunkyColors.sky,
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
    if (s == null) return _setup();
    switch (s['phase']) {
      case 'over':
        return _over(s);
      case 'summary':
        return _summary(s);
      case 'play':
        return _play(s);
      case 'pass':
        return _pass(s);
      default:
        return _setup();
    }
  }

  Widget _setup() {
    final enough = _roster.length >= widget.minPlayers;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: Text('🤔', style: TextStyle(fontSize: 44))),
                const SizedBox(height: 6),
                Center(child: Text('خمّنها', style: _t(22))),
                const SizedBox(height: 6),
                Text(
                  'حط الموبايل على جبهتك وشاشتك وشها لأصحابك! هما يوصفوا الكلمة وانت تخمّن بصوت عالي. ميّل لتحت = صح، لفوق = تخطي.',
                  textAlign: TextAlign.center,
                  style: _t(13, w: FontWeight.w600),
                  textDirection: TextDirection.rtl,
                ),
                const SizedBox(height: 10),
                if (_host) ...[
                  Text(
                    'اختار الأقسام:',
                    style: _t(18),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: List.generate(headsUpCategories.length, (i) {
                      final cat = headsUpCategories[i];
                      final sel = _cats.contains(i);
                      return GestureDetector(
                        key: ValueKey('hu_cat_$i'),
                        onTap: () {
                          AudioService.playClick();
                          setState(() {
                            if (sel && _cats.length > 1) {
                              _cats.remove(i);
                            } else {
                              _cats.add(i);
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: sel ? FlatColors.detective : Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: FlatColors.ink, width: 2),
                          ),
                          child: Text(
                            '${cat['icon']} ${cat['name']}',
                            style: _t(
                              13,
                              color: sel ? Colors.white : FlatColors.ink,
                              w: FontWeight.w800,
                            ),
                            textDirection: TextDirection.rtl,
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'وقت الدور:',
                    style: _t(18),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [45, 60, 90].map((sec) {
                      final sel = _turnSeconds == sec;
                      return Expanded(
                        child: GestureDetector(
                          key: ValueKey('hu_sec_$sec'),
                          onTap: () {
                            AudioService.playClick();
                            setState(() => _turnSeconds = sec);
                          },
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: sel ? FlatColors.mintDark : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: FlatColors.ink,
                                width: 2,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                '$sec ثانية',
                                style: _t(
                                  14,
                                  color: sel ? Colors.white : FlatColors.ink,
                                  w: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'عدد الجولات:',
                    style: _t(18),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [1, 2, 3].map((r) {
                      final sel = _rounds == r;
                      return Expanded(
                        child: GestureDetector(
                          key: ValueKey('hu_rounds_$r'),
                          onTap: () {
                            AudioService.playClick();
                            setState(() => _rounds = r);
                          },
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: sel ? FlatColors.mintDark : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: FlatColors.ink,
                                width: 2,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                '$r',
                                style: _t(
                                  15,
                                  color: sel ? Colors.white : FlatColors.ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'اللاعبين: ${_roster.length} (أقل حاجة ${widget.minPlayers})',
                    style: _t(13, w: FontWeight.w600),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 6),
                ] else
                  Text(
                    'استنى الهوست يجهز اللعبة ⏳',
                    textAlign: TextAlign.center,
                    style: _t(15),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          // Bottom gap keeps the floating AI button off the start button.
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 64),
          child: _host
              ? _btn(
                  'ابدأ اللعبة',
                  enough ? _startGame : null,
                  key: const ValueKey('hu_start'),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  List<String> _names0(Map<String, dynamic> s) =>
      (s['names'] as List).map((e) => e.toString()).toList();

  Widget _pass(Map<String, dynamic> s) {
    final names = _names0(s);
    final guesser = s['guesser'] as int;
    final name = guesser < names.length ? names[guesser] : '';
    final mine = _mySeat < 0 ? 0 : _mySeat;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'الجولة ${s['round']} من ${s['rounds']}',
              style: _t(16, w: FontWeight.w700),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 12),
            _card(
              Column(
                children: [
                  const Text('📲', style: TextStyle(fontSize: 56)),
                  const SizedBox(height: 10),
                  Text(
                    'الدور على $name',
                    key: const ValueKey('hu_guesser_name'),
                    textAlign: TextAlign.center,
                    style: _t(24),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'هيحطه على جبهته والكل هيوصف له الكلمات',
                    textAlign: TextAlign.center,
                    style: _t(14, w: FontWeight.w600),
                    textDirection: TextDirection.rtl,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (mine == guesser)
              _btn('يلا نبدأ!', _sendStartTurn, key: const ValueKey('hu_go'))
            else
              Text(
                'استنى $name يبدأ ⏳',
                textAlign: TextAlign.center,
                style: _t(14),
              ),
          ],
        ),
      ),
    );
  }

  Widget _play(Map<String, dynamic> s) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final startsAt = (s['startsAt'] as int?) ?? 0;
    final endsAt = (s['endsAt'] as int?) ?? 0;
    final counting = now < startsAt;
    final left = ((endsAt - now) / 1000).ceil().clamp(0, 999);
    final turnSeconds = (s['turnSeconds'] as int?) ?? 60;
    final mine = _mySeat < 0 ? 0 : _mySeat;
    final iAmGuesser = mine == (s['guesser'] as int);
    final names = _names0(s);
    final guesser = s['guesser'] as int;
    if (counting) {
      final n = ((startsAt - now) / 1000).ceil();
      return Center(
        child: Text('$n', key: const ValueKey('hu_countdown'), style: _t(120))
            .animate(key: ValueKey('hu_cd_$n'))
            .scale(duration: 400.ms, curve: Curves.elasticOut),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              '⭐ ${s['turnScore']}',
              key: const ValueKey('hu_score'),
              style: _t(20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: (left / turnSeconds).clamp(0.0, 1.0),
                  minHeight: 14,
                  backgroundColor: Colors.white,
                  valueColor: AlwaysStoppedAnimation(
                    left > 10 ? FlatColors.mintDark : FlatColors.mafia,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '$left',
              key: const ValueKey('hu_timer'),
              style: _t(
                20,
                color: left > 10 ? FlatColors.ink : FlatColors.mafia,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          iAmGuesser
              ? 'حط الموبايل على جبهتك!'
              : '${guesser < names.length ? names[guesser] : ''} بيخمّن.. وصفوا له!',
          textAlign: TextAlign.center,
          style: _t(13, w: FontWeight.w600),
          textDirection: TextDirection.rtl,
        ),
        Expanded(
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                s['word']?.toString() ?? '',
                key: ValueKey('hu_word_${s['word']}'),
                textAlign: TextAlign.center,
                style: _t(46),
                textDirection: TextDirection.rtl,
              ),
            ),
          ),
        ),
        if (iAmGuesser)
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  key: const ValueKey('hu_pass'),
                  onPressed: () => _sendAnswer(false),
                  icon: const Icon(Icons.skip_next, size: 28),
                  label: Text('تخطي', style: _t(20)),
                  style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                    backgroundColor: FlatColors.day,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  key: const ValueKey('hu_correct'),
                  onPressed: () => _sendAnswer(true),
                  icon: const Icon(Icons.check_circle, size: 28),
                  label: Text('صح!', style: _t(20)),
                  style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                    backgroundColor: FlatColors.mintDark,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
            ],
          )
        else if (_host)
          // Host tool, like مافيا's close-the-night button: the clock still
          // ends the turn on its own.
          TextButton(
            key: const ValueKey('hu_force'),
            onPressed: _endTurn,
            child: Text('اقفل الدور ⏰', style: _t(14)),
          )
        else
          Text(
            'ميّل الموبايل: لتحت = صح، لفوق = تخطي',
            textAlign: TextAlign.center,
            style: _t(12, w: FontWeight.w600),
            textDirection: TextDirection.rtl,
          ),
      ],
    );
  }

  Widget _summary(Map<String, dynamic> s) {
    final names = _names0(s);
    final guesser = s['guesser'] as int;
    final name = guesser < names.length ? names[guesser] : '';
    final words = (s['turnWords'] as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final isLast =
        guesser + 1 >= names.length &&
        (s['round'] as int) >= (s['rounds'] as int);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'خلص وقت $name! ⏰',
          key: const ValueKey('hu_summary_title'),
          textAlign: TextAlign.center,
          style: _t(22),
          textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 4),
        Text(
          'جاب ${s['turnScore']} صح',
          key: const ValueKey('hu_summary_score'),
          textAlign: TextAlign.center,
          style: _t(18, color: FlatColors.mintDark, w: FontWeight.w800),
          textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Container(
            decoration: FlatDecor.card(radius: 20),
            child: ListView.separated(
              padding: const EdgeInsets.all(10),
              itemCount: words.length,
              separatorBuilder: (_, _) => const Divider(height: 8),
              itemBuilder: (context, i) {
                final w = words[i];
                final ok = w['correct'] == true;
                return Row(
                  children: [
                    Icon(
                      ok ? Icons.check_circle : Icons.skip_next,
                      color: ok ? FlatColors.mintDark : FlatColors.day,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        w['word'].toString(),
                        style: _t(16, w: FontWeight.w700),
                        textDirection: TextDirection.rtl,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_host)
          _btn(
            isLast ? 'النتيجة النهائية' : 'الدور الجاي',
            _nextTurn,
            key: const ValueKey('hu_next'),
          )
        else
          Text('استنى الهوست ⏳', textAlign: TextAlign.center, style: _t(14)),
      ],
    );
  }

  Widget _over(Map<String, dynamic> s) {
    final names = _names0(s);
    final scores = List<int>.from(s['scores'] as List);
    final order = [for (var i = 0; i < names.length; i++) i]
      ..sort((a, b) => scores[b].compareTo(scores[a]));
    final best = order.isEmpty ? 0 : scores[order.first];
    final top = [
      for (final i in order)
        if (scores[i] == best) names[i],
    ].join(' و ');
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '🏆',
              style: TextStyle(fontSize: 64),
            ).animate().scale(duration: 500.ms, curve: Curves.elasticOut),
            Text(
              best == 0
                  ? 'تعادل! محدش جاب ولا نقطة 🤝'
                  : '$top ${top.contains(' و ') ? 'كسبوا!' : 'كسب!'}',
              key: const ValueKey('hu_over_title'),
              textAlign: TextAlign.center,
              style: _t(26),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 14),
            _card(
              Column(
                children: [
                  for (var k = 0; k < order.length; k++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Text('${k + 1}', style: _t(16)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              names[order[k]],
                              style: _t(16, w: FontWeight.w700),
                              textDirection: TextDirection.rtl,
                            ),
                          ),
                          Text(
                            '${scores[order[k]]} ⭐',
                            style: _t(
                              16,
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
            const SizedBox(height: 16),
            if (_host)
              _btn('العبوا تاني!', _rematch, key: const ValueKey('hu_again')),
          ],
        ),
      ),
    );
  }
}
