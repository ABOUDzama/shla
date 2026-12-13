import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/spy_game.dart';

/// الجاسوس أونلاين: same rules as the offline game, one phone each.
///
/// Host-authoritative. The host picks the location and the spy. The secret
/// (location, or "you are the spy") travels only to its owner, addressed
/// with `__to`; the public snapshot never carries it until the reveal.
/// Rounds = number of players; caught spy: everyone else +2, spy escapes: +3
/// (the offline [SpyGame.scoreRound]). The host taps the accused player, as
/// the phone holder does offline.
class SpyGameOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  /// Smallest room that can start (3 in the app, like the offline game).
  final int minPlayers;

  const SpyGameOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
    this.minPlayers = 3,
  });

  @override
  State<SpyGameOnline> createState() => SpyGameOnlineState();
}

class SpyGameOnlineState extends State<SpyGameOnline> {
  /// Test hooks.
  @visibleForTesting
  Map<String, dynamic>? get debugState => _state;
  @visibleForTesting
  Map<String, dynamic>? get debugRole => _role;

  late List<dynamic> _roster;
  final Random _rng = Random();
  Timer? _askTimer;

  // Host only (the secret lives here).
  int _spySeat = 0;
  String _location = '';
  final Set<String> _used = {};
  List<String> _names = [];
  List<int> _scores = [];
  int _round = 0; // rounds already finished
  String _phase = 'lobby'; // lobby, play, reveal, over
  Map<String, dynamic>? _reveal;
  int _gameId = 0;
  int _rev = 0;

