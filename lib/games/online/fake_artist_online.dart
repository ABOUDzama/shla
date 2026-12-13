import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/fake_artist_data.dart';
import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';

/// رسمة على بعض: كل اللاعبين بيرسموا نفس الرسمة خط خط، وواحد منهم (المزيف)
/// مش عارف الكلمة. الكلمة بتتبعت لكل الرسامين لوحدهم بـ `__to`، والمزيف
/// بيوصله إنه مزيف بس. بعد دورين تصويت، ولو اتكشف بيدور على الكلمة.
class FakeArtistOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const FakeArtistOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<FakeArtistOnline> createState() => _FakeArtistOnlineState();
}

class _FakeArtistOnlineState extends State<FakeArtistOnline> {
  static const String _game = 'fake_artist';
  static const int _winPoints = 5;

  final Random _rng = Random();

  String _phase = 'lobby'; // lobby, draw, vote, guess, reveal, over
  String _qm = '';
  String _category = '';
  String _turnName = '';
  int _drawRound = 1;
  String _title = '';
  List<String> _options = [];
  String _note = '';
  bool _iAmFake = false;
  bool _iKnowTitle = false;
  String _caught = '';
  String _revealTitle = '';
  bool _fakeCaught = false;
  final Map<String, int> _scores = {};
  final Map<String, int> _votes = {};
  final List<List<Offset>> _strokes = [];
  final List<Color> _strokeColors = [];
  List<Offset>? _current;

  // Host-only.
  String _hostFake = '';
  String _hostTitle = '';
  List<String> _hostOptions = [];
  List<String> _artists = [];
  int _drawTurn = 0;
  final Map<String, String> _hostVotes = {};
  int _qmIdx = 0;
  List<String> _order = [];

  @override
  void initState() {
    super.initState();
    SocketService().socket.on('game_move', _onMove);
  }

  @override
  void dispose() {
    SocketService().socket.off('game_move', _onMove);
    super.dispose();
  }

  void _emit(Map<String, dynamic> moveData) {
    moveData['gameName'] = _game;
    if (widget.isHost) {
      _onMove({'moveData': _ownMove(moveData)});
    }
    SocketService().sendGameMove(widget.roomCode, moveData);
  }

  Map<String, dynamic> _ownMove(Map<String, dynamic> moveData) => {
    for (final e in moveData.entries)
      e.key: e.value is Map
          ? Map<String, dynamic>.from(e.value as Map)
          : e.value is List
          ? List<dynamic>.from(e.value as List)
          : e.value,
  };

  String? _socketIdOf(String name) {
    for (final p in widget.roomPlayers ?? const []) {
      if (p is Map && p['name']?.toString() == name) {
        final id = p['id'];
        if (id is String && id.isNotEmpty) return id;
      }
    }
    return null;
  }

  String? _hostSocketId() {
    for (final p in widget.roomPlayers ?? const []) {
      if (p is Map &&
          (p['isHost'] == true || p['isHost'] == 1 || p['isHost'] == 'true')) {
        final id = p['id'];
        if (id is String && id.isNotEmpty) return id;
      }
    }
    return null;
  }

  void _emitToPlayer(String name, Map<String, dynamic> moveData) {
    final id = _socketIdOf(name);
    if (id == null) return;
    moveData['gameName'] = _game;
    moveData['__to'] = id;
    SocketService().sendGameMove(widget.roomCode, moveData);
  }

  void _emitToHost(Map<String, dynamic> moveData) {
    final id = _hostSocketId();
    if (id == null) return;
    moveData['gameName'] = _game;
    moveData['__to'] = id;
    SocketService().sendGameMove(widget.roomCode, moveData);
  }

