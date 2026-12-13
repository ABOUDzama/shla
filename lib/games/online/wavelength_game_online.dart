import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../data/wavelength_data.dart';
import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/wavelength_game.dart';

/// المؤشر أونلاين: same rules as the offline game, one phone each.
///
/// Host-authoritative, like Code Names / الجاسوس / أندر كافر / مافيا. The
/// card (the two opposing concepts) and the hidden target are drawn on the
/// host; they travel only to the round's Psychic with a targeted `__to`, so
/// the public snapshot never carries the target before the reveal. The clue is
/// typed on the Psychic's own phone and validated by the host with the offline
/// rule (no word of the card inside the clue). The dial is moved by the HOST
/// on behalf of the active team (the offline game's phone-holder) because one
/// arc cannot be dragged by several phones at once; the other team taps
/// شمال/يمين. Scoring, the +1 steal, the catch-up round, 10 points and
/// sudden death are [WavelengthGame.scoreDial] plus the offline state machine,
/// copied rule for rule.
class WavelengthGameOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  /// Smallest room that can start (4 in the app, like the offline game).
  final int minPlayers;

  const WavelengthGameOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
    this.minPlayers = 4,
  });

  @override
  State<WavelengthGameOnline> createState() => WavelengthGameOnlineState();
}

class WavelengthGameOnlineState extends State<WavelengthGameOnline> {
  @visibleForTesting
  Map<String, dynamic>? get debugState => _state;
  @visibleForTesting
  Map<String, dynamic>? get debugSecret => _secret;
  @visibleForTesting
  double get debugTarget => _target;

  @visibleForTesting
  double get debugDial => _dial;

  @visibleForTesting
  void debugApply(Map<String, dynamic> s) => setState(() => _state = s);

  @visibleForTesting
  void debugApplySecret(Map<String, dynamic> s) => setState(() => _secret = s);

  /// Test hook: place the dial without a drag gesture (host only).
  @visibleForTesting
  void debugSetDial(double v) {
    _dial = v.clamp(0.0, 100.0);
    _publish();
  }

  late List<dynamic> _roster;
  final math.Random _rng = math.Random();
  final TextEditingController _clueController = TextEditingController();
  Timer? _askTimer;

  // Host only (the secrets live here).
  List<String> _names = [];
  List<int> _teamA = [];
  List<int> _teamB = [];
  List<int> _scores = [0, 1];
  bool _teamATurn = true;
  final List<int> _psychicIdx = [0, 0];
  Map<String, String> _pair = wavelengthPairs[0];

  /// Shuffled pair order for this match, so no two rounds share a
  /// spectrum pair before the pool runs out.
  late final List<int> _pairOrder = List<int>.generate(
    wavelengthPairs.length,
    (i) => i,
  )..shuffle(_rng);
  int _pairIdx = 0;
  double _target = 50;
  double _dial = 50;
  String _clue = '';
  bool? _lrGuessLeft;
  int _lastDialPts = 0;
  bool _lastLrPoint = false;
  bool _catchUp = false;
  String _phase = 'lobby'; // lobby, pass, clue, team, leftright, reveal, over
  int _round = 0;
  int _gameId = 0;
  int _rev = 0;

  // Everyone.
  Map<String, dynamic>? _state;
  Map<String, dynamic>? _secret; // {game, round, left, right, target}
  String? _clueError;
  bool _clueSent = false;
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
    _clueController.dispose();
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

  /// Seat of the sender. socket.io hands a reconnected phone a new id, so a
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

  // ------------------------------------------------------------ host

  List<int> get _activeSeats => _teamATurn ? _teamA : _teamB;
  List<int> get _otherSeats => _teamATurn ? _teamB : _teamA;

  int get _psychicSeat {
    if (_activeSeats.isEmpty) return 0;
    return _activeSeats[_psychicIdx[_teamATurn ? 0 : 1] % _activeSeats.length];
  }

