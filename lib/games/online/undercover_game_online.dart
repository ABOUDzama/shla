import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/undercover_game.dart';

/// أندر كافر أونلاين: same rules as the offline game, one phone each.
///
/// Host-authoritative. The host deals the word pair and the roles. A player's
/// word travels only to that player, addressed with `__to`; the public
/// snapshot carries phases, who is alive, who has voted (never for whom),
/// the tally result and the scores. Mr. White's guess is typed on his own
/// phone and checked by the host with [UndercoverGame.normalizeGuess].
/// Roles and words stay the same all game; only the vote resets each round
/// ([UndercoverGame.winner] / [UndercoverGame.scoreWin] do the rules).
class UndercoverGameOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  /// Smallest room that can start (4 in the app, like the offline game).
  final int minPlayers;

  /// Test hook: force the role layout instead of [UndercoverGame.rolesFor].
  final List<String>? debugRoles;

  const UndercoverGameOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
    this.minPlayers = 4,
    this.debugRoles,
  });

  @override
  State<UndercoverGameOnline> createState() => UndercoverGameOnlineState();
}

class UndercoverGameOnlineState extends State<UndercoverGameOnline> {
  /// Test hooks.
  @visibleForTesting
  Map<String, dynamic>? get debugState => _state;
  @visibleForTesting
  Map<String, dynamic>? get debugRole => _role;
  @visibleForTesting
  String? get debugCivWord => _civWord;

  late List<dynamic> _roster;
  final Random _rng = Random();
  Timer? _askTimer;
  final TextEditingController _guessController = TextEditingController();

  // Host only (the secrets live here).
  List<String> _names = [];
  List<String> _roles = [];
  List<int> _scores = [];
  final Set<int> _ousted = {};
  final Set<int> _ready = {};
  final Map<int, int> _votes = {}; // voter seat -> votee seat (secret)
  final Set<int> _usedPairs = {};
  String? _civWord;
  String? _ucWord;
  int? _oustedSeat;
  String? _winnerSide; // civilians, infiltrators, mrwhite
  int? _mrWhiteCracker;
  int _round = 0;
  String _phase = 'lobby'; // lobby, deal, play, vote, mrwhite, reveal, over
  int _gameId = 0;
  int _rev = 0;

  // Everyone.
  Map<String, dynamic>? _state;
  Map<String, dynamic>? _role; // {game, round, word?} word null = Mr. White
  bool _peek = false;
  int _lastAsk = 0;

  bool get _host => widget.isHost;

  @override
  void initState() {
    super.initState();
    _roster = List<dynamic>.from(widget.roomPlayers ?? const []);
    final s = SocketService().socket;
    s.on('game_move', _onMove);
    s.on('players_updated', _onPlayers);
    if (!_host) {
      _askTimer = Timer.periodic(
        const Duration(seconds: 3),
        (_) => _maybeAsk(),
      );
    }
  }

  @override
  void dispose() {
    _askTimer?.cancel();
    _guessController.dispose();
    final s = SocketService().socket;
    s.off('game_move', _onMove);
    s.off('players_updated', _onPlayers);
    super.dispose();
  }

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

  /// Seat of the sender. socket.io gives a reconnected phone a new id, so a
  /// message that raced the reconnect still carries the old one; the player
  /// name is the stable key (the server keeps the seat across a reconnect).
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

  List<int> get _aliveSeats => [
    for (var i = 0; i < _names.length; i++)
      if (!_ousted.contains(i)) i,
  ];

  // ------------------------------------------------------------ host