  void _onMove(dynamic data) {
    if (!mounted) return;
    final move = (data is Map && data['moveData'] != null)
        ? Map<String, dynamic>.from(data['moveData'])
        : Map<String, dynamic>.from(data);
    if (move['gameName'] != _game) return;

    switch (move['type']) {
      case 'round_start':
        _qm = move['qm']?.toString() ?? '';
        _category = move['category']?.toString() ?? '';
        _iAmFake = false;
        _iKnowTitle = false;
        _title = '';
        _note = '';
        _caught = '';
        _revealTitle = '';
        _fakeCaught = false;
        _votes.clear();
        _strokes.clear();
        _strokeColors.clear();
        _current = null;
        _drawRound = 1;
        AudioService.playSuccess();
        setState(() => _phase = 'draw');
        break;
      case 'qm_pick':
        _options =
            (move['options'] as List?)?.map((e) => e.toString()).toList() ??
            const [];
        setState(() => _phase = 'pick');
        break;
      case 'pick':
        if (!widget.isHost) return;
        _hostBeginRound(move['title']?.toString() ?? '');
        break;
      case 'role':
        _iAmFake = move['fake'] == true;
        if (move['title'] != null) {
          _title = move['title'].toString();
          _iKnowTitle = true;
        }
        setState(() {});
        break;
      case 'stroke_turn':
        _turnName = move['player']?.toString() ?? '';
        _drawRound = (move['round'] as num?)?.toInt() ?? _drawRound;
        setState(() {});
        break;
      case 'stroke':
        final pts =
            (move['points'] as List?)
                ?.map(
                  (p) => Offset(
                    ((p as List)[0] as num).toDouble(),
                    (p[1] as num).toDouble(),
                  ),
                )
                .toList() ??
            const <Offset>[];
        if (pts.length >= 2) {
          _strokes.add(pts);
          _strokeColors.add(
            Color((move['color'] as num?)?.toInt() ?? 0xFF222222),
          );
        }
        _turnName = move['next']?.toString() ?? _turnName;
        _drawRound = (move['round'] as num?)?.toInt() ?? _drawRound;
        setState(() {});
        break;
      case 'draw':
        if (!widget.isHost) return;
        final pts =
            (move['points'] as List?)
                ?.map(
                  (p) => Offset(
                    ((p as List)[0] as num).toDouble(),
                    (p[1] as num).toDouble(),
                  ),
                )
                .toList() ??
            const <Offset>[];
        _hostStroke(pts, (move['color'] as num?)?.toInt() ?? 0xFF222222);
        break;
      case 'vote':
        if (!widget.isHost) return;
        _hostVote(
          move['voter']?.toString() ?? '',
          move['suspect']?.toString() ?? '',
        );
        break;
      case 'guess':
        if (!widget.isHost) return;
        _applyScore(fakeGuessedRight: move['title']?.toString() == _hostTitle);
        break;
      case 'vote_start':
        _votes.clear();
        _note = 'صوّتوا على المزيف';
        setState(() => _phase = 'vote');
        break;
      case 'vote_done':
        _note = 'وصل ${move['count']} صوت من ${move['total']}';
        setState(() {});
        break;
      case 'reveal':
        _fakeCaught = move['fakeCaught'] == true;
        _caught = move['fake']?.toString() ?? '';
        _revealTitle = move['title']?.toString() ?? '';
        if (move['scores'] is Map) {
          _scores
            ..clear()
            ..addAll(
              (move['scores'] as Map).map(
                (k, v) => MapEntry(k.toString(), (v as num).toInt()),
              ),
            );
        }
        _note = move['note']?.toString() ?? '';
        AudioService.playSuccess();
        setState(() => _phase = 'reveal');
        break;
      case 'guess_title':
        _options =
            (move['options'] as List?)?.map((e) => e.toString()).toList() ??
            const [];
        setState(() => _phase = 'guess');
        break;
      case 'game_over':
        if (move['scores'] is Map) {
          _scores
            ..clear()
            ..addAll(
              (move['scores'] as Map).map(
                (k, v) => MapEntry(k.toString(), (v as num).toInt()),
              ),
            );
        }
        AudioService.playWinVoice();
        setState(() => _phase = 'over');
        break;
    }
  }

  List<String> _allNames() {
    final names = <String>[];
    for (final p in widget.roomPlayers ?? const []) {
      if (p is Map) {
        final n = p['name']?.toString();
        if (n != null && n.isNotEmpty && !names.contains(n)) names.add(n);
      }
    }
    final me = widget.playerName;
    if (me != null && me.isNotEmpty && !names.contains(me)) names.add(me);
    if (names.isEmpty) names.addAll(['لاعب 1', 'لاعب 2', 'لاعب 3']);
    return names;
  }

  bool get _isMyTurn =>
      _phase == 'draw' && _turnName == (widget.playerName ?? '');

  // ---- Host ----

  void _hostStart() {
    if (!widget.isHost) return;
    _order = _allNames();
    _scores
      ..clear()
      ..addAll({for (final n in _order) n: 0});
    _qmIdx = 0;
    _hostSetupRound();
  }