  bool get _someoneWon => _scores[0] >= 10 || _scores[1] >= 10;

  void _startGame() {
    if (!_host || _roster.length < widget.minPlayers) return;
    AudioService.playClick();
    final names = [for (final p in _roster) _nameOf(p)];
    final shuffled = List.of(names)..shuffle(_rng);
    _names = names;
    _teamA = [
      for (var i = 0; i < shuffled.length; i += 2) names.indexOf(shuffled[i]),
    ];
    _teamB = [
      for (var i = 1; i < shuffled.length; i += 2) names.indexOf(shuffled[i]),
    ];
    _scores = [0, 1]; // official: the second team starts with 1 point
    _teamATurn = true;
    _psychicIdx[0] = 0;
    _psychicIdx[1] = 0;
    _round = 0;
    _gameId = DateTime.now().microsecondsSinceEpoch;
    _clueError = null;
    _clueSent = false;
    _newRound();
    _publish();
    _sendSecretToPsychic();
    setState(() => _secret = _secretFor());
  }

  void _newRound() {
    if (_pairIdx >= _pairOrder.length) _pairIdx = 0;
    _pair = wavelengthPairs[_pairOrder[_pairIdx++]];
    // Keep the 4-pt wedge fully on the dial, like the physical wheel.
    _target = 12 + _rng.nextDouble() * 76;
    _dial = 50;
    _clue = '';
    _lrGuessLeft = null;
    _catchUp = false;
    _lastDialPts = 0;
    _lastLrPoint = false;
    _phase = 'pass';
    _clueError = null;
    _clueSent = false;
    _clueController.clear();
  }

  Map<String, dynamic>? _secretFor() {
    if (_names.isEmpty) return null;
    return {
      'game': _gameId,
      'round': _round,
      'left': _pair['left'],
      'right': _pair['right'],
      'target': _target,
    };
  }

  void _sendSecretToPsychic() {
    final seat = _psychicSeat;
    if (seat <= 0 || seat >= _roster.length) return;
    final id = (_roster[seat] as Map)['id'];
    if (id is! String) return;
    SocketService().sendGameMove(widget.roomCode, {
      'type': 'secret',
      ..._secretFor()!,
      '__to': id,
    });
  }

  Map<String, dynamic> _snapshot() {
    final reveal = _phase == 'reveal' || _phase == 'over';
    return <String, dynamic>{
      'type': 'state',
      'game': _gameId,
      'rev': ++_rev,
      'phase': _phase,
      'round': _round,
      // Copies: the host keeps mutating its own lists, and an aliased
      // snapshot would change under the screen that is reading it.
      'names': List<String>.from(_names),
      'teamA': List<int>.from(_teamA),
      'teamB': List<int>.from(_teamB),
      'scores': List<int>.from(_scores),
      'teamATurn': _teamATurn,
      'psychic': _psychicSeat,
      'dial': _dial,
      'clue': _clue,
      if (_phase == 'team' || reveal)
        'pair': {'left': _pair['left'], 'right': _pair['right']},
      if (reveal) 'target': _target,
      if (reveal) 'lastPts': _lastDialPts,
      if (reveal) 'lastLr': _lastLrPoint,
      if (reveal) 'lrLeft': _lrGuessLeft,
      if (reveal) 'catchUp': _catchUp,
      if (_phase == 'over') 'winner': _scores[0] > _scores[1] ? 'a' : 'b',
    };
  }

  void _publish() {
    if (!_host) return;
    final snap = _snapshot();
    SocketService().sendGameMove(widget.roomCode, snap);
    setState(() => _state = snap);
  }

  void _psychicReady(int seat) {
    if (!_host || _phase != 'pass' || seat != _psychicSeat) return;
    AudioService.playClick();
    _phase = 'clue';
    _publish();
    _sendSecretToPsychic();
    if (seat == 0) setState(() => _secret = _secretFor());
  }

