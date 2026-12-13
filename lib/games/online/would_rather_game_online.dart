import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/would_rather_game.dart';

/// لو خيروك أونلاين: same rules as the offline game, one phone each.
///
/// Host-authoritative, but there is no secret to hide: the question and both
/// options are public, every player taps their pick on their own phone, and
/// the host keeps the ballots. Nobody sees a single ballot before the reveal -
/// the published state carries only WHO has voted, never what they picked -
/// and the split, the majority line and the minority point
/// ([WouldRatherGame.tally] reused) are the offline ones. A player may change
/// their own vote until the last ballot is in, exactly like the offline
/// "غيّر صوتك" before the reveal.
class WouldRatherGameOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  /// Smallest room that can start (2 in the app, like the offline game).
  final int minPlayers;

  /// Test hook: fewer rounds than the offline three-per-player.
  final int? debugRounds;

  const WouldRatherGameOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
    this.minPlayers = 2,
    this.debugRounds,
  });

  @override
  State<WouldRatherGameOnline> createState() => WouldRatherGameOnlineState();
}

class WouldRatherGameOnlineState extends State<WouldRatherGameOnline> {
  @visibleForTesting
  Map<String, dynamic>? get debugState => _state;

  @visibleForTesting
  void debugApply(Map<String, dynamic> s) => setState(() => _state = s);

  late List<dynamic> _roster;
  final Random _rng = Random();

  // Host only.
  List<String> _names = [];
  List<int> _order = [];
  final Map<String, int> _points = {};
  final Map<int, int> _votes = {}; // seat -> pick (0/1)
  List<String> _lastMinority = [];
  int _round = 0;
  int _rounds = 0;
  String _phase = 'lobby'; // lobby, vote, reveal, over
  int _gameId = 0;
  int _rev = 0;

  // Everyone.
  Map<String, dynamic>? _state;
  int? _myPick;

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

  ({String a, String b}) get _current =>
      WouldRatherGame.questions[_order[_round % _order.length]];

  // ------------------------------------------------------------ host

  void _startGame() {
    if (!_host || _roster.length < widget.minPlayers) return;
    AudioService.playClick();
    _names = [for (final p in _roster) _nameOf(p)];
    _order = List.generate(WouldRatherGame.questions.length, (i) => i)
      ..shuffle(_rng);
    _rounds = min(widget.debugRounds ?? _names.length * 3, _order.length);
    _round = 0;
    _points.clear();
    for (final n in _names) {
      _points[n] = 0;
    }
    _gameId = DateTime.now().microsecondsSinceEpoch;
    _resetRound();
    _publish();
  }

  void _resetRound() {
    _votes.clear();
    _lastMinority = [];
    _myPick = null;
    _phase = 'vote';
  }

  List<int> get _seats => [for (var i = 0; i < _names.length; i++) i];

  Map<String, dynamic> _snapshot() {
    final q = _current;
    final reveal = _phase == 'reveal' || _phase == 'over';
    final (teamA, teamB) = reveal
        ? WouldRatherGame.tally(_byNameVotes())
        : (<String>[], <String>[]);
    return <String, dynamic>{
      'type': 'state',
      'game': _gameId,
      'rev': ++_rev,
      'phase': _phase,
      'round': _round,
      'rounds': _rounds,
      'names': List<String>.from(_names),
      'a': q.a,
      'b': q.b,
      'voted': [
        for (final s in _seats)
          if (_votes.containsKey(s)) s,
      ],
      if (reveal) 'teamA': List<String>.from(teamA),
      if (reveal) 'teamB': List<String>.from(teamB),
      if (reveal) 'minority': List<String>.from(_lastMinority),
      if (reveal) 'points': Map<String, int>.from(_points),
      if (reveal) 'even': teamA.length == teamB.length && _votes.isNotEmpty,
    };
  }

  Map<String, int> _byNameVotes() {
    final byName = <String, int>{};
    for (final v in _votes.entries) {
      if (v.key >= 0 && v.key < _names.length) byName[_names[v.key]] = v.value;
    }
    return byName;
  }

  void _publish() {
    if (!_host) return;
    final snap = _snapshot();
    SocketService().sendGameMove(widget.roomCode, snap);
    setState(() => _state = snap);
  }

  void _castVote(int seat, int pick) {
    if (!_host || _phase != 'vote') return;
    if (seat < 0 || seat >= _names.length) return;
    if (pick != 0 && pick != 1) return;
    AudioService.playClick();
    _votes[seat] = pick;
    if (_votes.length >= _names.length) {
      _reveal();
    } else {
      _publish();
    }
  }

  void _reveal() {
    final (teamA, teamB) = WouldRatherGame.tally(_byNameVotes());
    if (teamA.length == teamB.length) {
      _lastMinority = [];
    } else {
      _lastMinority = teamA.length < teamB.length ? teamA : teamB;
      for (final n in _lastMinority) {
        _points[n] = (_points[n] ?? 0) + 1;
      }
    }
    _phase = 'reveal';
    AudioService.playSuccess();
    _publish();
  }