  void _hostSetupRound() {
    final names = _order;
    _qm = names[_qmIdx % names.length];
    final artists = [
      for (var i = 0; i < names.length; i++)
        if (i != _qmIdx % names.length) names[i],
    ];
    if (artists.isEmpty) return;
    _hostFake = artists[_rng.nextInt(artists.length)];
    final cat = fakeArtistCategories[_rng.nextInt(fakeArtistCategories.length)];
    _category = (cat['category'] ?? cat['name'] ?? 'حاجة').toString();
    final titles = (cat['titles'] as List).cast<String>().toList()
      ..shuffle(_rng);
    _hostOptions = titles.take(3).toList();
    _hostTitle = '';
    _artists = artists;
    _drawTurn = 0;
    _hostVotes.clear();

    _emit({'type': 'round_start', 'qm': _qm, 'category': _category});

    // صاحب الفئة بيختار الكلمة من 3، وبعدها بنوزّع الأدوار.
    if (_qm == widget.playerName && widget.isHost) {
      setState(() {
        _options = List<String>.from(_hostOptions);
        _phase = 'pick';
      });
    } else {
      _emitToPlayer(_qm, {'type': 'qm_pick', 'options': _hostOptions});
    }
  }

  void _hostBeginRound(String title) {
    _hostTitle = title;
    _emit({'type': 'round_start', 'qm': _qm, 'category': _category});
    // After the broadcast: round_start clears the local card/role state.
    if (_qm == widget.playerName && widget.isHost) {
      setState(() {
        _title = title;
        _iKnowTitle = true;
        _iAmFake = false;
      });
    }
    for (final n in _artists) {
      if (n == _hostFake) {
        if (n == widget.playerName && widget.isHost) {
          setState(() {
            _iAmFake = true;
            _iKnowTitle = false;
          });
        } else {
          _emitToPlayer(n, {'type': 'role', 'fake': true});
        }
      } else {
        if (n == widget.playerName && widget.isHost) {
          setState(() {
            _iAmFake = false;
            _iKnowTitle = true;
            _title = _hostTitle;
          });
        } else {
          _emitToPlayer(n, {
            'type': 'role',
            'fake': false,
            'title': _hostTitle,
          });
        }
      }
    }
    _emit({'type': 'stroke_turn', 'player': _artists[_drawTurn], 'round': 1});
  }

  void _hostStroke(List<Offset> pts, int colorValue) {
    if (_artists.isEmpty) return;
    final lastRound = _drawRound;
    // advance: each artist draws twice
    if (_drawTurn < _artists.length - 1) {
      _drawTurn++;
    } else {
      _drawTurn = 0;
      if (lastRound >= 2) {
        // both rounds done -> vote
        _emit({
          'type': 'stroke',
          'points': [
            for (final p in pts) [p.dx, p.dy],
          ],
          'color': colorValue,
          'next': '',
          'round': lastRound,
        });
        _emit({'type': 'vote_start'});
        return;
      }
      _drawRound = 2;
    }
    _emit({
      'type': 'stroke',
      'points': [
        for (final p in pts) [p.dx, p.dy],
      ],
      'color': colorValue,
      'next': _artists[_drawTurn],
      'round': _drawRound,
    });
  }

  void _hostVote(String voter, String suspect) {
    if (voter.isEmpty || suspect.isEmpty) return;
    _hostVotes[voter] = suspect;
    _emit({
      'type': 'vote_done',
      'count': _hostVotes.length,
      'total': _artists.length,
    });
    if (_hostVotes.length >= _artists.length) _hostTally();
  }

  void _hostTally() {
    final tally = <String, int>{};
    for (final s in _hostVotes.values) {
      tally[s] = (tally[s] ?? 0) + 1;
    }
    var maxVotes = 0;
    var leaders = 0;
    String leader = '';
    for (final e in tally.entries) {
      if (e.value > maxVotes) {
        maxVotes = e.value;
        leaders = 1;
        leader = e.key;
      } else if (e.value == maxVotes) {
        leaders++;
      }
    }
    _fakeCaught = leaders == 1 && leader == _hostFake;
    if (_fakeCaught) {
      // The fake gets a shot at naming the title.
      final opts = List<String>.from(_hostOptions)..shuffle(_rng);
      if (_hostFake == widget.playerName && widget.isHost) {
        setState(() {
          _options = opts;
          _phase = 'guess';
        });
      } else {
        _emitToPlayer(_hostFake, {'type': 'guess_title', 'options': opts});
      }
      _emit({
        'type': 'reveal',
        'fakeCaught': true,
        'fake': _hostFake,
        'title': _hostTitle,
        'scores': Map<String, int>.from(_scores),
        'note': 'المزيف اتكشف! بيدور على الكلمة',
      });
      return;
    }
    _applyScore(fakeGuessedRight: true);
  }