  void _submitClue(int seat, String raw) {
    if (!_host || _phase != 'clue' || seat != _psychicSeat) return;
    final clue = raw.trim();
    if (clue.isEmpty) {
      _clueError = 'اكتب التلميح الأول! ✍️';
      _clueSent = false;
      _sendClueError(seat);
      setState(() {});
      return;
    }
    if (clue.contains(_pair['left']!) || clue.contains(_pair['right']!)) {
      _clueError = 'التلميح ميفهش فيه كلمات الكارت نفسها! 🚫';
      _clueSent = false;
      _sendClueError(seat);
      setState(() {});
      return;
    }
    AudioService.playClick();
    _clue = clue;
    _clueError = null;
    _phase = 'team';
    _publish();
  }

  void _sendClueError(int seat) {
    if (seat == 0) return; // the host reads _clueError directly
    if (seat < 0 || seat >= _roster.length) return;
    final id = (_roster[seat] as Map)['id'];
    if (id is! String) return;
    SocketService().sendGameMove(widget.roomCode, {
      'type': 'clue_error',
      'error': _clueError,
      '__to': id,
    });
  }

  void _lockDial() {
    if (!_host || _phase != 'team') return;
    AudioService.playClick();
    _phase = 'leftright';
    _publish();
  }

  void _guess(bool left) {
    if (!_host || _phase != 'leftright') return;
    AudioService.playClick();
    _reveal(left);
  }

  void _reveal(bool left) {
    final pts = WavelengthGame.scoreDial(_dial, _target);
    final targetLeftOfDial = _target < _dial;
    final lrPoint = left == targetLeftOfDial && pts < 4;
    _lrGuessLeft = left;
    _lastDialPts = pts;
    _lastLrPoint = lrPoint;
    if (_teamATurn) {
      _scores[0] += pts;
      if (lrPoint) _scores[1] += 1;
    } else {
      _scores[1] += pts;
      if (lrPoint) _scores[0] += 1;
    }
    // Catch-up rule (official): 4 points while still losing = go again.
    final activeScore = _teamATurn ? _scores[0] : _scores[1];
    final otherScore = _teamATurn ? _scores[1] : _scores[0];
    _catchUp = pts == 4 && activeScore < otherScore;
    _phase = 'reveal';
    if (pts > 0) {
      AudioService.playSuccess();
    } else {
      AudioService.playFailure();
    }
    _publish();
  }

  void _nextRound() {
    if (!_host || _phase != 'reveal') return;
    AudioService.playClick();
    if (_someoneWon && _scores[0] != _scores[1]) {
      _phase = 'over';
      AudioService.playWinVoice();
      _publish();
      return;
    }
    // Tie at 10+ = sudden death rounds until they differ.
    if (!_catchUp) _teamATurn = !_teamATurn;
    _psychicIdx[_teamATurn ? 0 : 1]++;
    _round++;
    _newRound();
    _publish();
    _sendSecretToPsychic();
    if (_psychicSeat == 0) setState(() => _secret = _secretFor());
  }

