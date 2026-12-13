import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/heads_up_data.dart';
import '../../services/audio_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';

/// ثلاث جولات (أونلاين): كل فريق بياخد دوره، واحد بيبقى الشارح والكارت بيوصله
/// لوحده بـ `__to` (محدش تاني بيشوف الكلمة). الشارح بيتكلم في الفويس اللي في
/// الغرفة أصلاً، وهو اللي بيضغط "صح" أو "تخطي" زي ما بيحصل في الأوفلاين.
/// جولة 1: وصف بأي كلام. جولة 2: كلمة واحدة بس. جولة 3: تمثيل من غير كلام.
class ThreeRoundsOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const ThreeRoundsOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<ThreeRoundsOnline> createState() => _ThreeRoundsOnlineState();
}

class _ThreeRoundsOnlineState extends State<ThreeRoundsOnline> {
  static const String _game = 'three_rounds';
  static const int _deckSize = 40;
  static const int _turnSeconds = 30;

  final Random _rng = Random();

  String _phase = 'lobby'; // lobby, play, turnEnd, roundEnd, over
  int _round = 1;
  int _secondsLeft = _turnSeconds;
  String _cluegiver = '';
  int _team = 0;
  List<List<String>> _teams = [[], []];
  final List<int> _scores = [0, 0];
  final List<int> _roundScores = [0, 0];
  String _card = '';
  int _teamGuessed = 0;
  String _note = '';

