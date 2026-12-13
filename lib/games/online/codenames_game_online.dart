import 'dart:math';

import 'package:flutter/material.dart';
import '../../data/codenames_data.dart';
import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import 'codenames_engine.dart';

/// كود نيمز أونلاين: same rules as the offline clone, one phone each.
///
/// Host-authoritative. The host owns the [CodenamesEngine] and the secret
/// key. Guests send intents (clue / guess / end turn / key request) and
/// render the public snapshots the host broadcasts. The key travels only to
/// the two spymasters, addressed with `__to` (the server relays those to one
/// socket and replays them only to that socket).
class CodenamesGameOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  /// Smallest room that can start. Always 4 in the app (2 teams of a leader
  /// and a guesser); tests may lower it.
  final int minPlayers;

  const CodenamesGameOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
    this.minPlayers = 4,
  });

  @override
  State<CodenamesGameOnline> createState() => CodenamesGameOnlineState();
}

class CodenamesGameOnlineState extends State<CodenamesGameOnline> {
  /// Test hooks (read-only views of what this client knows).
  @visibleForTesting
  Map<String, dynamic>? get debugState => _state;
  @visibleForTesting
  List<int>? get debugKey => _key;
  @visibleForTesting
  int get debugSeat => _mySeat;

  static const _teamColors = [Color(0xFFE53935), Color(0xFF1E88E5)];
  static const _teamNames = ['الأحمر', 'الأزرق'];
  static const _teamEmojis = ['🔴', '🔵'];

  late List<dynamic> _roster;
  final Random _rng = Random();

  // Team setup (host edits, everyone sees).
  List<List<int>> _teams = [[], []];
  List<int> _spies = [0, 1];
  List<String> _names = [];
  int? _selected;

  // Host only.
  CodenamesEngine? _engine;
  int _gameId = 0;
  final List<(DateTime, Map<String, dynamic>)> _pending = [];

  // Everyone: latest public snapshot, and my private key (spymasters only).
  Map<String, dynamic>? _state;
  List<int>? _key;
  int _lastKeyAsk = 0;

  // Clue form.
  final TextEditingController _clueCtl = TextEditingController();
  int _clueNum = 1;
  String? _error;

  bool get _host => widget.isHost;

  @override
  void initState() {
    super.initState();
    _roster = List<dynamic>.from(widget.roomPlayers ?? const []);
    final s = SocketService().socket;
    s.on('game_move', _onMove);
    s.on('players_updated', _onPlayers);
    if (_host) _buildTeams();
  }