  void _rematch() {
    if (!_host) return;
    SocketService().sendGameMove(widget.roomCode, {'type': 'reset'});
    setState(() {
      _phase = 'lobby';
      _state = null;
      _secret = null;
      _names = [];
      _teamA = [];
      _teamB = [];
      _scores = [0, 1];
      _teamATurn = true;
      _psychicIdx[0] = 0;
      _psychicIdx[1] = 0;
      _clue = '';
      _clueError = null;
      _clueSent = false;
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
            _clueSent = false;
            _clueError = null;
          }
          if (m['round'] != cur?['round']) {
            _clueSent = false;
            _clueError = null;
            _clueController.clear();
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
              'round': m['round'],
              'left': m['left']?.toString(),
              'right': m['right']?.toString(),
              'target': (m['target'] as num?)?.toDouble(),
            },
          );
        }
        break;
      case 'clue_error':
        if (!_host) {
          setState(() {
            _clueError = m['error']?.toString();
            _clueSent = false;
          });
        }
        break;
      case 'secret_request':
        if (_host && _phase != 'lobby') {
          final seat = _seatOfMsg(m);
          if (seat >= 0 && seat == _psychicSeat) {
            _sendSecretToPsychic();
            _publish();
          }
        }
        break;
      case 'psychic_ready':
        if (_host) {
          final seat = _seatOfMsg(m);
          if (seat >= 0) _psychicReady(seat);
        }
        break;
      case 'clue':
        if (_host) {
          final seat = _seatOfMsg(m);
          if (seat >= 0) _submitClue(seat, (m['clue'] ?? '').toString());
        }
        break;
      case 'lr':
        if (_host && _phase == 'leftright') {
          final seat = _seatOfMsg(m);
          if (seat < 0) return;
          // Only the team that is not playing may call left/right (the host
          // may record it for them when their phones are the ones reading it
          // out on the voice call).
          if (seat != 0 && !_otherSeats.contains(seat)) return;
          _guess(m['left'] == true);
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
    if (s['phase'] != 'clue' && s['phase'] != 'pass') return;
    if (_mySeat != s['psychic']) return;
    final sec = _secret;
    if (sec != null && sec['game'] == s['game'] && sec['round'] == s['round']) {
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

  void _sendPsychicReady() {
    AudioService.playClick();
    if (_host) {
      _psychicReady(_mySeat < 0 ? 0 : _mySeat);
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'psychic_ready',
        ..._who,
      });
    }
  }