  void _applyScore({required bool fakeGuessedRight}) {
    if (!_fakeCaught || fakeGuessedRight) {
      _scores[_hostFake] = (_scores[_hostFake] ?? 0) + 2;
      _scores[_qm] = (_scores[_qm] ?? 0) + 2;
    } else {
      for (final a in _artists) {
        if (a != _hostFake) _scores[a] = (_scores[a] ?? 0) + 1;
      }
    }
    final winner =
        _scores.values.any((v) => v >= _winPoints) || _scores.isEmpty;
    _emit({
      'type': winner ? 'game_over' : 'reveal',
      'fakeCaught': _fakeCaught,
      'fake': _hostFake,
      'title': _hostTitle,
      'scores': Map<String, int>.from(_scores),
      'note': _fakeCaught
          ? (fakeGuessedRight ? 'المزيف عرف الكلمة!' : 'المزيف غلط في الكلمة')
          : 'المزيف هرب!',
    });
  }

  void _hostNextRound() {
    if (!widget.isHost) return;
    _qmIdx++;
    _hostSetupRound();
  }

  // ---- Player ----

  void _endStroke(List<Offset> pts, int colorValue) {
    if (!_isMyTurn) return;
    AudioService.playClick();
    if (widget.isHost) {
      _hostStroke(pts, colorValue);
    } else {
      _emitToHost({
        'type': 'draw',
        'points': [
          for (final p in pts) [p.dx, p.dy],
        ],
        'color': colorValue,
      });
    }
  }

  void _vote(String suspect) {
    if (_phase != 'vote') return;
    AudioService.playClick();
    setState(() => _votes[widget.playerName ?? ''] = 1);
    if (widget.isHost) {
      _hostVote(widget.playerName ?? 'لاعب', suspect);
    } else {
      _emitToHost({
        'type': 'vote',
        'voter': widget.playerName ?? 'لاعب',
        'suspect': suspect,
      });
    }
  }

  void _pickTitle(String title) {
    if (_phase != 'pick') return;
    AudioService.playClick();
    if (widget.isHost) {
      _hostBeginRound(title);
    } else {
      setState(() {
        _title = title;
        _iKnowTitle = true;
      });
      _emitToHost({'type': 'pick', 'title': title});
    }
  }

