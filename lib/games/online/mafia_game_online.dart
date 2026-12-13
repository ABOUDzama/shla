import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/mafia_game.dart';

/// مافيا أونلاين: same rules as the offline game, one phone each.
///
/// Host-authoritative. Roles live only on the host and travel to their owner
/// with `__to`; the detective's answer is private too. Night actions, the
/// secret day ballot and the win check are the offline ones
/// ([MafiaGame.rolesFor], [MafiaGame.winner], [MafiaGame.breakTie],
/// [MafiaGame.scoreWin]). The 60s discussion and 30s vote are the offline
/// timers, run by the host and published as an absolute deadline so every
/// phone counts down to the same moment; when the vote runs out the host
/// fills the missing ballots at random, like the offline game does.
class MafiaGameOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  /// Smallest room that can start (5 in the app, like the offline game).
  final int minPlayers;

  /// Test hook: force the role layout instead of [MafiaGame.rolesFor].
  final List<String>? debugRoles;

  const MafiaGameOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
    this.minPlayers = 5,
    this.debugRoles,
  });

  @override
  State<MafiaGameOnline> createState() => MafiaGameOnlineState();
}

class MafiaGameOnlineState extends State<MafiaGameOnline> {
  @visibleForTesting
  Map<String, dynamic>? get debugState => _state;
  @visibleForTesting
  Map<String, dynamic>? get debugRole => _role;
  @visibleForTesting
  void debugApplyState(Map<String, dynamic> s) => setState(() => _state = s);
  @visibleForTesting
  void debugApplyRole(Map<String, dynamic> r) => setState(() => _role = r);

  late List<dynamic> _roster;
  final Random _rng = Random();
  Timer? _askTimer;
  Timer? _ticker; // host clock + client countdown repaint

  // Host only.
  List<String> _names = [];
  List<String> _roles = [];
  List<int> _scores = [];
  final Set<int> _alive = {};
  final Set<int> _ready = {};
  final Set<int> _acted = {};
  final Map<int, int> _mafiaVotes = {}; // mafia seat -> victim seat
  int? _protected;
  int? _nightVictim;
  bool _victimSaved = false;
  final Map<int, String> _invest = {}; // detective seat -> last answer
  final Map<int, int> _votes = {}; // voter seat -> suspect seat
  int? _eliminated;
  String? _winnerSide; // village, mafia
  int _dayNumber = 0;
  int _phaseEndsAt = 0;
  String _phase = 'lobby'; // lobby, deal, night, dawn, vote, eliminated, over
  int _gameId = 0;
  int _rev = 0;

  // Everyone.
  Map<String, dynamic>? _state;
  Map<String, dynamic>? _role; // {game, role}
  bool _peek = false;
  int _lastAsk = 0;
  int? _myVote;
  int? _myTarget;
  bool _readyMe = false;
  bool _actedMe = false;

  bool get _host => widget.isHost;