  void _startGame() {
    if (!_host || _roster.length < widget.minPlayers) return;
    AudioService.playClick();
    final names = [for (final p in _roster) _nameOf(p)];
    final forced = widget.debugRoles;
    final roles = (forced != null && forced.length == names.length)
        ? List<String>.from(forced)
        : UndercoverGame.rolesFor(names.length, _rng);
    final available = <int>[
      for (var i = 0; i < UndercoverGame.wordPairs.length; i++)
        if (!_usedPairs.contains(i)) i,
    ];
    final pairIndex = available[_rng.nextInt(available.length)];
    _usedPairs.add(pairIndex);
    final pair = UndercoverGame.wordPairs[pairIndex];
    _names = names;
    _roles = roles;
    _scores = List<int>.filled(names.length, 0);
    _civWord = pair[0];
    _ucWord = pair[1];
    _ousted.clear();
    _ready.clear();
    _votes.clear();
    _oustedSeat = null;
    _winnerSide = null;
    _mrWhiteCracker = null;
    _round = 0;
    _gameId = DateTime.now().microsecondsSinceEpoch;
    _phase = 'deal';
    _peek = false;
    _publish();
    for (var seat = 1; seat < _roster.length; seat++) {
      _sendRole(seat);
    }
    setState(() => _role = _roleFor(0));
  }

  Map<String, dynamic> _roleFor(int seat) => {
    'game': _gameId,
    'round': _round,
    if (_roles[seat] != UndercoverGame.mrWhite)
      'word': _roles[seat] == UndercoverGame.civilian ? _civWord : _ucWord,
  };

  void _sendRole(int seat) {
    if (seat <= 0 || seat >= _roster.length || _phase == 'lobby') return;
    final id = (_roster[seat] as Map)['id'];
    if (id is! String) return;
    SocketService().sendGameMove(widget.roomCode, {
      'type': 'role',
      ..._roleFor(seat),
      '__to': id,
    });
  }

  void _publish() {
    final snap = <String, dynamic>{
      'type': 'state',
      'game': _gameId,
      'rev': ++_rev,
      'phase': _phase,
      'round': _round,
      'names': _names,
      'alive': _aliveSeats,
      'ousted': _ousted.toList()..sort(),
      'ready': _ready.toList()..sort(),
      'voted': _votes.keys.toList()..sort(),
      'scores': _scores,
      if (_oustedSeat != null) 'oustedSeat': _oustedSeat,
      if (_oustedSeat != null &&
          (_phase == 'mrwhite' || _phase == 'reveal' || _phase == 'over'))
        'reveal': {'seat': _oustedSeat, 'role': _roles[_oustedSeat!]},
      if (_winnerSide != null) 'winnerSide': _winnerSide,
      if (_mrWhiteCracker != null) 'mrWhiteCracker': _mrWhiteCracker,
      if (_phase == 'over') 'civWord': _civWord,
      if (_phase == 'over') 'roles': _roles,
    };
    SocketService().sendGameMove(widget.roomCode, snap);
    setState(() => _state = snap);
  }

  void _beginDescribing() {
    if (!_host || _phase != 'deal') return;
    AudioService.playClick();
    _phase = 'play';
    _peek = false;
    _publish();
  }

  void _beginVoting() {
    if (!_host || _phase != 'play') return;
    AudioService.playClick();
    _votes.clear();
    _peek = false;
    _phase = 'vote';
    _publish();
  }

  void _castVote(int votee) {
    if (!_host || _phase != 'vote') return;
    final seat = 0;
    if (_ousted.contains(seat) || _votes.containsKey(seat)) return;
    if (_ousted.contains(votee) || votee == seat) return;
    AudioService.playClick();
    _votes[seat] = votee;
    if (_votes.length >= _aliveSeats.length) {
      _tally();
    } else {
      _publish();
    }
  }

  void _hostTally() {
    if (!_host || _phase != 'vote' || _votes.isEmpty) return;
    AudioService.playClick();
    _tally();
  }

  void _tally() {
    final counts = <int, int>{};
    for (final v in _votes.values) {
      counts[v] = (counts[v] ?? 0) + 1;
    }
    final top = counts.values.fold(0, max);
    final tied = counts.keys.where((n) => counts[n] == top).toList()..sort();
    final ousted = tied[_rng.nextInt(tied.length)];
    _ousted.add(ousted);
    _oustedSeat = ousted;
    if (_roles[ousted] == UndercoverGame.mrWhite) {
      _phase = 'mrwhite';
      _publish();
      return;
    }
    _winnerSide = UndercoverGame.winner(_rolesBySeat, _oustedKeys);
    if (_winnerSide != null) {
      _applyWin();
      _phase = 'over';
      AudioService.playWinVoice();
    } else {
      _phase = 'reveal';
    }
    _publish();
  }