  void _guess(String title) {
    if (_phase != 'guess') return;
    AudioService.playClick();
    if (widget.isHost) {
      _applyScore(fakeGuessedRight: title == _hostTitle);
    } else {
      _emitToHost({'type': 'guess', 'title': title});
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: _game,
      title: 'الرسام المزيف (أونلاين)',
      backgroundColor: FunkyColors.amber,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: switch (_phase) {
          'draw' => _buildDraw(),
          'vote' => _buildVote(),
          'guess' => _buildGuess(),
          'pick' => _buildPick(),
          'reveal' => _buildReveal(),
          'over' => _buildOver(),
          _ => _buildLobby(),
        },
      ),
    );
  }

  Widget _buildLobby() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🖌️', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'الرسام المزيف',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'الكل بيرسم نفس الرسمة خط خط، وواحد فيكم مش عارف الكلمة. بعد دورين تصويت: لو المزيف اتكشف بيدور على الكلمة، ولو عرفها بيكسب مع صاحب الفئة.',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 14,
            color: FlatColors.ink.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: 22),
        if (widget.isHost)
          FunkyButton(
            label: 'ابدأ اللعبة',
            accent: FlatColors.tilePastels[2],
            icon: Icons.play_arrow_rounded,
            onPressed: _hostStart,
          )
        else
          Text(
            'مستنيين المضيف يبدأ',
            style: flatCairo(fontSize: 15, color: FlatColors.ink),
          ),
      ],
    );
  }

  Widget _buildDraw() {
    return Column(
      children: [
        Text(
          'الفئة: $_category — الدور $_drawRound من 2',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _iAmFake
              ? 'انت المزيف 🤫 مش عارف الكلمة.. ارسم عادي ومتبانش'
              : (_iKnowTitle ? 'الكلمة: $_title' : 'مستني الكلمة'),
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: _iKnowTitle && !_iAmFake ? 18 : 13,
            fontWeight: FontWeight.w900,
            color: _iAmFake ? FunkyColors.coral : FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: FlatColors.tileWhite,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: FlatColors.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: LayoutBuilder(
                builder: (context, c) {
                  final size = Size(c.maxWidth, c.maxHeight);
                  return GestureDetector(
                    onPanStart: (d) {
                      if (!_isMyTurn) return;
                      setState(() => _current = [d.localPosition]);
                    },
                    onPanUpdate: (d) {
                      if (!_isMyTurn || _current == null) return;
                      setState(() => _current!.add(d.localPosition));
                    },
                    onPanEnd: (d) {
                      if (_current == null) return;
                      final pts = _current!;
                      setState(() => _current = null);
                      if (pts.length < 2) return;
                      _endStroke([
                        for (final p in pts)
                          Offset(p.dx / size.width, p.dy / size.height),
                      ], 0xFF222222);
                    },
                    child: CustomPaint(
                      painter: _SharedPainter(
                        strokes: _strokes,
                        colors: _strokeColors,
                        current: _current,
                        currentColor: const Color(0xFF222222),
                      ),
                      size: Size.infinite,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _isMyTurn ? 'دورك: ارسم خط واحد ✍️' : 'دور $_turnName',
          style: flatCairo(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
      ],
    );
  }

  Widget _buildVote() {
    return SingleChildScrollView(
      child: Column(
        children: [
          const Text('🕵️', style: TextStyle(fontSize: 56)),
          const SizedBox(height: 10),
          Text(
            'مين المزيف؟',
            style: flatCairo(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _note,
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 13,
              color: FlatColors.ink.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          for (final n in _artists)
            if (n != widget.playerName)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SizedBox(
                  width: double.infinity,
                  child: FunkyButton(
                    label: n,
                    accent: FlatColors.tilePastels[3],
                    onPressed: () => _vote(n),
                  ),
                ),
              ),
          if (_votes.containsKey(widget.playerName ?? ''))
            Text(
              'صوتك وصل',
              style: flatCairo(fontSize: 13, color: FlatColors.ink),
            ),
        ],
      ),
    );
  }

  Widget _buildPick() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'اختار الكلمة اللي الكل هيرسمها',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'الفئة: $_category',
          textAlign: TextAlign.center,
          style: flatCairo(fontSize: 14, color: FlatColors.ink),
        ),
        const SizedBox(height: 18),
        for (var i = 0; i < _options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SizedBox(
              width: double.infinity,
              child: FunkyButton(
                label: _options[i],
                accent:
                    FlatColors.tilePastels[i % FlatColors.tilePastels.length],
                onPressed: () => _pickTitle(_options[i]),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildGuess() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'اتكشفت! 😅 اختار الكلمة الصح',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 18),
        for (var i = 0; i < _options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SizedBox(
              width: double.infinity,
              child: FunkyButton(
                label: _options[i],
                accent:
                    FlatColors.tilePastels[i % FlatColors.tilePastels.length],
                onPressed: () => _guess(_options[i]),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildReveal() {
    return SingleChildScrollView(
      child: Column(
        children: [
          Text(
            _fakeCaught ? 'المزيف كان: $_caught' : 'المزيف كان: $_caught وهرب!',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'الكلمة كانت: $_revealTitle',
            textAlign: TextAlign.center,
            style: flatCairo(fontSize: 16, color: FlatColors.ink),
          ),
          const SizedBox(height: 8),
          Text(
            _note,
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 13,
              color: FlatColors.ink.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          for (final e
              in (_scores.entries.toList()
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
              label: 'الجولة الجاية',
              accent: FlatColors.tilePastels[2],
              icon: Icons.skip_next_rounded,
              onPressed: _hostNextRound,
            ),
        ],
      ),
    );
  }

  Widget _buildOver() {
    final ranked = _scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🏆', style: TextStyle(fontSize: 70)),
        const SizedBox(height: 10),
        Text(
          ranked.isEmpty ? 'خلصنا!' : '${ranked.first.key} كسب!',
          style: flatCairo(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        for (final e in ranked)
          Text(
            '${e.key}: ${e.value}',
            style: flatCairo(fontSize: 15, color: FlatColors.ink),
          ),
      ],
    );
  }
}

class _SharedPainter extends CustomPainter {
  final List<List<Offset>> strokes;
  final List<Color> colors;
  final List<Offset>? current;
  final Color currentColor;

  _SharedPainter({
    required this.strokes,
    required this.colors,
    required this.current,
    required this.currentColor,
  });

  void _draw(Canvas canvas, Size size, List<Offset> pts, Color color) {
    if (pts.length < 2) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < pts.length - 1; i++) {
      canvas.drawLine(
        Offset(pts[i].dx * size.width, pts[i].dy * size.height),
        Offset(pts[i + 1].dx * size.width, pts[i + 1].dy * size.height),
        paint,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < strokes.length; i++) {
      _draw(canvas, size, strokes[i], colors[i]);
    }
    if (current != null && current!.length >= 2) {
      // The in-progress stroke is in raw pixels while drawing.
      final paint = Paint()
        ..color = currentColor
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (var i = 0; i < current!.length - 1; i++) {
        canvas.drawLine(current![i], current![i + 1], paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SharedPainter old) => true;
}