  @override
  void dispose() {
    final s = SocketService().socket;
    s.off('game_move', _onMove);
    s.off('players_updated', _onPlayers);
    _clueCtl.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ roster

  String _nameOf(dynamic p) =>
      ((p is Map ? (p['name'] ?? p['playerName']) : null) ?? '?').toString();

  int get _mySeat {
    final id = SocketService().socket.id;
    if (id != null) {
      final i = _roster.indexWhere((p) => p is Map && p['id'] == id);
      if (i >= 0) return i;
    }
    final names = _state != null ? _namesOf(_state!) : _names;
    final n = widget.playerName;
    if (n != null) {
      final hits = [
        for (var i = 0; i < names.length; i++)
          if (names[i] == n) i,
      ];
      if (hits.length == 1) return hits.first;
    }
    return _host ? 0 : -1;
  }

  List<String> _namesOf(Map<String, dynamic> s) =>
      (s['names'] as List?)?.map((e) => e.toString()).toList() ?? _names;

  void _onPlayers(dynamic data) {
    List? list;
    if (data is List) {
      list = data;
    } else if (data is Map && data['players'] is List) {
      list = data['players'] as List;
    }
    if (list == null || !mounted) return;
    setState(() => _roster = List<dynamic>.from(list!));
    if (_host && _pending.isNotEmpty) {
      final now = DateTime.now();
      final todo = List.of(_pending);
      _pending.clear();
      for (final (t, m) in todo) {
        if (now.difference(t).inSeconds > 15) continue;
        final seat = _seatOfSid(m['sid']);
        if (seat >= 0) _apply(seat, m);
      }
    }
  }

  // ------------------------------------------------------- team setup

  /// Alternating shuffled split; first of each team is its spymaster.
  void _buildTeams() {
    final n = _roster.length;
    final order = List<int>.generate(n, (i) => i)..shuffle(_rng);
    final a = <int>[], b = <int>[];
    for (var i = 0; i < order.length; i++) {
      (i.isEven ? a : b).add(order[i]);
    }
    _names = [for (final p in _roster) _nameOf(p)];
    if (a.isEmpty || b.isEmpty) {
      _teams = [[], []];
      _spies = [0, 0];
      return;
    }
    _spies = [a.first, b.first];
    _teams = [a.sublist(1), b.sublist(1)];
  }

  ({int team, bool leader}) _locate(int p) {
    for (var t = 0; t < 2; t++) {
      if (_spies[t] == p) return (team: t, leader: true);
      if (_teams[t].contains(p)) return (team: t, leader: false);
    }
    return (team: -1, leader: false);
  }

  void _swap(int a, int b) {
    final la = _locate(a), lb = _locate(b);
    if (la.team < 0 || lb.team < 0) return;
    for (var t = 0; t < 2; t++) {
      _teams[t].remove(a);
      _teams[t].remove(b);
    }
    if (la.leader) {
      _spies[la.team] = b;
    } else {
      _teams[la.team].add(b);
    }
    if (lb.leader) {
      _spies[lb.team] = a;
    } else {
      _teams[lb.team].add(a);
    }
  }

  void _tapPlayer(int p) {
    if (!_host) return;
    AudioService.playClick();
    setState(() {
      if (_selected == null) {
        _selected = p;
      } else if (_selected == p) {
        _selected = null;
      } else {
        _swap(_selected!, p);
        _selected = null;
        _broadcastTeams();
      }
    });
  }

  void _tapRegularBox(int team) {
    final sel = _selected;
    if (!_host || sel == null) return;
    final l = _locate(sel);
    if (l.team < 0 || l.leader) return;
    AudioService.playClick();
    setState(() {
      for (var t = 0; t < 2; t++) {
        _teams[t].remove(sel);
      }
      _teams[team].add(sel);
      _selected = null;
      _broadcastTeams();
    });
  }

  void _broadcastTeams() {
    SocketService().sendGameMove(widget.roomCode, {
      'type': 'teams',
      'teams': _teams,
      'spies': _spies,
      'names': _names,
    });
  }

  void _start() {
    if (_roster.length < widget.minPlayers) return;
    // Seats may have shifted since the split (joins/leaves in the lobby).
    if (_names.length != _roster.length) _buildTeams();
    final e = CodenamesEngine.fresh(
      teams: _teams,
      spies: _spies,
      wordPool: codenamesWords,
      rng: _rng,
    );
    AudioService.playClick();
    setState(() {
      _engine = e;
      _gameId = DateTime.now().microsecondsSinceEpoch;
      _error = null;
    });
    _publish();
    for (final t in [0, 1]) {
      _sendKeyTo(e.spies[t]);
    }
  }

  // ------------------------------------------------------ host logic

  void _publish() {
    final e = _engine;
    if (e == null) return;
    final snap = {...e.publicState(), 'names': _names, 'game': _gameId};
    debugPrint(
      'CN publish rev=${snap['rev']} connected=${SocketService().socket.connected}',
    );
    SocketService().sendGameMove(widget.roomCode, snap);
    setState(() {
      _state = snap;
      // The host is a spymaster too when seated as one.
      if (e.isSpy(0)) _key = e.keyIndexes();
    });
  }

  void _sendKeyTo(int seat) {
    final e = _engine;
    if (e == null || !e.isSpy(seat)) return;
    if (seat == 0) {
      setState(() => _key = e.keyIndexes());
      return;
    }
    if (seat >= _roster.length) return;
    final id = (_roster[seat] as Map)['id'];
    if (id is! String) return;
    SocketService().sendGameMove(widget.roomCode, {
      'type': 'key',
      'key': e.keyIndexes(),
      '__to': id,
    });
  }

  int _seatOfSid(dynamic sid) {
    if (sid is! String) return -1;
    return _roster.indexWhere((p) => p is Map && p['id'] == sid);
  }

  /// Applies one intent from [seat] on the host. Returns a rejection or null.
  CnReject? _apply(int seat, Map m) {
    final e = _engine;
    if (e == null) return const CnReject('no game');
    CnReject? r;
    switch (m['kind']) {
      case 'clue':
        final n = m['number'];
        r = e.giveClue(seat, (m['word'] ?? '').toString(), n is int ? n : -9);
        break;
      case 'guess':
        final i = m['index'];
        r = i is int ? e.guess(seat, i) : const CnReject('bad card');
        break;
      case 'end_turn':
        r = e.endTurn(seat);
        break;
      default:
        r = const CnReject('unknown');
    }
    if (r == null) {
      _publish();
    } else {
      debugPrint('CN reject seat=$seat kind=${m['kind']}: ${r.reason}');
    }
    return r;
  }

  // -------------------------------------------------------- messages

  void _onMove(dynamic data) {
    if (!mounted) return;
    final Map<String, dynamic> m = (data is Map && data['moveData'] is Map)
        ? Map<String, dynamic>.from(data['moveData'])
        : (data is Map ? Map<String, dynamic>.from(data) : {});
    switch (m['type']) {
      case 'teams':
        if (!_host) {
          setState(() {
            _teams = [
              for (final t in m['teams'] as List)
                [for (final x in t as List) x as int],
            ];
            _spies = [for (final x in m['spies'] as List) x as int];
            _names = [for (final x in m['names'] as List) x.toString()];
          });
        }
        break;
      case 'state':
        if (_host) return;
        final rev = m['rev'] as int? ?? 0;
        final cur = _state;
        // Same game: the latest rev wins (replays and reordering are
        // harmless). A different game id is a rematch and replaces it.
        if (cur != null &&
            cur['game'] == m['game'] &&
            rev < (cur['rev'] as int? ?? 0)) {
          return;
        }
        setState(() {
          if (cur != null && cur['game'] != m['game']) _key = null;
          _state = m;
          _error = null;
        });
        _maybeAskKey();
        break;
      case 'key':
        if (!_host && m['key'] is List) {
          setState(() => _key = [for (final x in m['key']) x as int]);
        }
        break;
      case 'key_request':
        if (_host) _sendKeyTo(_seatOfSid(m['sid']));
        break;
      case 'intent':
        if (_host) {
          final seat = _seatOfSid(m['sid']);
          if (seat < 0) {
            // The sender's socket id is not in my roster yet (it just
            // reconnected and the roster update is still on its way): keep
            // the intent briefly and retry when the roster changes.
            _pending.add((DateTime.now(), m));
          } else {
            _apply(seat, m);
          }
        }
        break;
      case 'reset':
        if (!_host) {
          setState(() {
            _state = null;
            _key = null;
          });
        }
        break;
    }
  }

  void _maybeAskKey() {
    final s = _state;
    if (_host || s == null || _key != null || s['phase'] == 'over') return;
    final seat = _mySeat;
    final spies = (s['spies'] as List).cast<int>();
    if (!spies.contains(seat)) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastKeyAsk < 3000) return;
    _lastKeyAsk = now;
    SocketService().sendGameMove(widget.roomCode, {
      'type': 'key_request',
      'sid': SocketService().socket.id,
    });
  }