  void _sendClue() {
    final text = _clueController.text.trim();
    if (text.isEmpty) {
      setState(() => _clueError = 'اكتب التلميح الأول! ✍️');
      return;
    }
    AudioService.playClick();
    setState(() {
      _clueSent = true;
      _clueError = null;
    });
    if (_host) {
      _submitClue(_mySeat < 0 ? 0 : _mySeat, text);
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'clue',
        ..._who,
        // 'clue', not 'text': SocketService turns any game_move carrying
        // text/message into a chat bubble on every phone.
        'clue': text,
      });
    }
  }

  void _sendGuess(bool left) {
    AudioService.playClick();
    if (_host) {
      _guess(left);
    } else {
      SocketService().sendGameMove(widget.roomCode, {
        'type': 'lr',
        ..._who,
        'left': left,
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

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: 'wavelength',
      title: 'المؤشر (أونلاين)',
      backgroundColor: FunkyColors.cyan,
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
      case 'leftright':
        return _leftRight(s);
      case 'team':
        return _teamView(s);
      case 'clue':
        return _clueView(s);
      default:
        return _pass(s);
    }
  }

  Widget _lobby() {
    final enough = _roster.length >= widget.minPlayers;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('📶', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 12),
            Text('المؤشر', style: _t(28)),
            const SizedBox(height: 8),
            Text(
              'فريقين بيقروا أفكار بعض! الواصي بيشوف هدف مخفي على مؤشر بين حاجتين متضادتين ويقول تلميح واحد بس. فريقه يحرك المؤشر لأقرب نقطة للهدف، والفريق التاني يخمن الهدف شمال ولا يمين.',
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
                key: const ValueKey('wv_start'),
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

  int _scoresOf(Map<String, dynamic> s, int i) =>
      (s['scores'] as List).cast<int>()[i];

  double _dialOf(Map<String, dynamic> s) => (s['dial'] as num).toDouble();

  double _targetOf(Map<String, dynamic> s) =>
      ((s['target'] ?? 50) as num).toDouble();

  Widget _scoreHeader(Map<String, dynamic> s) {
    final a = _scoresOf(s, 0);
    final b = _scoresOf(s, 1);
    final aTurn = s['teamATurn'] == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _teamScoreChip('الفريق الأول', a, aTurn),
          _teamScoreChip('الفريق التاني', b, !aTurn),
        ],
      ),
    );
  }

  Widget _teamScoreChip(String label, int score, bool active) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: active ? FlatColors.mintDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: FlatColors.ink, width: 2),
      ),
      child: Text(
        '$label: $score',
        key: ValueKey('wv_score_${active ? 'on' : 'off'}'),
        style: _t(15, color: active ? Colors.white : FlatColors.ink),
        textDirection: TextDirection.rtl,
      ),
    );
  }

  Widget _spectrumLabels(Map<String, dynamic>? pair) {
    if (pair == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            pair['left'].toString(),
            style: _t(17, color: FlatColors.mafia),
            textDirection: TextDirection.rtl,
          ),
          Text(
            pair['right'].toString(),
            style: _t(17, color: FlatColors.detective),
            textDirection: TextDirection.rtl,
          ),
        ],
      ),
    );
  }

  Widget _dialWidget({
    required double dial,
    required double target,
    required bool showTarget,
    bool interactive = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = w * 0.56;
        return GestureDetector(
          key: const ValueKey('wv_dial'),
          onPanUpdate: interactive
              ? (d) {
                  final box = context.findRenderObject() as RenderBox?;
                  if (box == null) return;
                  final local = box.globalToLocal(d.globalPosition);
                  final cx = w / 2;
                  final cy = h - 8;
                  final dx = local.dx - cx;
                  final dy = cy - local.dy;
                  var ang = math.atan2(dy, dx); // pi..0 left->right
                  ang = ang.clamp(0.0, math.pi);
                  setState(() => _dial = (1 - ang / math.pi) * 100);
                }
              : null,
          onPanEnd: interactive && _host ? (_) => _publish() : null,
          child: CustomPaint(
            size: Size(w, h),
            painter: _WvDialPainter(
              dial: dial,
              target: target,
              showTarget: showTarget,
            ),
          ),
        );
      },
    );
  }

  Widget _pass(Map<String, dynamic> s) {
    final names = _names0(s);
    final seat = s['psychic'] as int;
    final psychicName = seat < names.length ? names[seat] : '';
    final aTurn = s['teamATurn'] == true;
    final teamName = aTurn ? 'الأول' : 'التاني';
    final iAmPsychic = (_mySeat < 0 ? 0 : _mySeat) == seat;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _scoreHeader(s),
            _card(
              Column(
                children: [
                  const Text('✨', style: TextStyle(fontSize: 64)),
                  const SizedBox(height: 12),
                  Text(
                    'الواصي: $psychicName',
                    key: const ValueKey('wv_psychic_name'),
                    textAlign: TextAlign.center,
                    style: _t(26),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'فريق $teamName.. هو بس اللي يشوف الهدف',
                    textAlign: TextAlign.center,
                    style: _t(16, w: FontWeight.w600),
                    textDirection: TextDirection.rtl,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (iAmPsychic)
              _btn(
                'تمام، أنا $psychicName',
                _sendPsychicReady,
                key: const ValueKey('wv_im_psychic'),
              )
            else
              Text(
                'استنى $psychicName يشوف الهدف ⏳',
                textAlign: TextAlign.center,
                style: _t(15),
              ),
          ],
        ),
      ),
    );
  }

  Widget _clueView(Map<String, dynamic> s) {
    final names = _names0(s);
    final seat = s['psychic'] as int;
    final psychicName = seat < names.length ? names[seat] : '';
    final iAmPsychic = (_mySeat < 0 ? 0 : _mySeat) == seat;
    final sec = _secret;
    final haveSecret =
        sec != null && sec['game'] == s['game'] && sec['round'] == s['round'];
    if (!iAmPsychic) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _scoreHeader(s),
              const Text('🤫', style: TextStyle(fontSize: 56)),
              const SizedBox(height: 12),
              Text(
                '$psychicName بيجهز التلميح...',
                key: const ValueKey('wv_wait_clue'),
                textAlign: TextAlign.center,
                style: _t(20),
                textDirection: TextDirection.rtl,
              ),
              const SizedBox(height: 8),
              Text(
                'هو بس اللي شايف الهدف 👀',
                textAlign: TextAlign.center,
                style: _t(14, w: FontWeight.w600),
                textDirection: TextDirection.rtl,
              ),
            ],
          ),
        ),
      );
    }
    final pair = haveSecret
        ? {'left': sec['left'], 'right': sec['right']}
        : null;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _scoreHeader(s),
          Text(
            '$psychicName، الهدف قدامك بس.. محدش يبص! 🤫',
            textAlign: TextAlign.center,
            style: _t(18),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 8),
          _spectrumLabels(pair),
          _dialWidget(
            dial: _dialOf(s),
            target: haveSecret
                ? (sec['target'] as num?)?.toDouble() ?? 50
                : _dialOf(s),
            showTarget: haveSecret,
          ),
          const SizedBox(height: 12),
          Text(
            'قول تلميح مكانه على المؤشر:',
            textAlign: TextAlign.center,
            style: _t(16, w: FontWeight.w700),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('wv_clue_field'),
            controller: _clueController,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: _t(20, w: FontWeight.w700),
            decoration: InputDecoration(
              hintText: 'مثال: قهوة الصبح...',
              hintStyle: _t(
                16,
                w: FontWeight.w600,
                color: FlatColors.ink.withValues(alpha: 0.4),
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide(color: FlatColors.ink, width: 2),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide(color: FlatColors.ink, width: 2),
              ),
            ),
            onSubmitted: (_) => _sendClue(),
          ),
          if (_clueError != null) ...[
            const SizedBox(height: 8),
            Text(
              _clueError!,
              key: const ValueKey('wv_clue_error'),
              textAlign: TextAlign.center,
              style: _t(14, color: FlatColors.mafia, w: FontWeight.w800),
              textDirection: TextDirection.rtl,
            ),
          ],
          const SizedBox(height: 14),
          _btn(
            _clueSent ? 'اتبعت.. استنى الفريق ⏳' : 'قولتها! اخفي الهدف 🙈',
            _clueSent ? null : _sendClue,
            key: const ValueKey('wv_clue_send'),
          ),
        ],
      ),
    );
  }

  Widget _teamView(Map<String, dynamic> s) {
    final teamName = s['teamATurn'] == true ? 'الأول' : 'التاني';
    final pair = s['pair'] is Map
        ? Map<String, dynamic>.from(s['pair'] as Map)
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _scoreHeader(s),
        Text(
          'فريق $teamName، حركوا المؤشر! 🎯',
          textAlign: TextAlign.center,
          style: _t(20),
          textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: FlatColors.ink, width: 2),
          ),
          child: Text(
            'التلميح: ${s['clue']}',
            key: const ValueKey('wv_clue_chip'),
            textAlign: TextAlign.center,
            style: _t(20, color: FlatColors.mintDark, w: FontWeight.w800),
            textDirection: TextDirection.rtl,
          ),
        ),
        const SizedBox(height: 10),
        _spectrumLabels(pair),
        _dialWidget(
          dial: _dialOf(s),
          target: 50,
          showTarget: false,
          interactive: _host,
        ),
        const Spacer(),
        if (_host)
          _btn(
            'ثبّتوا المؤشر 🔐',
            _lockDial,
            key: const ValueKey('wv_lock'),
            color: FlatColors.tilePastels[4],
          )
        else
          Text(
            'الهوست بيحرك المؤشر بالنيابة عن فريق $teamName 🎚️',
            textAlign: TextAlign.center,
            style: _t(13, w: FontWeight.w600),
            textDirection: TextDirection.rtl,
          ),
      ],
    );
  }

  Widget _leftRight(Map<String, dynamic> s) {
    final otherName = s['teamATurn'] == true ? 'التاني' : 'الأول';
    final pair = s['pair'] is Map
        ? Map<String, dynamic>.from(s['pair'] as Map)
        : null;
    final other = _seats(s, s['teamATurn'] == true ? 'teamB' : 'teamA');
    final mySeat = _mySeat < 0 ? 0 : _mySeat;
    final canGuess = _host || other.contains(mySeat);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _scoreHeader(s),
        Text(
          'فريق $otherName: الهدف شمال ولا يمين؟ ↔️',
          textAlign: TextAlign.center,
          style: _t(20),
          textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 6),
        Text(
          'لو صحبتكم صح، تاخدوا نقطة من دور غيركم!',
          textAlign: TextAlign.center,
          style: _t(14, w: FontWeight.w600),
          textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 10),
        _spectrumLabels(pair),
        _dialWidget(dial: _dialOf(s), target: 50, showTarget: false),
        const Spacer(),
        if (canGuess)
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  key: const ValueKey('wv_right'),
                  onPressed: () => _sendGuess(false),
                  icon: const Icon(Icons.arrow_forward, size: 28),
                  label: Text('يمين', style: _t(22)),
                  style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                    backgroundColor: FlatColors.detective,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: ElevatedButton.icon(
                  key: const ValueKey('wv_left'),
                  onPressed: () => _sendGuess(true),
                  icon: const Icon(Icons.arrow_back, size: 28),
                  label: Text('شمال', style: _t(22)),
                  style: ElevatedButton.styleFrom(
            disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
            disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
                    backgroundColor: FlatColors.mafia,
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
        else
          Text(
            'فريق $otherName هو اللي يخمن ⏳',
            textAlign: TextAlign.center,
            style: _t(14),
          ),
      ],
    );
  }

  Widget _revealView(Map<String, dynamic> s) {
    final teamName = s['teamATurn'] == true ? 'الأول' : 'التاني';
    final otherName = s['teamATurn'] == true ? 'التاني' : 'الأول';
    final pts = (s['lastPts'] as int?) ?? 0;
    final lrLeft = s['lrLeft'] == true;
    final (emoji, headline) = switch (pts) {
      4 => ('🎯', 'في القلب! 4 نقاط'),
      3 => ('🔥', 'قريب جدًا! 3 نقاط'),
      2 => ('👍', 'داخل الهدف! نقطتين'),
      _ => ('💨', 'بره الهدف خالص!'),
    };
    final pair = s['pair'] is Map
        ? Map<String, dynamic>.from(s['pair'] as Map)
        : null;
    final someoneWon = _scoresOf(s, 0) >= 10 || _scoresOf(s, 1) >= 10;
    final tied = _scoresOf(s, 0) == _scoresOf(s, 1);
    final catchUp = s['catchUp'] == true;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _scoreHeader(s),
          Text(
            '$emoji  $headline',
            key: const ValueKey('wv_headline'),
            textAlign: TextAlign.center,
            style: _t(24),
            textDirection: TextDirection.rtl,
          ).animate().scale(duration: 400.ms, curve: Curves.easeOutBack),
          const SizedBox(height: 4),
          if (s['lastLr'] == true)
            Text(
              'وفريق $otherName خطف نقطة بالـ${lrLeft ? "شمال" : "يمين"} الصح! ⚡',
              textAlign: TextAlign.center,
              style: _t(15, color: FlatColors.detective, w: FontWeight.w800),
              textDirection: TextDirection.rtl,
            ),
          if (catchUp)
            Text(
              'قاعدة اللحاق! فريق $teamName لسه متأخر.. يلعبوا تاني فورًا 🔁',
              textAlign: TextAlign.center,
              style: _t(15, color: FlatColors.mafia, w: FontWeight.w800),
              textDirection: TextDirection.rtl,
            ),
          const SizedBox(height: 8),
          _spectrumLabels(pair),
          _dialWidget(dial: _dialOf(s), target: _targetOf(s), showTarget: true),
          const SizedBox(height: 16),
          if (_host)
            _btn(
              someoneWon && !tied
                  ? 'النتيجة النهائية'
                  : (catchUp ? 'دور اللحاق 🔁' : 'الدور الجاي'),
              _nextRound,
              key: const ValueKey('wv_next'),
              color: FlatColors.tilePastels[4],
            )
          else
            Text('استنى الهوست ⏳', textAlign: TextAlign.center, style: _t(14)),
        ],
      ),
    );
  }

  Widget _over(Map<String, dynamic> s) {
    final names = _names0(s);
    final aWon = s['winner'] == 'a';
    final winName = aWon ? 'الأول' : 'التاني';
    final winners = _seats(s, aWon ? 'teamA' : 'teamB');
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '🏆',
              style: TextStyle(fontSize: 72),
            ).animate().scale(duration: 500.ms, curve: Curves.elasticOut),
            Text(
              'الفريق $winName كسب!',
              key: const ValueKey('wv_over_title'),
              textAlign: TextAlign.center,
              style: _t(28),
              textDirection: TextDirection.rtl,
            ),
            Text(
              '${_scoresOf(s, 0)} - ${_scoresOf(s, 1)}',
              key: const ValueKey('wv_over_score'),
              style: _t(22, color: FlatColors.mintDark, w: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            _card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الأبطال:',
                    style: _t(16),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 8),
                  for (final i in winners)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        '⭐ ${names[i]}',
                        style: _t(17, w: FontWeight.w700),
                        textDirection: TextDirection.rtl,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_host)
              _btn('العبوا تاني!', _rematch, key: const ValueKey('wv_again')),
          ],
        ),
      ),
    );
  }
}