  // Host-only.
  List<String> _deck = [];
  final List<String> _setAside = [];
  String _current = '';
  final List<int> _clueIdx = [0, 0];
  int _carrySeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    SocketService().socket.on('game_move', _onMove);
  }

  @override
  void dispose() {
    _timer?.cancel();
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

  /// One-level copy so applying a move locally never aliases host state.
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
      case 'card':
        _card = move['word']?.toString() ?? '';
        setState(() {});
        break;
      case 'turn_start':
        _round = (move['round'] as num?)?.toInt() ?? 1;
        _team = (move['team'] as num?)?.toInt() ?? 0;
        _cluegiver = move['cluegiver']?.toString() ?? '';
        _secondsLeft = (move['seconds'] as num?)?.toInt() ?? _turnSeconds;
        _teamGuessed = 0;
        _card = '';
        _note = move['note']?.toString() ?? '';
        if (move['scores'] is List) {
          final s = (move['scores'] as List)
              .map((e) => (e as num).toInt())
              .toList();
          if (s.length >= 2) {
            _scores[0] = s[0];
            _scores[1] = s[1];
          }
        }
        if (move['teams'] is List) {
          final t = (move['teams'] as List)
              .map((e) => (e as List).map((x) => x.toString()).toList())
              .toList();
          if (t.length >= 2) _teams = [t[0], t[1]];
        }
        AudioService.playSuccess();
        setState(() => _phase = 'play');
        break;
      case 'clock':
        _secondsLeft = (move['seconds'] as num?)?.toInt() ?? _secondsLeft;
        setState(() {});
        break;
      case 'correct':
        if (!widget.isHost) return;
        _hostCorrect();
        break;
      case 'pass':
        if (!widget.isHost) return;
        _hostPass();
        break;
      case 'scored':
        _card = move['card']?.toString() ?? _card;
        _teamGuessed = (move['teamGuessed'] as num?)?.toInt() ?? _teamGuessed;
        _secondsLeft = (move['seconds'] as num?)?.toInt() ?? _secondsLeft;
        if (move['scores'] is List) {
          final s = (move['scores'] as List)
              .map((e) => (e as num).toInt())
              .toList();
          if (s.length >= 2) {
            _scores[0] = s[0];
            _scores[1] = s[1];
          }
        }
        setState(() {});
        break;
      case 'passed':
        _secondsLeft = (move['seconds'] as num?)?.toInt() ?? _secondsLeft;
        _note = 'اتخطت: ${move['card']}';
        setState(() {});
        break;
      case 'turn_end':
        _note = move['note']?.toString() ?? '';
        if (move['roundScores'] is List) {
          final s = (move['roundScores'] as List)
              .map((e) => (e as num).toInt())
              .toList();
          if (s.length >= 2) {
            _roundScores[0] = s[0];
            _roundScores[1] = s[1];
          }
        }
        setState(() => _phase = 'turnEnd');
        break;
      case 'round_end':
        _note = move['note']?.toString() ?? '';
        if (move['scores'] is List) {
          final s = (move['scores'] as List)
              .map((e) => (e as num).toInt())
              .toList();
          if (s.length >= 2) {
            _scores[0] = s[0];
            _scores[1] = s[1];
          }
        }
        setState(() => _phase = 'roundEnd');
        break;
      case 'game_over':
        if (move['scores'] is List) {
          final s = (move['scores'] as List)
              .map((e) => (e as num).toInt())
              .toList();
          if (s.length >= 2) {
            _scores[0] = s[0];
            _scores[1] = s[1];
          }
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
    if (names.isEmpty) names.addAll(['لاعب 1', 'لاعب 2', 'لاعب 3', 'لاعب 4']);
    return names;
  }

  bool get _isCluegiver =>
      _phase == 'play' && _cluegiver == (widget.playerName ?? '');

  // ---- Host ----

  void _hostStart() {
    if (!widget.isHost) return;
    final names = List<String>.from(_allNames())..shuffle(_rng);
    _teams = [[], []];
    for (var i = 0; i < names.length; i++) {
      _teams[i % 2].add(names[i]);
    }
    _scores[0] = 0;
    _scores[1] = 0;
    _roundScores[0] = 0;
    _roundScores[1] = 0;
    _clueIdx[0] = 0;
    _clueIdx[1] = 0;
    _team = 0;
    _round = 1;
    _carrySeconds = 0;
    _buildDeck();
    _hostStartTurn();
  }

  void _buildDeck() {
    final pool = <String>{};
    for (final cat in headsUpCategories) {
      for (final w in (cat['words'] as List)) {
        pool.add(w.toString());
      }
    }
    final list = pool.toList()..shuffle(_rng);
    _deck = list.take(_deckSize).toList();
    _setAside.clear();
  }

  void _hostStartTurn({int? seconds}) {
    _timer?.cancel();
    _teamGuessed = 0;
    _secondsLeft = seconds ?? _turnSeconds;
    final cluegiver = _teams[_team][_clueIdx[_team] % _teams[_team].length];
    _emit({
      'type': 'turn_start',
      'round': _round,
      'team': _team,
      'cluegiver': cluegiver,
      'seconds': _secondsLeft,
      'scores': List<int>.from(_scores),
      'teams': [List<String>.from(_teams[0]), List<String>.from(_teams[1])],
      'note': _round == 1
          ? 'اشرح بأي كلام'
          : _round == 2
          ? 'كلمة واحدة بس!'
          : 'تمثيل من غير كلام',
    });
    _hostDrawNext();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      _secondsLeft--;
      if (_secondsLeft <= 5 && _secondsLeft > 0) AudioService.playTick();
      if (_secondsLeft % 5 == 0 || _secondsLeft <= 5) {
        _emit({'type': 'clock', 'seconds': _secondsLeft});
      } else {
        setState(() {});
      }
      if (_secondsLeft <= 0) {
        _hostEndTurn();
      }
    });
  }

  void _hostDrawNext() {
    if (_deck.isEmpty) {
      _current = '';
      return;
    }
    _current = _deck.removeLast();
    final cluegiver = _teams[_team][_clueIdx[_team] % _teams[_team].length];
    if (cluegiver == widget.playerName && widget.isHost) {
      setState(() => _card = _current);
    } else {
      _emitToPlayer(cluegiver, {'type': 'card', 'word': _current});
    }
  }

  void _hostCorrect() {
    _teamGuessed++;
    _roundScores[_team]++;
    AudioService.playSuccess();
    _emit({
      'type': 'scored',
      'card': _current,
      'teamGuessed': _teamGuessed,
      'seconds': _secondsLeft,
      'scores': List<int>.from(_roundScores),
    });
    if (_deck.isEmpty) {
      _hostEndTurn();
      return;
    }
    _hostDrawNext();
  }

  void _hostPass() {
    if (_current.isNotEmpty) _setAside.add(_current);
    AudioService.playFailure();
    _emit({'type': 'passed', 'card': _current, 'seconds': _secondsLeft});
    if (_deck.isEmpty) {
      _hostEndTurn();
      return;
    }
    _hostDrawNext();
  }

  void _hostEndTurn() {
    _timer?.cancel();
    // Unguessed card and set-aside cards go back into the deck.
    if (_current.isNotEmpty) _deck.add(_current);
    _current = '';
    _deck.addAll(_setAside);
    _setAside.clear();
    _deck.shuffle(_rng);
    _clueIdx[_team] = (_clueIdx[_team] + 1) % _teams[_team].length;

    final deckEmpty = _secondsLeft > 0;
    if (deckEmpty) {
      // Round finished: the same 40 names come back next round.
      _carrySeconds = _secondsLeft;
      _scores[0] += _roundScores[0];
      _scores[1] += _roundScores[1];
      _roundScores[0] = 0;
      _roundScores[1] = 0;
      if (_round >= 3) {
        _emit({'type': 'game_over', 'scores': List<int>.from(_scores)});
        return;
      }
      _emit({
        'type': 'round_end',
        'scores': List<int>.from(_scores),
        'note': 'خلصت الجولة $_round',
      });
      return;
    }

    _team = (_team + 1) % 2;
    _emit({
      'type': 'turn_end',
      'roundScores': List<int>.from(_roundScores),
      'note': 'خلص وقت الفريق',
    });
  }

  void _hostNextTurn() {
    if (!widget.isHost) return;
    _hostStartTurn();
  }

  void _hostNextRound() {
    if (!widget.isHost) return;
    _round++;
    _buildDeck();
    final carry = _carrySeconds;
    _carrySeconds = 0;
    _hostStartTurn(seconds: carry > 0 ? carry : _turnSeconds);
  }

  // ---- Player ----

  void _markCorrect() {
    if (!_isCluegiver) return;
    AudioService.playClick();
    if (widget.isHost) {
      _hostCorrect();
    } else {
      _emitToHost({'type': 'correct'});
    }
  }

  void _pass() {
    if (!_isCluegiver) return;
    AudioService.playClick();
    if (widget.isHost) {
      _hostPass();
    } else {
      _emitToHost({'type': 'pass'});
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: _game,
      title: '⏱ ثلاث جولات (أونلاين)',
      backgroundColor: FunkyColors.cyan,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: switch (_phase) {
          'play' => _buildPlay(),
          'turnEnd' => _buildTurnEnd(),
          'roundEnd' => _buildRoundEnd(),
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
        const Text('⏱️', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'ثلاث جولات',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'فريقين، وكل دور واحد بيشرح والكارت بيوصله لوحده على موبايله. اشرح في الفويس اللي في الغرفة. جولة 1 كلام عادي، جولة 2 كلمة واحدة، جولة 3 تمثيل.',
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

  Widget _buildPlay() {
    final teamName = _team == 0 ? '🐯 التايجرز' : '🦁 الليونز';
    return SingleChildScrollView(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'الجولة $_round من 3',
                style: flatCairo(
                  fontSize: 13,
                  color: FlatColors.ink.withValues(alpha: 0.6),
                ),
              ),
              Text(
                '⏱️ $_secondsLeft',
                style: flatCairo(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: _secondsLeft <= 5 ? FunkyColors.coral : FlatColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$teamName — الشارح: $_cluegiver',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: FlatColors.ink,
            ),
          ),
          if (_note.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              _note,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 13,
                color: FlatColors.ink.withValues(alpha: 0.7),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (_isCluegiver)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
              decoration: BoxDecoration(
                color: FlatColors.tileWhite,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: FunkyColors.cyan),
              ),
              child: Text(
                _card.isEmpty ? '—' : _card,
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink,
                ),
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: FlatColors.tileWhite,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: FlatColors.border),
              ),
              child: Text(
                'الكارت مع $_cluegiver. خمّنوا بسرعة!',
                textAlign: TextAlign.center,
                style: flatCairo(fontSize: 15, color: FlatColors.ink),
              ),
            ),
          const SizedBox(height: 14),
          if (_isCluegiver) ...[
            FunkyButton(
              label: 'صح ✅',
              accent: FlatColors.tilePastels[2],
              icon: Icons.check_rounded,
              onPressed: _markCorrect,
            ),
            const SizedBox(height: 10),
            FunkyButton(
              label: 'تخطي ⏭️',
              accent: FunkyColors.coral,
              icon: Icons.skip_next_rounded,
              onPressed: _pass,
            ),
          ],
          const SizedBox(height: 14),
          Text(
            'الفريق ده خمّن $_teamGuessed كارت في الدور ده',
            style: flatCairo(
              fontSize: 13,
              color: FlatColors.ink.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '🐯 ${_scores[0] + _roundScores[0]}  —  🦁 ${_scores[1] + _roundScores[1]}',
            style: flatCairo(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTurnEnd() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('⏱️', style: TextStyle(fontSize: 60)),
        const SizedBox(height: 10),
        Text(
          _note.isEmpty ? 'خلص الوقت' : _note,
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '🐯 ${_scores[0] + _roundScores[0]}  —  🦁 ${_scores[1] + _roundScores[1]}',
          style: flatCairo(fontSize: 18, color: FlatColors.ink),
        ),
        const SizedBox(height: 20),
        if (widget.isHost)
          FunkyButton(
            label: 'دور الفريق التاني',
            accent: FlatColors.tilePastels[2],
            icon: Icons.skip_next_rounded,
            onPressed: _hostNextTurn,
          )
        else
          Text(
            'مستنيين المضيف',
            style: flatCairo(fontSize: 14, color: FlatColors.ink),
          ),
      ],
    );
  }

  Widget _buildRoundEnd() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🎉', style: TextStyle(fontSize: 60)),
        const SizedBox(height: 10),
        Text(
          _note.isEmpty ? 'خلصت الجولة' : _note,
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '🐯 ${_scores[0]}  —  🦁 ${_scores[1]}',
          style: flatCairo(fontSize: 18, color: FlatColors.ink),
        ),
        const SizedBox(height: 20),
        if (widget.isHost)
          FunkyButton(
            label: 'الجولة الجاية',
            accent: FlatColors.tilePastels[2],
            icon: Icons.skip_next_rounded,
            onPressed: _hostNextRound,
          )
        else
          Text(
            'مستنيين المضيف',
            style: flatCairo(fontSize: 14, color: FlatColors.ink),
          ),
      ],
    );
  }

  Widget _buildOver() {
    final winner = _scores[0] == _scores[1]
        ? 'تعادل!'
        : _scores[0] > _scores[1]
        ? '🐯 التايجرز كسبوا!'
        : '🦁 الليونز كسبوا!';
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🏆', style: TextStyle(fontSize: 70)),
        const SizedBox(height: 10),
        Text(
          winner,
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '🐯 ${_scores[0]}  —  🦁 ${_scores[1]}',
          style: flatCairo(fontSize: 18, color: FlatColors.ink),
        ),
      ],
    );
  }
}