  Map<String, String> get _rolesBySeat => {
    for (var i = 0; i < _names.length; i++) '$i': _roles[i],
  };

  Map<String, int> get _scoresBySeat => {
    for (var i = 0; i < _names.length; i++) '$i': _scores[i],
  };

  Set<String> get _oustedKeys => {for (final i in _ousted) '$i'};

  void _applyWin() {
    final next = UndercoverGame.scoreWin(
      _scoresBySeat,
      _rolesBySeat,
      winnerSide: _winnerSide!,
      mrWhiteCracker: _mrWhiteCracker == null ? null : '$_mrWhiteCracker',
    );
    _scores = [for (var i = 0; i < _names.length; i++) next['$i'] ?? 0];
  }

  void _onGuess(int seat, String word) {
    if (!_host || _phase != 'mrwhite' || _oustedSeat != seat) return;
    if (UndercoverGame.normalizeGuess(word) ==
        UndercoverGame.normalizeGuess(_civWord!)) {
      _winnerSide = 'mrwhite';
      _mrWhiteCracker = seat;
      _applyWin();
      _phase = 'over';
      AudioService.playWinVoice();
      _publish();
      return;
    }
    _winnerSide = UndercoverGame.winner(_rolesBySeat, _oustedKeys);
    if (_winnerSide != null) {
      _applyWin();
      _phase = 'over';
      AudioService.playWinVoice();
    } else {
      _phase = 'reveal';
      AudioService.playFailure();
    }
    _publish();
  }

  void _nextRound() {
    if (!_host || _phase != 'reveal') return;
    AudioService.playClick();
    _round++;
    _oustedSeat = null;
    _votes.clear();
    _phase = 'vote';
    _publish();
  }