  // Everyone.
  Map<String, dynamic>? _state;
  Map<String, dynamic>? _role; // {game, round, spy, location?}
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
    final s = SocketService().socket;
    s.off('game_move', _onMove);
    s.off('players_updated', _onPlayers);
    super.dispose();
  }

  String _nameOf(dynamic p) =>
      ((p is Map ? (p['name'] ?? p['playerName']) : null) ?? '?').toString();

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

  // ------------------------------------------------------------ host

  int get _totalRounds => _names.length;

  void _startGame() {
    if (!_host || _roster.length < widget.minPlayers) return;
    AudioService.playClick();
    _names = [for (final p in _roster) _nameOf(p)];
    _scores = List<int>.filled(_names.length, 0);
    _used.clear();
    _round = 0;
    _gameId = DateTime.now().microsecondsSinceEpoch;
    _dealRound();
  }

  void _dealRound() {
    final available = spyLocations
        .where((l) => !_used.contains(l))
        .toList(growable: false);
    _location = available[_rng.nextInt(available.length)];
    _used.add(_location);
    _spySeat = _rng.nextInt(_names.length);
    _phase = 'play';
    _reveal = null;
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
    'spy': seat == _spySeat,
    if (seat != _spySeat) 'location': _location,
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
      'totalRounds': _totalRounds,
      'names': _names,
      'scores': _scores,
      if (_reveal != null) 'reveal': _reveal,
    };
    SocketService().sendGameMove(widget.roomCode, snap);
    setState(() => _state = snap);
  }

  void _accuse(int seat) {
    if (!_host || _phase != 'play') return;
    AudioService.playClick();
    final caught = seat == _spySeat;
    final scores = SpyGame.scoreRound(
      {for (var i = 0; i < _names.length; i++) '$i': _scores[i]},
      spy: '$_spySeat',
      spyCaught: caught,
    );
    _scores = [for (var i = 0; i < _names.length; i++) scores['$i'] ?? 0];
    _reveal = {
      'accused': seat,
      'caught': caught,
      'spy': _spySeat,
      'location': _location,
    };
    _phase = 'reveal';
    _publish();
    if (caught) {
      AudioService.playSuccess();
    } else {
      AudioService.playFailure();
    }
  }

  void _next() {
    if (!_host || _phase != 'reveal') return;
    AudioService.playClick();
    _round++;
    if (_round >= _totalRounds) {
      _phase = 'over';
      _reveal = null;
      _publish();
    } else {
      _dealRound();
    }
  }

  void _rematch() {
    if (!_host) return;
    SocketService().sendGameMove(widget.roomCode, {'type': 'reset'});
    setState(() {
      _phase = 'lobby';
      _state = null;
      _role = null;
      _reveal = null;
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
          _state = m;
          if (m['round'] != cur?['round']) _peek = false;
        });
        _maybeAsk();
        break;
      case 'role':
        if (!_host) {
          setState(
            () => _role = {
              'game': m['game'],
              'round': m['round'],
              'spy': m['spy'] == true,
              if (m['location'] != null) 'location': m['location'].toString(),
            },
          );
        }
        break;
      case 'role_request':
        if (_host && _phase != 'lobby') {
          final seat = _seatOfSid(m['sid']);
          if (seat > 0) {
            _sendRole(seat);
            _publish();
          }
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
      'sid': SocketService().socket.id,
    });
  }

  // ------------------------------------------------------------- UI

  TextStyle _t(double size, {Color? color, FontWeight w = FontWeight.w900}) =>
      flatCairo(fontSize: size, fontWeight: w, color: color ?? FlatColors.ink);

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

  Widget _card(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: FlatDecor.card(radius: 26),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: 'spy',
      title: 'الجاسوس (أونلاين)',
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
      case 'reveal':
        return _revealView(s);
      default:
        return _play(s);
    }
  }

  Widget _lobby() {
    final enough = _roster.length >= widget.minPlayers;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🕵️', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 12),
            Text('الجاسوس', style: _t(28)),
            const SizedBox(height: 8),
            Text(
              'الكل يشوف نفس المكان في سرية.. إلا جاسوس واحد ميعرفش! سألوا بعض أسئلة وخمنوا مين الجاسوس قبل ما يعرف المكان.',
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
                key: const ValueKey('spy_start'),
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

  Widget _play(Map<String, dynamic> s) {
    final names = _names0(s);
    final role = _role;
    final ready =
        role != null &&
        role['game'] == s['game'] &&
        role['round'] == s['round'];
    final isSpy = ready && role['spy'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'الجولة ${(s['round'] as int) + 1} من ${s['totalRounds']}',
          textAlign: TextAlign.center,
          style: _t(14, color: FlatColors.ink.withValues(alpha: 0.75)),
        ),
        const SizedBox(height: 12),
        Expanded(
          flex: 3,
          child: _card(
            Center(
              child: !ready
                  ? Text('بيجيلك كارتك.. ⏳', style: _t(18))
                  : _peek
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          isSpy ? '🕵️' : '📍',
                          style: const TextStyle(fontSize: 52),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          isSpy ? 'أنت الجاسوس!' : '${role['location']}',
                          key: const ValueKey('spy_card_text'),
                          textAlign: TextAlign.center,
                          style: _t(
                            30,
                            color: isSpy ? FlatColors.mafia : FlatColors.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isSpy
                              ? 'خمّن المكان من أسئلة الشلة من غير ما حد يشك فيك'
                              : 'احفظ المكان كويس.. وفيه جاسوس بينكم ميعرفوش',
                          textAlign: TextAlign.center,
                          style: _t(
                            13,
                            color: FlatColors.ink.withValues(alpha: 0.7),
                            w: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          key: const ValueKey('spy_hide'),
                          onPressed: () => setState(() => _peek = false),
                          child: Text('خبّي الكارت', style: _t(14)),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('🤐', style: TextStyle(fontSize: 52)),
                        const SizedBox(height: 12),
                        _btn(
                          'شوف كارتك',
                          () {
                            AudioService.playClick();
                            setState(() => _peek = true);
                          },
                          key: const ValueKey('spy_peek'),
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
          _host
              ? 'سألوا بعض عن المكان.. ولما تتفقوا، دوس على الجاسوس!'
              : 'سألوا بعض عن المكان.. والهوست هيختار الجاسوس لما تتفقوا',
          textAlign: TextAlign.center,
          style: _t(
            14,
            color: FlatColors.ink.withValues(alpha: 0.75),
            w: FontWeight.w600,
          ),
          textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 8),
        if (_host)
          Expanded(
            flex: 3,
            child: ListView(
              physics: const BouncingScrollPhysics(),
              children: [
                for (var i = 0; i < names.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _btn(
                      '${names[i]}',
                      () => _accuse(i),
                      key: ValueKey('spy_accuse_$i'),
                      color: FlatColors.tilePastels[3],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _scoreList(Map<String, dynamic> s) {
    final names = _names0(s);
    final scores = (s['scores'] as List).cast<int>();
    return Column(
      children: [
        for (var i = 0; i < names.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              '${names[i]}: ${scores[i]}',
              style: _t(
                16,
                color: FlatColors.ink.withValues(alpha: 0.8),
                w: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _revealView(Map<String, dynamic> s) {
    final names = _names0(s);
    final r = Map<String, dynamic>.from(s['reveal'] as Map);
    final caught = r['caught'] == true;
    final accused = names[r['accused'] as int];
    final spy = names[r['spy'] as int];
    final last = (s['round'] as int) + 1 >= (s['totalRounds'] as int);
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              caught ? 'اتمسك! 🎯' : 'هرب منكم! 🏃',
              key: const ValueKey('spy_reveal_title'),
              style: _t(28),
            ),
            const SizedBox(height: 12),
            Text(
              caught
                  ? '$accused كان الجاسوس فعلاً! المكان كان: ${r['location']}'
                  : 'الجاسوس الحقيقي هو $spy.. والمكان كان: ${r['location']}',
              textAlign: TextAlign.center,
              style: _t(
                16,
                color: FlatColors.ink.withValues(alpha: 0.8),
                w: FontWeight.w600,
              ),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 16),
            _scoreList(s),
            const SizedBox(height: 20),
            if (_host)
              _btn(
                last ? 'النتيجة النهائية' : 'الجولة اللي بعدها',
                _next,
                key: const ValueKey('spy_next'),
                color: FlatColors.tilePastels[0],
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
    final top = scores.reduce(max);
    final winners = [
      for (var i = 0; i < names.length; i++)
        if (scores[i] == top) names[i],
    ];
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎉', style: TextStyle(fontSize: 72)),
            const SizedBox(height: 12),
            Text(
              winners.length == 1
                  ? 'الفايز: ${winners.first}'
                  : 'تعادل: ${winners.join(' و ')}',
              key: const ValueKey('spy_over_title'),
              textAlign: TextAlign.center,
              style: _t(26),
            ),
            const SizedBox(height: 16),
            _scoreList(s),
            const SizedBox(height: 24),
            if (_host)
              _btn(
                'العب تاني',
                _rematch,
                key: const ValueKey('spy_again'),
                color: FlatColors.tilePastels[0],
              ),
          ],
        ),
      ),
    );
  }
}