  static const int _discussionSeconds = 60;
  static const int _voteSeconds = 30;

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
    // Repaint the countdown from the published deadline.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_host) {
        _hostTick();
      } else if (_state?['endsAt'] != null) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _askTimer?.cancel();
    _ticker?.cancel();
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

  List<int> get _aliveSeats => [for (final i in _alive) i]..sort();

  // ------------------------------------------------------------ host

  void _startGame() {
    if (!_host || _roster.length < widget.minPlayers) return;
    AudioService.playClick();
    final names = [for (final p in _roster) _nameOf(p)];
    final forced = widget.debugRoles;
    final roles = (forced != null && forced.length == names.length)
        ? List<String>.from(forced)
        : MafiaGame.rolesFor(names.length, _rng);
    _names = names;
    _roles = roles;
    _scores = List<int>.filled(names.length, 0);
    _alive
      ..clear()
      ..addAll([for (var i = 0; i < names.length; i++) i]);
    _ready.clear();
    _dayNumber = 0;
    _gameId = DateTime.now().microsecondsSinceEpoch;
    _winnerSide = null;
    _eliminated = null;
    _acted.clear();
    _mafiaVotes.clear();
    _protected = null;
    _nightVictim = null;
    _victimSaved = false;
    _invest.clear();
    _votes.clear();
    _phaseEndsAt = 0;
    _dayNumber = 1;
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
    'role': _roles[seat],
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
    final res = _invest[seat];
    if (res != null && _phase == 'night') {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'invest',
        'game': _gameId,
        'day': _dayNumber,
        'result': res,
        '__to': id,
      });
    }
  }

  void _publish() {
    final snap = <String, dynamic>{
      'type': 'state',
      'game': _gameId,
      'rev': ++_rev,
      'phase': _phase,
      'day': _dayNumber,
      'names': _names,
      'alive': _aliveSeats,
      'ready': _ready.toList()..sort(),
      'acted': _acted.toList()..sort(),
      'voted': _votes.keys.toList()..sort(),
      'scores': _scores,
      if ((_phase == 'dawn' ||
              _phase == 'vote' ||
              _phase == 'eliminated' ||
              _phase == 'over') &&
          _nightVictim != null)
        'night': {'victim': _nightVictim, 'saved': _victimSaved},
      if (_phase == 'dawn' || _phase == 'vote') 'endsAt': _phaseEndsAt,
      if (_eliminated != null) 'eliminated': _eliminated,
      if (_eliminated != null) 'elimRole': _roles[_eliminated!],
      if (_winnerSide != null) 'winnerSide': _winnerSide,
      if (_phase == 'over') 'roles': _roles,
    };
    SocketService().sendGameMove(widget.roomCode, snap);
    setState(() => _state = snap);
  }

  void _beginNight() {
    _acted.clear();
    _mafiaVotes.clear();
    _protected = null;
    _nightVictim = null;
    _victimSaved = false;
    _invest.clear();
    _votes.clear();
    _eliminated = null;
    _phaseEndsAt = 0;
    _dayNumber++;
    _phase = 'night';
    _peek = false;
    _actedMe = false;
    _myTarget = null;
    _publish();
  }

  void _startNight() {
    if (!_host || _phase != 'deal') return;
    AudioService.playClick();
    _acted.clear();
    _mafiaVotes.clear();
    _protected = null;
    _nightVictim = null;
    _victimSaved = false;
    _invest.clear();
    _votes.clear();
    _eliminated = null;
    _phaseEndsAt = 0;
    _dayNumber = 1;
    _phase = 'night';
    _peek = false;
    _actedMe = false;
    _myTarget = null;
    _publish();
  }

  void _nightAction(int seat, int? target) {
    if (!_host || _phase != 'night' || !_alive.contains(seat)) return;
    final role = _roles[seat];
    if (role == MafiaGame.villager) {
      _acted.add(seat);
      _maybeResolveNight();
      return;
    }
    if (target == null || !_alive.contains(target)) return;
    if (role == MafiaGame.mafia) {
      if (target == seat) return;
      _mafiaVotes[seat] = target;
      _acted.add(seat);
      _maybeResolveNight();
      return;
    }
    if (role == MafiaGame.doctor) {
      _protected = target;
      _acted.add(seat);
      _maybeResolveNight();
      return;
    }
    if (role == MafiaGame.detective) {
      if (target == seat) return;
      final res = _roles[target] == MafiaGame.mafia
          ? 'مافيا 🔫'
          : 'مش مافيا 😶';
      _invest[seat] = res;
      final id = (_roster[seat] as Map)['id'];
      if (id is String) {
        SocketService().sendGameMove(widget.roomCode, {
          'type': 'invest',
          'game': _gameId,
          'day': _dayNumber,
          'result': res,
          '__to': id,
        });
      }
      _publish();
    }
  }

  void _nightDone(int seat) {
    if (!_host || _phase != 'night' || !_alive.contains(seat)) return;
    if (_roles[seat] != MafiaGame.detective) return;
    _acted.add(seat);
    _maybeResolveNight();
  }

  void _maybeResolveNight() {
    if (_acted.length >= _alive.length) {
      _resolveNight();
    } else {
      _publish();
    }
  }

  void _hostResolveNight() {
    if (!_host || _phase != 'night') return;
    AudioService.playClick();
    _resolveNight();
  }

  void _resolveNight() {
    int? victim;
    if (_mafiaVotes.isNotEmpty) {
      final counts = <int, int>{};
      for (final v in _mafiaVotes.values) {
        counts[v] = (counts[v] ?? 0) + 1;
      }
      final top = counts.values.fold(0, max);
      final tied = counts.keys.where((n) => counts[n] == top).toList()..sort();
      victim = tied[_rng.nextInt(tied.length)];
    }
    _nightVictim = victim;
    _victimSaved = victim != null && victim == _protected;
    if (victim != null && !_victimSaved) _alive.remove(victim);
    _winnerSide = MafiaGame.winner(_rolesBySeat, _aliveKeys);
    if (_winnerSide != null) {
      _applyWin();
      _phase = 'over';
      _phaseEndsAt = 0;
      _publish();
      return;
    }
    if (victim != null && !_victimSaved) AudioService.playFailure();
    _phase = 'dawn';
    _phaseEndsAt =
        DateTime.now().millisecondsSinceEpoch + _discussionSeconds * 1000;
    _publish();
  }

  Map<String, String> get _rolesBySeat => {
    for (var i = 0; i < _names.length; i++) '$i': _roles[i],
  };

  Set<String> get _aliveKeys => {for (final i in _alive) '$i'};

  Map<String, int> get _scoresBySeat => {
    for (var i = 0; i < _names.length; i++) '$i': _scores[i],
  };

  void _applyWin() {
    final next = MafiaGame.scoreWin(
      _scoresBySeat,
      _rolesBySeat,
      winnerSide: _winnerSide!,
    );
    _scores = [for (var i = 0; i < _names.length; i++) next['$i'] ?? 0];
    AudioService.playWinVoice();
  }

  void _startVotePhase() {
    if (!_host || _phase != 'dawn') return;
    AudioService.playClick();
    _votes.clear();
    _myVote = null;
    _phase = 'vote';
    _phaseEndsAt = DateTime.now().millisecondsSinceEpoch + _voteSeconds * 1000;
    _publish();
  }

  void _hostTick() {
    if (!_host || _phaseEndsAt == 0) return;
    if (_phase != 'dawn' && _phase != 'vote') return;
    if (DateTime.now().millisecondsSinceEpoch < _phaseEndsAt) return;
    if (_phase == 'dawn') {
      _startVotePhase();
    } else {
      _autoFinishVote();
    }
  }

  void _autoFinishVote() {
    // Time's up: the phones that stayed silent pick at random, like offline.
    final alive = _aliveSeats;
    for (final voter in alive) {
      if (_votes.containsKey(voter)) continue;
      final others = alive.where((n) => n != voter).toList();
      if (others.isEmpty) continue;
      _votes[voter] = others[_rng.nextInt(others.length)];
    }
    _tallyVotes();
  }

  void _castVote(int seat, int votee) {
    if (!_host || _phase != 'vote') return;
    if (!_alive.contains(seat) || !_alive.contains(votee) || votee == seat) {
      return;
    }
    if (_votes.containsKey(seat)) return;
    _votes[seat] = votee;
    if (_votes.length >= _alive.length) {
      _tallyVotes();
    } else {
      _publish();
    }
  }

  void _tallyVotes() {
    final counts = <int, int>{};
    for (final v in _votes.values) {
      counts[v] = (counts[v] ?? 0) + 1;
    }
    if (counts.isEmpty) return;
    final top = counts.values.fold(0, max);
    final tied = counts.keys.where((n) => counts[n] == top).toList()..sort();
    final out = tied[_rng.nextInt(tied.length)];
    _alive.remove(out);
    _eliminated = out;
    _phaseEndsAt = 0;
    _winnerSide = MafiaGame.winner(_rolesBySeat, _aliveKeys);
    if (_winnerSide != null) {
      _applyWin();
      _phase = 'over';
    } else {
      _phase = 'eliminated';
    }
    _publish();
  }

  void _continueAfterElimination() {
    if (!_host || _phase != 'eliminated') return;
    AudioService.playClick();
    _beginNight();
  }

  void _rematch() {
    if (!_host) return;
    SocketService().sendGameMove(widget.roomCode, {'type': 'reset'});
    setState(() {
      _phase = 'lobby';
      _state = null;
      _role = null;
      _names = [];
      _roles = [];
      _scores = [];
      _alive.clear();
      _ready.clear();
      _acted.clear();
      _mafiaVotes.clear();
      _votes.clear();
      _eliminated = null;
      _nightVictim = null;
      _winnerSide = null;
      _phaseEndsAt = 0;
      _dayNumber = 0;
      _peek = false;
      _readyMe = false;
      _actedMe = false;
      _myVote = null;
      _myTarget = null;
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
          if (cur == null || cur['game'] != m['game']) {
            _readyMe = false;
            _actedMe = false;
            _myVote = null;
            _myTarget = null;
          }
          if (m['phase'] == 'vote' && cur?['phase'] != 'vote') _myVote = null;
          if (m['phase'] == 'night' && cur?['phase'] != 'night') {
            _myTarget = null;
            _actedMe = false;
          }
          _state = m;
          if (m['phase'] != cur?['phase']) _peek = false;
        });
        _maybeAsk();
        break;
      case 'role':
        if (!_host) {
          setState(
            () => _role = {'game': m['game'], 'role': m['role']?.toString()},
          );
        }
        break;
      case 'invest':
        if (!_host) {
          setState(() => _investResult = m['result']?.toString());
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
      case 'ready':
        if (_host && _phase == 'deal') {
          final seat = _seatOfMsg(m);
          if (seat > 0 && _ready.add(seat)) _publish();
        }
        break;
      case 'night':
        if (_host && _phase == 'night') {
          final seat = _seatOfMsg(m);
          final t = m['target'];
          if (seat >= 0) _nightAction(seat, t is int ? t : null);
        }
        break;
      case 'night_done':
        if (_host && _phase == 'night') {
          final seat = _seatOfMsg(m);
          if (seat >= 0) _nightDone(seat);
        }
        break;
      case 'vote':
        if (_host && _phase == 'vote') {
          final seat = _seatOfMsg(m);
          final v = m['votee'];
          if (seat >= 0 && v is int) _castVote(seat, v);
        }
        break;
      case 'reset':
        if (!_host) {
          setState(() {
            _state = null;
            _role = null;
            _investResult = null;
          });
        }
        break;
    }
  }

  String? _investResult;

  void _maybeAsk() {
    final s = _state;
    if (_host || s == null || s['phase'] == 'lobby' || s['phase'] == 'over') {
      return;
    }
    final r = _role;
    if (r != null && r['game'] == s['game']) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastAsk < 2500) return;
    _lastAsk = now;
    SocketService().sendGameMove(widget.roomCode, {
      'type': 'role_request',
      ..._who,
    });
  }

  void _sendReady() {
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

  void _sendNight(int? target) {
    AudioService.playClick();
    setState(() {
      _myTarget = target;
      if (target != null) _actedMe = true;
    });
    final seat = _mySeat < 0 ? 0 : _mySeat;
    if (_host) {
      _nightAction(seat, target);
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'night',
        ..._who,
        'target': target,
      });
    }
  }

  void _sendNightDone() {
    AudioService.playClick();
    setState(() {
      _actedMe = true;
      _investResult = null;
    });
    final seat = _mySeat < 0 ? 0 : _mySeat;
    if (_host) {
      _nightDone(seat);
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'night_done',
        ..._who,
      });
    }
  }

  void _sendVote(int votee) {
    AudioService.playClick();
    setState(() => _myVote = votee);
    final seat = _mySeat < 0 ? 0 : _mySeat;
    if (_host) {
      _castVote(seat, votee);
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'vote',
        ..._who,
        'votee': votee,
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

  String _roleLabel(String role) {
    switch (role) {
      case MafiaGame.mafia:
        return 'مافيا 🔫';
      case MafiaGame.doctor:
        return 'دكتور 🩺';
      case MafiaGame.detective:
        return 'محقق 🕵';
      default:
        return 'من المدنيين 🧑';
    }
  }

  String _roleEmoji(String role) {
    switch (role) {
      case MafiaGame.mafia:
        return '🔫';
      case MafiaGame.doctor:
        return '🩺';
      case MafiaGame.detective:
        return '🕵';
      default:
        return '🧑';
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: 'mafia',
      title: 'مافيا (أونلاين)',
      backgroundColor: FunkyColors.coral,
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
      case 'eliminated':
        return _eliminatedView(s);
      case 'vote':
        return _vote(s);
      case 'dawn':
        return _dawn(s);
      case 'night':
        return _night(s);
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
            const Text('🔫', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 12),
            Text('مافيا', style: _t(28)),
            const SizedBox(height: 8),
            Text(
              'الليل بيجمع والمافيا بتختار ضحية في السر، والدكتور بيحمي والمحقق بيكشف. بالنهار كلكم تتناقشوا وتصوّتوا تشيلوا واحد. المدنيين يكسبوا لو خلصوا على المافيا، والمافيا تكسب لو بقوا زيهم عددًا.',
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
                key: const ValueKey('mafia_start'),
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
      ((s[key] as List?) ?? const []).map((e) => e as int).toList();

  Widget _deal(Map<String, dynamic> s) {
    final names = _names0(s);
    final seat = _mySeat < 0 ? 0 : _mySeat;
    final role = _role;
    final ready = role != null && role['game'] == s['game'];
    final myRole = ready ? role['role']?.toString() : null;
    final readySeats = _seats(s, 'ready');
    final readyCount = _host
        ? _ready.length
        : readySeats.length + (_readyMe && !readySeats.contains(seat) ? 1 : 0);
    final done = _host ? _ready.contains(seat) : _readyMe;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('توزيع الأدوار 🤫', textAlign: TextAlign.center, style: _t(20)),
        const SizedBox(height: 12),
        Expanded(
          child: _card(
            Center(
              child: !ready
                  ? Text('بيجيلك دورك.. ⏳', style: _t(18))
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
                        const SizedBox(height: 14),
                        Text(
                          _roleEmoji(myRole ?? ''),
                          style: const TextStyle(fontSize: 52),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _roleLabel(myRole ?? ''),
                          key: const ValueKey('mafia_card'),
                          textAlign: TextAlign.center,
                          style: _t(28),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'افتكر دورك كويس.. ومتوريهوش لحد!',
                          textAlign: TextAlign.center,
                          style: _t(
                            13,
                            color: FlatColors.ink.withValues(alpha: 0.7),
                            w: FontWeight.w600,
                          ),
                          textDirection: TextDirection.rtl,
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          key: const ValueKey('mafia_hide'),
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
                          'شوف دورك يا ${names.isEmpty ? '' : names[seat]}',
                          () {
                            AudioService.playClick();
                            setState(() => _peek = true);
                          },
                          key: const ValueKey('mafia_peek'),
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
          '$readyCount من ${_seats(s, 'alive').length} شافوا دورهم',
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
            _sendReady,
            key: const ValueKey('mafia_ready'),
            color: FlatColors.tilePastels[2],
          )
        else if (_host)
          _btn(
            'ابدأ الليل',
            _startNight,
            key: const ValueKey('mafia_night_start'),
            color: FlatColors.tilePastels[2],
          )
        else
          Text('استنى الهوست يبدأ الليل ⏳', style: _t(14)),
      ],
    );
  }

  bool get _amAlive {
    final s = _state;
    if (s == null) return true;
    return _seats(s, 'alive').contains(_mySeat < 0 ? 0 : _mySeat);
  }

  Widget _night(Map<String, dynamic> s) {
    final names = _names0(s);
    final seat = _mySeat < 0 ? 0 : _mySeat;
    final role = _role?['role']?.toString();
    final acted = _seats(s, 'acted');
    if (!_amAlive) {
      return Column(
        children: [
          Expanded(
            child: _spectator(
              'إنت بره اللعب 👻',
              'اتفرج على الباقي وهم بيلعبوا',
            ),
          ),
          if (_host)
            _btn(
              'خلص الليل',
              _hostResolveNight,
              key: const ValueKey('mafia_night_force'),
              color: FlatColors.tilePastels[3],
            ),
        ],
      );
    }
    if (_investResult != null) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'الليل ${s['day']} 🌙',
                style: _t(
                  14,
                  color: FlatColors.ink.withValues(alpha: 0.7),
                  w: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              _card(
                Center(
                  child: Text(
                    _investResult!,
                    key: const ValueKey('mafia_invest'),
                    textAlign: TextAlign.center,
                    style: _t(34),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _btn(
                'تمام',
                _sendNightDone,
                key: const ValueKey('mafia_act_done'),
                color: FlatColors.tilePastels[2],
              ),
            ],
          ),
        ),
      );
    }
    if (_actedMe || (_host && acted.contains(seat))) {
      return Column(
        children: [
          Expanded(
            child: _spectator(
              'تمام 🌙',
              _myTarget != null && _myTarget! < names.length
                  ? 'اخترت ${names[_myTarget!]}.. مستنيين الباقي'
                  : 'مستنيين باقي اللاعبين يخلصوا الليل',
            ),
          ),
          if (_host)
            _btn(
              'خلص الليل',
              _hostResolveNight,
              key: const ValueKey('mafia_night_force'),
              color: FlatColors.tilePastels[3],
            ),
        ],
      );
    }
    final candidates = role == MafiaGame.doctor
        ? _seats(s, 'alive')
        : _seats(s, 'alive').where((i) => i != seat).toList();
    final prompt = switch (role) {
      MafiaGame.mafia => 'إنت مافيا 🔫 اختار ضحيتك:',
      MafiaGame.doctor => 'إنت الدكتور 🩺 اختار مين تحمي:',
      MafiaGame.detective => 'إنت المحقق 🕵 اختار مين تحقق فيه:',
      _ => 'ميعملش حاجة بالليل 😴',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'الليل ${s['day']} 🌙',
          textAlign: TextAlign.center,
          style: _t(
            14,
            color: FlatColors.ink.withValues(alpha: 0.7),
            w: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          prompt,
          key: const ValueKey('mafia_night_prompt'),
          textAlign: TextAlign.center,
          style: _t(20),
        ),
        const SizedBox(height: 14),
        if (role == null || role == MafiaGame.villager)
          Expanded(
            child: Center(
              child: _btn(
                'تمام',
                () => _sendNight(null),
                key: const ValueKey('mafia_act_done'),
                color: FlatColors.tilePastels[0],
              ),
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              itemCount: candidates.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, k) {
                final i = candidates[k];
                return GestureDetector(
                  key: ValueKey('mafia_target_$i'),
                  onTap: () => _sendNight(i),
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
        if (_host) ...[
          const SizedBox(height: 8),
          _btn(
            'خلص الليل',
            _hostResolveNight,
            key: const ValueKey('mafia_night_force'),
            color: FlatColors.tilePastels[3],
          ),
        ],
      ],
    );
  }

  Widget _spectator(String title, String sub) => Center(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, key: const ValueKey('mafia_wait'), style: _t(24)),
          const SizedBox(height: 10),
          Text(
            sub,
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

  String _clock(Map<String, dynamic> s) {
    final ends = s['endsAt'];
    if (ends is! int || ends == 0) return '';
    final left = ((ends - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
    return left <= 0 ? '0' : '$left';
  }

  Widget _dawn(Map<String, dynamic> s) {
    final names = _names0(s);
    final n = s['night'] as Map?;
    final victim = n?['victim'];
    final saved = n?['saved'] == true;
    final text = victim == null
        ? 'الليلة دي عدّت بسلام 😴'
        : saved
        ? 'المافيا حاولت تاخد ${names[victim as int]} بس الدكتور أنقذه! 🩺'
        : 'المافيا أخدت ${names[victim as int]} 💀';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'الصبح ${s['day']} ☀',
          textAlign: TextAlign.center,
          style: _t(
            14,
            color: FlatColors.ink.withValues(alpha: 0.7),
            w: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: _card(
            Center(
              child: Text(
                text,
                key: const ValueKey('mafia_dawn'),
                textAlign: TextAlign.center,
                style: _t(24),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'اتناقشوا.. وبعدين صوّتوا تشيلوا أكتر واحد مشكوك فيه',
          textAlign: TextAlign.center,
          style: _t(
            14,
            color: FlatColors.ink.withValues(alpha: 0.75),
            w: FontWeight.w600,
          ),
          textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: FlatColors.tilePastels[4],
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '⏱️ وقت المناقشة: ${_clock(s)}',
            key: const ValueKey('mafia_discuss_timer'),
            textAlign: TextAlign.center,
            style: _t(16),
          ),
        ),
        const SizedBox(height: 12),
        if (_host)
          _btn(
            'ابدأ التصويت',
            _startVotePhase,
            key: const ValueKey('mafia_start_vote'),
            color: FlatColors.tilePastels[4],
          )
        else
          Text(
            'الهوست هيبدأ التصويت لما الوقت يخلص',
            textAlign: TextAlign.center,
            style: _t(
              13,
              color: FlatColors.ink.withValues(alpha: 0.7),
              w: FontWeight.w600,
            ),
            textDirection: TextDirection.rtl,
          ),
      ],
    );
  }

  Widget _vote(Map<String, dynamic> s) {
    final names = _names0(s);
    final seat = _mySeat < 0 ? 0 : _mySeat;
    final alive = _seats(s, 'alive');
    final voted = _seats(s, 'voted');
    if (!alive.contains(seat)) {
      return _spectator('إنت بره اللعب 👻', 'اتفرج على التصويت');
    }
    final mine = _myVote;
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
          'يا ${names[seat]}، مين أكتر واحد مشكوك فيه؟',
          textAlign: TextAlign.center,
          style: _t(20),
        ),
        const SizedBox(height: 6),
        Text(
          '⏱️ باقي ${_clock(s)} ث للتصويت',
          key: const ValueKey('mafia_vote_timer'),
          textAlign: TextAlign.center,
          style: _t(
            15,
            color: FlatColors.ink.withValues(alpha: 0.75),
            w: FontWeight.bold,
          ),
          textDirection: TextDirection.rtl,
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
                        key: const ValueKey('mafia_voted'),
                        style: _t(20),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${voted.length} من ${alive.length} صوّتوا',
                        style: _t(
                          14,
                          color: FlatColors.ink.withValues(alpha: 0.7),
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
                      key: ValueKey('mafia_vote_$i'),
                      onTap: () => _sendVote(i),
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
      ],
    );
  }

  Widget _eliminatedView(Map<String, dynamic> s) {
    final names = _names0(s);
    final seat = s['eliminated'] as int;
    final role = s['elimRole']?.toString() ?? '';
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'المجموعة قررت! ⚖️',
              style: _t(
                16,
                color: FlatColors.ink.withValues(alpha: 0.75),
                w: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              names[seat],
              key: const ValueKey('mafia_elim_name'),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _t(34),
            ),
            const SizedBox(height: 8),
            Text(
              'كان ${_roleLabel(role)}',
              key: const ValueKey('mafia_elim_role'),
              textAlign: TextAlign.center,
              style: _t(20, w: FontWeight.bold),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 28),
            if (_host)
              _btn(
                'كمّلوا',
                _continueAfterElimination,
                key: const ValueKey('mafia_next'),
                color: FlatColors.tilePastels[4],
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
    final scores = (s['scores'] as List).cast<int>();
    final roles = ((s['roles'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();
    final title = s['winnerSide'] == 'village'
        ? 'المدنيون كسبوا! 🎉'
        : 'المافيا كسبت! 🔫';
    final order = [for (var i = 0; i < names.length; i++) i]
      ..sort((a, b) => scores[b].compareTo(scores[a]));
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              key: const ValueKey('mafia_over_title'),
              textAlign: TextAlign.center,
              style: _t(26),
            ),
            const SizedBox(height: 18),
            for (final i in order)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  '${names[i]} (${roles.length > i ? _roleLabel(roles[i]) : ''}): ${scores[i]}',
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
                key: const ValueKey('mafia_again'),
                color: FlatColors.tilePastels[2],
              ),
          ],
        ),
      ),
    );
  }
}