  void _intent(Map<String, dynamic> m) {
    AudioService.playClick();
    if (_host) {
      final r = _apply(0, m);
      if (r != null) setState(() => _error = r.reason);
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'intent',
        'sid': SocketService().socket.id,
        ...m,
      });
    }
  }

  void _rematch() {
    if (!_host) return;
    SocketService().sendGameMove(widget.roomCode, {'type': 'reset'});
    setState(() {
      _engine = null;
      _state = null;
      _key = null;
      _buildTeams();
    });
    _broadcastTeams();
  }

  // ------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: 'codenames',
      title: 'كود نيمز (أونلاين)',
      backgroundColor: FunkyColors.sky,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      showAi: false,
      light: true,
      // Flat light panel (the app's flat theme): dark ink text stays legible
      // on top of the scaffold's dark gradient.
      body: ColoredBox(
        color: FlatColors.bg,
        child: _state == null ? _buildSetup() : _buildPlay(),
      ),
    );
  }

  TextStyle _t(double size, {Color? color, double? height}) => flatCairo(
    fontSize: size,
    fontWeight: FontWeight.w900,
    color: color ?? FlatColors.ink,
    height: height,
  );

  Widget _bigButton(
    String label,
    VoidCallback? onTap, {
    Color? color,
    Key? key,
  }) {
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
        child: Text(
          label,
          style: _t(16, color: Colors.white),
          textDirection: TextDirection.rtl,
        ),
      ),
    );
  }

  String _name(int p) => p >= 0 && p < _names.length ? _names[p] : '?';

  Widget _chip(int p) {
    final sel = _selected == p;
    return GestureDetector(
      key: ValueKey('cn_player_$p'),
      onTap: () => _tapPlayer(p),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: sel ? FunkyColors.amber.withValues(alpha: 0.35) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: sel ? FunkyColors.amber : FlatColors.border,
            width: sel ? 2.5 : 1.5,
          ),
        ),
        child: Text(
          _name(p),
          textAlign: TextAlign.center,
          style: _t(13),
          textDirection: TextDirection.rtl,
        ),
      ),
    );
  }

  Widget _buildSetup() {
    final enough = _roster.length >= widget.minPlayers;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text(
            'الفرق والقادة 🕵️',
            style: _t(20),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 6),
          Text(
            _host
                ? 'دوس على لاعب وبعدين على لاعب تاني يبدّلوا أماكنهم..\nأو دوس على خانة لعيبة تنقله ليها 👆'
                : 'الهوست بيجهّز الفرق.. استنى شوية ⏳',
            textAlign: TextAlign.center,
            style: _t(12.5, height: 1.5),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 10),
          Expanded(
            child: (_names.isEmpty)
                ? Center(child: Text('⏳', style: _t(30)))
                : Row(
                    children: List.generate(2, (t) {
                      return Expanded(
                        child: Column(
                          children: [
                            Text(
                              '${_teamEmojis[t]} فريق ${_teamNames[t]}',
                              style: _t(15, color: _teamColors[t]),
                              textDirection: TextDirection.rtl,
                            ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: _box(
                                t,
                                _teamColors[t].withValues(alpha: 0.12),
                                'القائد 🕵️',
                                [_chip(_spies[t])],
                                null,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Expanded(
                              child: _box(t, Colors.white, 'اللعيبة', [
                                for (final p in _teams[t]) _chip(p),
                              ], () => _tapRegularBox(t)),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
          ),
          const SizedBox(height: 10),
          if (_host)
            _bigButton(
              enough
                  ? 'ابدأ اللعبة'
                  : 'محتاجين ${widget.minPlayers} لاعبين على الأقل (${_roster.length})',
              enough ? _start : null,
              key: const ValueKey('cn_start'),
            ),
        ],
      ),
    );
  }

  Widget _box(
    int t,
    Color fill,
    String title,
    List<Widget> kids,
    VoidCallback? onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        margin: EdgeInsets.only(left: t == 0 ? 5 : 0, right: t == 1 ? 5 : 0),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _teamColors[t], width: 3),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: _t(12, color: _teamColors[t]),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 4),
            Expanded(child: ListView(children: kids)),
          ],
        ),
      ),
    );
  }

  Color _kindColor(int k) {
    switch (k) {
      case 0:
        return _teamColors[0];
      case 1:
        return _teamColors[1];
      case 2:
        return const Color(0xFFD7CCC8);
      default:
        return FlatColors.ink;
    }
  }

  Widget _board(Map<String, dynamic> s, {required bool canGuess}) {
    final words = (s['words'] as List).cast<String>();
    final revealed = Map<String, dynamic>.from(s['revealed'] as Map);
    final over = s['phase'] == 'over';
    final key = over && s['key'] is List
        ? (s['key'] as List).cast<int>()
        : _key;
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 5,
        crossAxisSpacing: 5,
        mainAxisSpacing: 5,
        childAspectRatio: 1.55,
      ),
      itemCount: 25,
      itemBuilder: (ctx, i) {
        final rk = revealed['$i'] as int?;
        final isRev = rk != null;
        // A spymaster (or anyone after game over) sees unrevealed cards
        // tinted; revealed cards are solid.
        final secret = !isRev && key != null ? key[i] : null;
        final kind = rk ?? secret;
        final solid = isRev || over;
        final fill = kind == null
            ? Colors.white
            : solid
            ? _kindColor(kind)
            : _kindColor(kind).withValues(alpha: 0.45);
        final dark = kind != null && solid && kind != 2;
        return GestureDetector(
          key: ValueKey('cn_card_$i'),
          onTap: canGuess && !isRev
              ? () => _intent({'kind': 'guess', 'index': i})
              : null,
          child: Container(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: kind == null ? FlatColors.border : _kindColor(kind),
                width: 2,
              ),
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Text(
                    words[i],
                    style: _t(13, color: dark ? Colors.white : FlatColors.ink),
                    textDirection: TextDirection.rtl,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  int _remaining(Map<String, dynamic> s, int t) {
    final revealed = Map<String, dynamic>.from(s['revealed'] as Map);
    final total = t == 0 ? 9 : 8;
    return total - revealed.values.where((v) => v == t).length;
  }

  Widget _strip(Map<String, dynamic> s) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: FlatColors.tileWhite,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: FlatColors.ink, width: 2),
    ),
    child: Text(
      '🔴 فاضل ${_remaining(s, 0)}   •   🔵 فاضل ${_remaining(s, 1)}',
      key: const ValueKey('cn_remaining'),
      style: _t(15),
      textDirection: TextDirection.rtl,
    ),
  );

  Widget _buildPlay() {
    final s = _state!;
    final names = _namesOf(s);
    String nm(int p) => p >= 0 && p < names.length ? names[p] : '?';
    final team = s['team'] as int;
    final phase = s['phase'] as String;
    final spies = (s['spies'] as List).cast<int>();
    final teams = [
      for (final t in s['teams'] as List) [for (final x in t as List) x as int],
    ];
    final seat = _mySeat;
    final imSpy = spies.contains(seat);
    final myTeam = spies[0] == seat
        ? 0
        : spies[1] == seat
        ? 1
        : teams[0].contains(seat)
        ? 0
        : teams[1].contains(seat)
        ? 1
        : -1;
    // A spymaster without the key must not give a blind clue.
    final spyOnTurn = phase == 'clue' && spies[team] == seat && _key != null;
    final guesserOnTurn = phase == 'guessing' && teams[team].contains(seat);

    if (phase == 'over') {
      final w = s['winner'] as int;
      final assassin = s['assassinEnd'] == true;
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Text(
              assassin
                  ? '☠️ القاتل!\nفريق ${_teamNames[w]} ${_teamEmojis[w]} كسب!'
                  : '🏆 فريق ${_teamNames[w]} ${_teamEmojis[w]} كشف كل عملاءه!',
              key: const ValueKey('cn_over'),
              textAlign: TextAlign.center,
              style: _t(22, height: 1.5),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 10),
            Expanded(child: _board(s, canGuess: false)),
            const SizedBox(height: 10),
            if (_host)
              _bigButton(
                'العبوا تاني',
                _rematch,
                key: const ValueKey('cn_again'),
              )
            else
              Text(
                'الهوست هيبدأ جولة جديدة ⏳',
                style: _t(14),
                textDirection: TextDirection.rtl,
              ),
          ],
        ),
      );
    }

    final clueWord = s['clueWord'] as String?;
    final cn = s['clueNumber'] as int?;
    final banner = phase == 'clue'
        ? '${_teamEmojis[team]} دور فريق ${_teamNames[team]}\nالقائد ${nm(spies[team])} بيفكر في تلميح..'
        : '${_teamEmojis[team]} التلميح: $clueWord • ${cn == -1 ? "∞" : cn}  (فاضل ${s['guessesLeft']} تخمينة)';

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          _strip(s),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            decoration: BoxDecoration(
              color: _teamColors[team],
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: FlatColors.ink, width: 2),
            ),
            child: Text(
              banner,
              key: const ValueKey('cn_banner'),
              textAlign: TextAlign.center,
              style: _t(14, color: Colors.white, height: 1.4),
              textDirection: TextDirection.rtl,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            myTeam < 0
                ? '👀 متفرج'
                : imSpy
                ? (_key == null
                      ? '🕵️ أنت القائد.. بنجيب المفتاح ⏳'
                      : '🕵️ أنت القائد 🤫')
                : '🎯 أنت لاعب في الفريق ${_teamNames[myTeam]}',
            key: const ValueKey('cn_role'),
            style: _t(12.5),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 4),
          Expanded(child: _board(s, canGuess: guesserOnTurn)),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(_error!, style: _t(12, color: _teamColors[0])),
            ),
          const SizedBox(height: 6),
          if (spyOnTurn) _clueForm(),
          if (guesserOnTurn)
            _bigButton(
              'كفاية، سلّم الدور ✋',
              () => _intent({'kind': 'end_turn'}),
              color: FlatColors.ink,
              key: const ValueKey('cn_end_turn'),
            ),
        ],
      ),
    );
  }

  Widget _clueForm() {
    return Column(
      children: [
        TextField(
          key: const ValueKey('cn_clue_field'),
          controller: _clueCtl,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: _t(16),
          decoration: InputDecoration(
            hintText: 'تلميحك (كلمة واحدة بس!)',
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          children: [
            for (final n in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, -1])
              ChoiceChip(
                key: ValueKey('cn_num_$n'),
                label: Text(n == -1 ? '∞' : '$n', style: _t(13)),
                selected: _clueNum == n,
                onSelected: (_) => setState(() => _clueNum = n),
              ),
          ],
        ),
        const SizedBox(height: 6),
        _bigButton('ابعت التلميح 📣', () {
          _intent({
            'kind': 'clue',
            'word': _clueCtl.text.trim(),
            'number': _clueNum,
          });
          _clueCtl.clear();
        }, key: const ValueKey('cn_send_clue')),
      ],
    );
  }
}