  void _rematch() {
    if (!_host) return;
    SocketService().sendGameMove(widget.roomCode, {'type': 'reset'});
    setState(() {
      _phase = 'lobby';
      _state = null;
      _role = null;
      _oustedSeat = null;
      _winnerSide = null;
      _mrWhiteCracker = null;
      _votes.clear();
      _ready.clear();
      _ousted.clear();
      _names = [];
      _roles = [];
      _scores = [];
      _civWord = null;
      _ucWord = null;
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
          if (cur != null && cur['game'] != m['game']) _role = null;
          // A fresh game (also after a reset, when cur is null) must forget
          // the previous game's ready/vote/guess flags.
          if (cur == null || cur['game'] != m['game']) {
            _readyMe = false;
            _myVote = null;
            _guessSent = false;
          }
          if (m['phase'] == 'vote' && m['round'] != cur?['round']) {
            _myVote = null;
          }
          _state = m;
          if (m['round'] != cur?['round'] || m['phase'] != cur?['phase']) {
            _peek = false;
          }
        });
        _maybeAsk();
        break;
      case 'role':
        if (!_host) {
          setState(
            () => _role = {
              'game': m['game'],
              'round': m['round'],
              if (m['word'] != null) 'word': m['word'].toString(),
            },
          );
        }
        break;
      case 'role_request':
        if (_host && _phase != 'lobby') {
          final seat = _seatOfMsg(m);
          if (seat > 0) {
            _sendRole(seat);
            _publish();
          }
        }
        break;
      case 'vote':
        if (_host && _phase == 'vote') {
          final seat = _seatOfMsg(m);
          final votee = m['votee'];
          if (seat < 0 || votee is! int) return;
          if (_ousted.contains(seat) || _votes.containsKey(seat)) return;
          if (votee == seat || _ousted.contains(votee)) return;
          _votes[seat] = votee;
          if (_votes.length >= _aliveSeats.length) {
            _tally();
          } else {
            _publish();
          }
        }
        break;
      case 'ready':
        if (_host && (_phase == 'deal' || _phase == 'play')) {
          final seat = _seatOfMsg(m);
          if (seat > 0 && !_ousted.contains(seat) && _ready.add(seat)) {
            _publish();
          }
        }
        break;
      case 'guess':
        if (_host) {
          final seat = _seatOfMsg(m);
          if (seat >= 0) _onGuess(seat, (m['word'] ?? '').toString());
        }
        break;
      case 'reset':
        if (!_host) {
          setState(() {
            _state = null;
            _role = null;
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
    final r = _role;
    if (r != null && r['game'] == s['game'] && r['round'] == s['round']) {
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastAsk < 2500) return;
    _lastAsk = now;
    SocketService().sendGameMove(widget.roomCode, {
      'type': 'role_request',
      ..._who,
    });
  }

  void _sendVote(int votee) {
    AudioService.playClick();
    setState(() => _myVote = votee);
    SocketService().sendGameMove(widget.roomCode, {
      'type': 'vote',
      ..._who,
      'votee': votee,
    });
  }

  int? _myVote; // guest only: what I tapped this round

  void _markReady() {
    AudioService.playClick();
    setState(() {
      _peek = false;
      _readyMe = true;
    });
    final seat = _mySeat < 0 ? 0 : _mySeat;
    if (_host) {
      if (_ready.add(seat)) _publish();
    } else {
      SocketService().sendGameMove(widget.roomCode, {'type': 'ready', ..._who});
    }
  }

  bool _readyMe = false;

  void _sendGuess() {
    final word = _guessController.text.trim();
    if (word.isEmpty) return;
    AudioService.playClick();
    SocketService().sendGameMove(widget.roomCode, {
      'type': 'guess',
      ..._who,
      'word': word,
    });
    setState(() => _guessSent = true);
  }

  bool _guessSent = false;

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
          backgroundColor: color ?? FlatColors.tilePastels[2],
          foregroundColor: FlatColors.ink,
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

  String _roleText(String role) {
    switch (role) {
      case UndercoverGame.undercover:
        return 'أندر كافر 🥷';
      case UndercoverGame.mrWhite:
        return 'مستر وايت 👤';
      default:
        return 'من المدنيين 🧑';
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: 'undercover',
      title: 'أندر كافر (أونلاين)',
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
      case 'mrwhite':
        return _mrWhite(s);
      case 'reveal':
        return _revealView(s);
      case 'vote':
        return _vote(s);
      case 'play':
        return _play(s);
      default:
        return _deal(s);
    }
  }

  Widget _lobby() {
    final enough = _roster.length >= widget.minPlayers;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🥷', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 12),
            Text('أندر كافر', style: _t(28)),
            const SizedBox(height: 8),
            Text(
              'المدنيين كلهم معاهم نفس الكلمة، والأندر كافر معاه كلمة تانية قريبة منها، ومستر وايت مفيش معاه كلمة خالص. كل واحد يوصف كلمته من غير ما يقولها، وبعدين صوّتوا على المشكوك فيه.',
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
            const SizedBox(height: 20),
            if (_host)
              _btn(
                'ابدأ اللعبة',
                enough ? _startGame : null,
                key: const ValueKey('uc_start'),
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

  List<int> _seats(Map<String, dynamic> s, String key) =>
      (s[key] as List).map((e) => e as int).toList();

  Widget _deal(Map<String, dynamic> s) {
    final names = _names0(s);
    final seat = _mySeat < 0 ? 0 : _mySeat;
    final role = _role;
    final ready = role != null && role['game'] == s['game'];
    final word = ready ? role['word']?.toString() : null;
    final readySeats = _seats(s, 'ready');
    final alive = _seats(s, 'alive');
    final readyCount = _host
        ? _ready.length
        : readySeats.length + (_readyMe && !readySeats.contains(seat) ? 1 : 0);
    final done = _host ? _ready.contains(seat) : _readyMe;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'توزيع الأدوار 🤫',
          textAlign: TextAlign.center,
          style: _t(20, color: FlatColors.ink),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _card(
            Center(
              child: !ready
                  ? Text('بيجيلك كلمتك.. ⏳', style: _t(18))
                  : _peek
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          names.isEmpty ? '' : names[seat],
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _t(
                            18,
                            color: FlatColors.ink.withValues(alpha: 0.75),
                            w: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (word == null)
                          Text(
                            'مفيش كلمة ليك 😶\nإنت مستر وايت.. اتفرج وخمّن!',
                            key: const ValueKey('uc_card_text'),
                            textAlign: TextAlign.center,
                            style: _t(22),
                          )
                        else
                          Text(
                            word,
                            key: const ValueKey('uc_card_text'),
                            textAlign: TextAlign.center,
                            style: _t(40),
                          ),
                        const SizedBox(height: 14),
                        TextButton(
                          key: const ValueKey('uc_hide'),
                          onPressed: () => setState(() => _peek = false),
                          child: Text('خبّي الكارت', style: _t(14)),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('🤫', style: TextStyle(fontSize: 52)),
                        const SizedBox(height: 12),
                        _btn(
                          names.isEmpty
                              ? 'شوف كلمتك'
                              : 'شوف كلمتك يا ${names[seat]}',
                          () {
                            AudioService.playClick();
                            setState(() => _peek = true);
                          },
                          key: const ValueKey('uc_peek'),
                          color: FlatColors.tilePastels[0],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'بس إنت اللي يشوف!',
                          style: _t(
                            13,
                            color: FlatColors.ink.withValues(alpha: 0.7),
                            w: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '${done ? 'تمام ✅' : 'لسه مستنيين'} $readyCount من ${alive.length} شافوا كلمتهم',
          textAlign: TextAlign.center,
          style: _t(
            13,
            color: FlatColors.ink.withValues(alpha: 0.7),
            w: FontWeight.w600,
          ),
          textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 8),
        if (!done && ready)
          _btn(
            'فهمت ✅',
            _markReady,
            key: const ValueKey('uc_ready'),
            color: FlatColors.tilePastels[2],
          )
        else if (_host)
          _btn(
            'ابدأ الوصف',
            _beginDescribing,
            key: const ValueKey('uc_describe'),
            color: FlatColors.tilePastels[2],
          )
        else
          Text('استنى الهوست يبدأ الوصف ⏳', style: _t(14)),
      ],
    );
  }

  /// The player's own card, small and hidden by default (they may re-check
  /// their word while describing; the offline game keeps it in their head).
  Widget _myWordChip(Map<String, dynamic> s) {
    final role = _role;
    if (role == null || role['game'] != s['game'])
      return const SizedBox.shrink();
    final word = role['word']?.toString();
    return TextButton(
      key: const ValueKey('uc_mypeek'),
      onPressed: () => setState(() => _peek = !_peek),
      child: Text(
        _peek ? (word ?? 'إنت مستر وايت 👤') : 'شوف كلمتك 👀',
        key: const ValueKey('uc_myword'),
        style: _t(15, color: FlatColors.ink, w: FontWeight.w900),
      ),
    );
  }

  Widget _play(Map<String, dynamic> s) {
    final names = _names0(s);
    final alive = _seats(s, 'alive');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'الوصف 🗣️',
          textAlign: TextAlign.center,
          style: _t(20, color: FlatColors.ink),
        ),
        const SizedBox(height: 6),
        Text(
          'كل واحد يوصف كلمته من غير ما ينطقها.. وخلوا بالكم من اللي بيتهرب!',
          textAlign: TextAlign.center,
          style: _t(
            13,
            color: FlatColors.ink.withValues(alpha: 0.7),
            w: FontWeight.w600,
          ),
          textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 10),
        _myWordChip(s),
        const SizedBox(height: 6),
        Expanded(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            children: [
              for (final i in alive)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: FlatDecor.card(radius: 18),
                    child: Text(
                      names[i],
                      textAlign: TextAlign.center,
                      style: _t(16, w: FontWeight.w700),
                      textDirection: TextDirection.rtl,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_host)
          _btn(
            'خلصنا الوصف.. التصويت ⚖️',
            _beginVoting,
            key: const ValueKey('uc_to_vote'),
            color: FlatColors.tilePastels[4],
          )
        else
          Text(
            'استنى الهوست يفتح التصويت ⏳',
            textAlign: TextAlign.center,
            style: _t(14),
          ),
      ],
    );
  }

  Widget _vote(Map<String, dynamic> s) {
    final names = _names0(s);
    final alive = _seats(s, 'alive');
    final voted = _seats(s, 'voted');
    final seat = _mySeat < 0 ? 0 : _mySeat;
    final out = !alive.contains(seat);
    final mine = _host ? _votes[0] : _myVote;
    final myName = names.isEmpty ? '' : names[seat];
    if (out) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('👀', style: TextStyle(fontSize: 56)),
              const SizedBox(height: 12),
              Text('إنت بره اللعب', style: _t(24)),
              const SizedBox(height: 8),
              Text(
                'اتفرج على الباقي وهما بيتصوّتوا',
                textAlign: TextAlign.center,
                style: _t(
                  14,
                  color: FlatColors.ink.withValues(alpha: 0.7),
                  w: FontWeight.w600,
                ),
                textDirection: TextDirection.rtl,
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'التصويت ⚖️',
          textAlign: TextAlign.center,
          style: _t(
            14,
            color: FlatColors.ink.withValues(alpha: 0.7),
            w: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'يا $myName، مين أكتر واحد مشكوك فيه؟',
          textAlign: TextAlign.center,
          style: _t(20),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: mine != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('✅', style: TextStyle(fontSize: 48)),
                      const SizedBox(height: 10),
                      Text(
                        'صوتك اتسجل',
                        key: const ValueKey('uc_voted'),
                        style: _t(20),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${voted.length} من ${alive.length} صوّتوا',
                        key: const ValueKey('uc_voted_count'),
                        style: _t(
                          14,
                          color: FlatColors.ink.withValues(alpha: 0.7),
                          w: FontWeight.w600,
                        ),
                        textDirection: TextDirection.rtl,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'التصويت سرّي.. محدش يعرف صوت مين',
                        style: _t(
                          12,
                          color: FlatColors.ink.withValues(alpha: 0.6),
                          w: FontWeight.w600,
                        ),
                        textDirection: TextDirection.rtl,
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  itemCount: alive.where((i) => i != seat).length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, k) {
                    final i = alive.where((i) => i != seat).elementAt(k);
                    return GestureDetector(
                      key: ValueKey('uc_vote_$i'),
                      onTap: _host ? () => _castVote(i) : () => _sendVote(i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                        decoration: FlatDecor.card(radius: 20),
                        child: Text(
                          names[i],
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _t(18),
                          textDirection: TextDirection.rtl,
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (_host)
          _btn(
            'احسب الأصوات ⚖️',
            _votes.isEmpty ? null : _hostTally,
            key: const ValueKey('uc_tally'),
            color: FlatColors.tilePastels[4],
          )
        else
          Text(
            '${voted.length} من ${alive.length} صوّتوا',
            textAlign: TextAlign.center,
            style: _t(
              14,
              color: FlatColors.ink.withValues(alpha: 0.7),
              w: FontWeight.w600,
            ),
            textDirection: TextDirection.rtl,
          ),
      ],
    );
  }

  Widget _revealView(Map<String, dynamic> s) {
    final names = _names0(s);
    final r = Map<String, dynamic>.from(s['reveal'] as Map);
    final seat = r['seat'] as int;
    final role = r['role'].toString();
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'اتصوّت عليه! ⚖️',
              style: _t(
                16,
                color: FlatColors.ink.withValues(alpha: 0.75),
                w: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              names[seat],
              key: const ValueKey('uc_reveal_name'),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _t(34),
            ),
            const SizedBox(height: 8),
            Text(
              'كان ${_roleText(role)}',
              key: const ValueKey('uc_reveal_role'),
              textAlign: TextAlign.center,
              style: _t(20, w: FontWeight.bold),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 28),
            if (_host)
              _btn(
                'كمّلوا',
                _nextRound,
                key: const ValueKey('uc_next'),
                color: FlatColors.tilePastels[4],
              )
            else
              Text('استنى الهوست ⏳', style: _t(14)),
          ],
        ),
      ),
    );
  }

  Widget _mrWhite(Map<String, dynamic> s) {
    final names = _names0(s);
    final seat = (s['reveal'] as Map)['seat'] as int;
    final iAmWhite = (_mySeat < 0 ? 0 : _mySeat) == seat;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'مستر وايت انكشف! 👤',
              key: const ValueKey('uc_white_title'),
              textAlign: TextAlign.center,
              style: _t(22),
            ),
            const SizedBox(height: 8),
            Text(names[seat], textAlign: TextAlign.center, style: _t(26)),
            const SizedBox(height: 8),
            Text(
              'كان مستر وايت 👤',
              textAlign: TextAlign.center,
              style: _t(18, w: FontWeight.bold),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 20),
            if (iAmWhite && !_guessSent) ...[
              Text(
                'لو خمّنت كلمة المدنيين تكسب فورًا.. اكتب تخمينك:',
                textAlign: TextAlign.center,
                style: _t(
                  15,
                  color: FlatColors.ink.withValues(alpha: 0.75),
                  w: FontWeight.w600,
                ),
                textDirection: TextDirection.rtl,
              ),
              const SizedBox(height: 16),
              TextField(
                key: const ValueKey('uc_guess_field'),
                controller: _guessController,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: _t(20, w: FontWeight.bold),
                decoration: InputDecoration(
                  hintText: 'كلمة المدنيين...',
                  hintStyle: _t(
                    16,
                    color: FlatColors.ink.withValues(alpha: 0.5),
                    w: FontWeight.w600,
                  ),
                  filled: true,
                  fillColor: FlatColors.bg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: (_) => _sendGuess(),
              ),
              const SizedBox(height: 14),
              _btn(
                'خمّن!',
                _sendGuess,
                key: const ValueKey('uc_guess_btn'),
                color: FlatColors.tilePastels[4],
              ),
            ] else if (iAmWhite)
              Text(
                'مستنيين نتيجة تخمينك.. ⏳',
                textAlign: TextAlign.center,
                style: _t(15),
              )
            else
              Text(
                'مستنيين تخمين مستر وايت... ⏳',
                textAlign: TextAlign.center,
                style: _t(15),
              ),
          ],
        ),
      ),
    );
  }

  Widget _over(Map<String, dynamic> s) {
    final names = _names0(s);
    final scores = (s['scores'] as List).cast<int>();
    final roles = (s['roles'] as List).map((e) => e.toString()).toList();
    final title = s['mrWhiteCracker'] != null
        ? 'مستر وايت خمّن الكلمة! 👤'
        : s['winnerSide'] == 'civilians'
        ? 'المدنيون كسبوا! 🎉'
        : 'المتسللون كسبوا! 🥷';
    final order = [for (var i = 0; i < names.length; i++) i]
      ..sort((a, b) => scores[b].compareTo(scores[a]));
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              key: const ValueKey('uc_over_title'),
              textAlign: TextAlign.center,
              style: _t(26),
            ),
            const SizedBox(height: 8),
            Text(
              'كلمة المدنيين كانت: ${s['civWord']}',
              key: const ValueKey('uc_civ_word'),
              textAlign: TextAlign.center,
              style: _t(
                15,
                color: FlatColors.ink.withValues(alpha: 0.75),
                w: FontWeight.w600,
              ),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 20),
            for (final i in order)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  '${names[i]} (${_roleText(roles[i])}): ${scores[i]}',
                  textAlign: TextAlign.center,
                  style: _t(
                    16,
                    color: FlatColors.ink.withValues(alpha: 0.8),
                    w: FontWeight.w600,
                  ),
                  textDirection: TextDirection.rtl,
                ),
              ),
            const SizedBox(height: 24),
            if (_host)
              _btn(
                'العب تاني',
                _rematch,
                key: const ValueKey('uc_again'),
                color: FlatColors.tilePastels[2],
              ),
          ],
        ),
      ),
    );
  }
}