  void _nextRound() {
    if (!_host || _phase != 'reveal') return;
    AudioService.playClick();
    if (_round + 1 >= _rounds) {
      _phase = 'over';
      AudioService.playWinVoice();
      _publish();
      return;
    }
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
      _points.clear();
      _votes.clear();
      _lastMinority = [];
      _round = 0;
      _myPick = null;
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
          if (m['round'] != cur?['round'] || m['game'] != cur?['game']) {
            _myPick = null;
          }
          _state = m;
        });
        break;
      case 'vote':
        if (_host) {
          final seat = _seatOfMsg(m);
          if (seat >= 0) _castVote(seat, (m['pick'] as int?) ?? -1);
        }
        break;
      case 'reset':
        if (!_host) {
          setState(() {
            _state = null;
            _myPick = null;
          });
        }
        break;
    }
  }

  void _sendPick(int pick) {
    AudioService.playClick();
    setState(() => _myPick = pick);
    if (_host) {
      _castVote(_mySeat < 0 ? 0 : _mySeat, pick);
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'vote',
        ..._who,
        'pick': pick,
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
      gameName: 'would_rather',
      title: 'لو خيروك (أونلاين)',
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
      case 'reveal':
        return _revealView(s);
      default:
        return _voteView(s);
    }
  }

  Widget _lobby() {
    final enough = _roster.length >= widget.minPlayers;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🤔', style: TextStyle(fontSize: 60)),
            const SizedBox(height: 10),
            Text('لو خيروك', style: _t(26)),
            const SizedBox(height: 8),
            Text(
              'سؤال واحد واختيارين.. كل واحد يصوّت في السر من تليفونه، وبعدها نشوف مين مع مين! الأقلية بتاخد نقطة، ولو التعادل محدش بياخد حاجة.',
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
                key: const ValueKey('wr_start'),
              )
            else
              Text('استنى الهوست يبدأ ⏳', style: _t(15)),
          ],
        ),
      ),
    );
  }

  Widget _roundLabel(Map<String, dynamic> s) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: FlatColors.ink, width: 2),
        ),
        child: Text(
          'السؤال ${(s['round'] as int) + 1} من ${s['rounds']}',
          key: const ValueKey('wr_round'),
          style: _t(13),
          textDirection: TextDirection.rtl,
        ),
      ),
    ],
  );

  Widget _option(
    String text,
    Color color,
    int pick,
    bool selected, {
    required Key key,
  }) {
    return Opacity(
      opacity: selected ? 1 : 0.92,
      child: ElevatedButton(
        key: key,
        onPressed: () => _sendPick(pick),
        style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
          backgroundColor: selected ? color : Colors.white,
          foregroundColor: selected ? Colors.white : FlatColors.ink,
          padding: const EdgeInsets.all(18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: selected ? color : FlatColors.ink,
              width: 2,
            ),
          ),
          elevation: 0,
        ),
        child: Column(
          children: [
            Text(
              selected ? 'اختيارك ✅' : 'اختار',
              style: _t(
                11,
                w: FontWeight.w700,
                color: selected ? Colors.white : FlatColors.ink,
              ),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 4),
            Text(
              text,
              textAlign: TextAlign.center,
              style: _t(18, color: selected ? Colors.white : FlatColors.ink),
              textDirection: TextDirection.rtl,
            ),
          ],
        ),
      ),
    );
  }

  Widget _voteView(Map<String, dynamic> s) {
    final mine = _mySeat < 0 ? 0 : _mySeat;
    final voted = (s['voted'] as List? ?? const []).contains(mine);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _roundLabel(s),
          const SizedBox(height: 10),
          Text(
            'لو خيروك.. تختار إيه؟ 🤔',
            key: const ValueKey('wr_title'),
            textAlign: TextAlign.center,
            style: _t(18),
          ),
          const SizedBox(height: 4),
          Text(
            'صوّت في سر.. وتقدر تغيّر صوتك لحد آخر واحد يصوّت',
            textAlign: TextAlign.center,
            style: _t(12, w: FontWeight.w600),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 12),
          _option(
            s['a']?.toString() ?? '',
            FunkyColors.coral,
            0,
            _myPick == 0,
            key: const ValueKey('wr_a'),
          ),
          const SizedBox(height: 10),
          Text('ولا', textAlign: TextAlign.center, style: _t(14)),
          const SizedBox(height: 10),
          _option(
            s['b']?.toString() ?? '',
            FunkyColors.sky,
            1,
            _myPick == 1,
            key: const ValueKey('wr_b'),
          ),
          const SizedBox(height: 12),
          Text(
            'صوّتوا: ${(s['voted'] as List? ?? const []).length} من ${(s['names'] as List).length}',
            key: const ValueKey('wr_count'),
            textAlign: TextAlign.center,
            style: _t(13, w: FontWeight.w600),
            textDirection: TextDirection.rtl,
          ),
          if (voted)
            Text(
              'صوتك محسوب ✅ (تقدر تغيّره)',
              key: const ValueKey('wr_voted'),
              textAlign: TextAlign.center,
              style: _t(13, color: FlatColors.mintDark, w: FontWeight.w800),
              textDirection: TextDirection.rtl,
            ),
        ],
      ),
    );
  }

  Widget _teamCard(
    String label,
    Color color,
    List<String> team, {
    required Key key,
  }) {
    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 2),
      ),
      child: Column(
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: _t(17),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 6),
          Text(
            team.isEmpty ? 'محدش اختار ده' : team.join('، '),
            key: ValueKey('${key.toString()}_names'),
            textAlign: TextAlign.center,
            style: _t(14, w: FontWeight.w600),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 4),
          Text('${team.length}', style: _t(20, color: color)),
        ],
      ),
    );
  }

  Widget _revealView(Map<String, dynamic> s) {
    final a = (s['teamA'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
    final b = (s['teamB'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
    final minority = (s['minority'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
    final points = Map<String, dynamic>.from(s['points'] as Map? ?? const {});
    final even = s['even'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _roundLabel(s),
        const SizedBox(height: 8),
        Text(
          'النتيجة! 👀',
          key: const ValueKey('wr_reveal_title'),
          textAlign: TextAlign.center,
          style: _t(20),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _teamCard(
                  s['a']?.toString() ?? '',
                  FunkyColors.coral,
                  a,
                  key: const ValueKey('wr_team_a'),
                ),
                const SizedBox(height: 10),
                _teamCard(
                  s['b']?.toString() ?? '',
                  FunkyColors.sky,
                  b,
                  key: const ValueKey('wr_team_b'),
                ),
                const SizedBox(height: 12),
                Text(
                  even
                      ? 'تعادل! حلوها بينكم 😂'
                      : a.length > b.length
                      ? 'الأغلبية مع الاختيار الأول 🔥'
                      : 'الأغلبية مع الاختيار التاني 🔥',
                  key: const ValueKey('wr_majority'),
                  textAlign: TextAlign.center,
                  style: _t(15),
                  textDirection: TextDirection.rtl,
                ),
                const SizedBox(height: 8),
                Text(
                  minority.isEmpty
                      ? 'تعادل — محدش أخد نقطة'
                      : 'الأقلية (+١ نقطة): ${minority.join('، ')}',
                  key: const ValueKey('wr_minority'),
                  textAlign: TextAlign.center,
                  style: _t(14, color: FlatColors.mintDark, w: FontWeight.w800),
                  textDirection: TextDirection.rtl,
                ),
                const SizedBox(height: 12),
                _card(
                  key: const ValueKey('wr_points'),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'النقاط 🏆',
                        style: _t(15),
                        textDirection: TextDirection.rtl,
                      ),
                      const SizedBox(height: 6),
                      for (final n in (s['names'] as List).map(
                        (e) => e.toString(),
                      ))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  n,
                                  style: _t(14, w: FontWeight.w700),
                                  textDirection: TextDirection.rtl,
                                ),
                              ),
                              Text(
                                '${points[n] ?? 0} نقطة',
                                style: _t(
                                  14,
                                  color: FlatColors.mintDark,
                                  w: FontWeight.w800,
                                ),
                                textDirection: TextDirection.rtl,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (_host)
          _btn(
            (s['round'] as int) + 1 >= (s['rounds'] as int)
                ? 'النتيجة النهائية'
                : 'السؤال اللي بعده ⏭',
            _nextRound,
            key: const ValueKey('wr_next'),
          )
        else
          Text('استنى الهوست ⏳', textAlign: TextAlign.center, style: _t(14)),
      ],
    );
  }

  Widget _over(Map<String, dynamic> s) {
    final points = Map<String, dynamic>.from(s['points'] as Map? ?? const {});
    final names = (s['names'] as List).map((e) => e.toString()).toList();
    final best = names.isEmpty
        ? 0
        : names.map((n) => (points[n] ?? 0) as int).reduce(max);
    final top = [
      for (final n in names)
        if (((points[n] ?? 0) as int) == best) n,
    ];
    final title = top.length > 1
        ? '${top.join(' و ')} متعادلين! 🤝'
        : '${top.firstOrNull ?? ''} كسبان! 🏆';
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
              key: const ValueKey('wr_over_title'),
              textAlign: TextAlign.center,
              style: _t(20),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 6),
            Text(
              'عرفتوا بعض أكتر شوية؟ 😄',
              textAlign: TextAlign.center,
              style: _t(13, w: FontWeight.w600),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 12),
            _card(
              key: const ValueKey('wr_over_points'),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final n in names)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              n,
                              style: _t(14, w: FontWeight.w700),
                              textDirection: TextDirection.rtl,
                            ),
                          ),
                          Text(
                            '${points[n] ?? 0} نقطة',
                            style: _t(
                              14,
                              color: FlatColors.mintDark,
                              w: FontWeight.w800,
                            ),
                            textDirection: TextDirection.rtl,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_host)
              _btn('العبوا تاني!', _rematch, key: const ValueKey('wr_again')),
          ],
        ),
      ),
    );
  }
}