/// The semicircular spectrum dial: identical geometry to the offline game's
/// painter (4-pt wedge ±3, 3-pt ±7, 2-pt ±11 around the target).
class _WvDialPainter extends CustomPainter {
  final double dial; // 0..100 (left..right)
  final double target; // 0..100
  final bool showTarget;

  _WvDialPainter({
    required this.dial,
    required this.target,
    required this.showTarget,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height - 8;
    final radius = size.width / 2 - 12;

    final basePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: radius),
      math.pi,
      math.pi,
      true,
      basePaint,
    );

    if (showTarget) {
      void wedge(double centerPct, double halfWidth, Color color) {
        final startPct = (centerPct - halfWidth).clamp(0.0, 100.0);
        final endPct = (centerPct + halfWidth).clamp(0.0, 100.0);
        // y-down canvas: the upper semicircle runs clockwise from angle pi
        // (left) through 3pi/2 (top) to 2pi (right).
        final startAng = math.pi + (startPct / 100) * math.pi;
        final sweep = ((endPct - startPct) / 100) * math.pi;
        canvas.drawArc(
          Rect.fromCircle(center: Offset(cx, cy), radius: radius - 14),
          startAng,
          sweep,
          true,
          Paint()..color = color,
        );
      }

      wedge(target, 11, FlatColors.day.withValues(alpha: 0.5));
      wedge(target, 7, FlatColors.doctor.withValues(alpha: 0.65));
      wedge(target, 3, FlatColors.mintDark);
    }

    // Outline
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: radius),
      math.pi,
      math.pi,
      true,
      Paint()
        ..color = FlatColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Needle
    final ang = math.pi - (dial / 100) * math.pi;
    final tip = Offset(
      cx + (radius - 6) * math.cos(ang),
      cy - (radius - 6) * math.sin(ang),
    );
    canvas.drawLine(
      Offset(cx, cy),
      tip,
      Paint()
        ..color = FlatColors.mafia
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(Offset(cx, cy), 10, Paint()..color = FlatColors.ink);
  }

  @override
  bool shouldRepaint(_WvDialPainter old) =>
      old.dial != dial || old.target != target || old.showTarget != showTarget;
}
