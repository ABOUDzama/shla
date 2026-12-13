import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';

/// صح ولا غلط؟ (أونلاين): مسألة حسابية بتظهر للكل، واللي بيدوس الأول بياخد
/// النقطة لو المسألة صح، وبيخسر نقطة لو المسألة غلط. 10 مسائل، وأول واحد
/// يوصل 7 يكسب. كل الضغطات بتروح للمضيف بـ `__to` وهو اللي بيحكم بالأول.
class ReactorQuizOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const ReactorQuizOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<ReactorQuizOnline> createState() => _ReactorQuizOnlineState();
}

class _ReactorQuizOnlineState extends State<ReactorQuizOnline> {
  static const String _game = 'reactor_quiz';
  static const int _totalPrompts = 10;
  static const int _toWin = 7;

  final Random _rng = Random();

  String _phase = 'lobby'; // lobby, play, over
  String _prompt = '';
  int _index = 0;
  String _message = '';
  bool _locked = false;
  bool _tapped = false;
  final Map<String, int> _scores = {};

  // Host-only.
  bool _hostPromptTrue = false;
  Timer? _advance;

  @override
  void initState() {
    super.initState();
    SocketService().socket.on('game_move', _onMove);
  }

  @override
  void dispose() {
    _advance?.cancel();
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
      case 'prompt':
        _prompt = move['text']?.toString() ?? '';
        _index = (move['index'] as num?)?.toInt() ?? _index;
        _locked = false;
        _tapped = false;
        _message = 'صح ولا غلط؟ دوس بسرعة لو صح!';
        if (move['scores'] is Map) {
          _scores
            ..clear()
            ..addAll(
              (move['scores'] as Map).map(
                (k, v) => MapEntry(k.toString(), (v as num).toInt()),
              ),
            );
        }
        AudioService.playClick();
        setState(() => _phase = 'play');
        break;
      case 'tap':
        if (!widget.isHost) return;
        _hostTap(move['playerName']?.toString() ?? '');
        break;
      case 'result':
        _locked = true;
        _message = move['message']?.toString() ?? '';
        if (move['scores'] is Map) {
          _scores
            ..clear()
            ..addAll(
              (move['scores'] as Map).map(
                (k, v) => MapEntry(k.toString(), (v as num).toInt()),
              ),
            );
        }
        if (move['correct'] == true) {
          AudioService.playSuccess();
        } else {
          HapticService.success();
        }
        setState(() {});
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
        _message = move['message']?.toString() ?? '';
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
    if (names.isEmpty) names.addAll(['لاعب 1', 'لاعب 2']);
    return names;
  }

  String _ar(int n) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return n
        .toString()
        .split('')
        .map((c) => int.tryParse(c) == null ? c : digits[int.parse(c)])
        .join();
  }

  (String, bool) _generate() {
    final kind = _rng.nextInt(4);
    int a, b, correct;
    String op;
    if (kind == 0) {
      a = 2 + _rng.nextInt(8);
      b = 2 + _rng.nextInt(8);
      correct = a + b;
      op = '+';
    } else if (kind == 1) {
      a = 4 + _rng.nextInt(9);
      b = 1 + _rng.nextInt(a - 1);
      correct = a - b;
      op = '−';
    } else if (kind == 2) {
      a = 2 + _rng.nextInt(6);
      b = 2 + _rng.nextInt(6);
      correct = a * b;
      op = '×';
    } else {
      b = 2 + _rng.nextInt(5);
      correct = 2 + _rng.nextInt(6);
      a = b * correct;
      op = '÷';
    }
    final showTrue = _rng.nextDouble() < 0.6;
    final shown = showTrue ? correct : correct + (_rng.nextBool() ? 1 : 2);
    // Western digits, laid out LTR: a math equation must read left to right.
    return ('$a $op $b = $shown', showTrue);
  }

  // ---- Host ----

  void _hostStart() {
    if (!widget.isHost) return;
    _scores
      ..clear()
      ..addAll({for (final n in _allNames()) n: 0});
    _index = 0;
    _hostNextPrompt();
  }

  void _hostNextPrompt() {
    if (!widget.isHost) return;
    _advance?.cancel();
    if (_index >= _totalPrompts) {
      _hostFinish();
      return;
    }
    final gen = _generate();
    _hostPromptTrue = gen.$2;
    _index++;
    _emit({
      'type': 'prompt',
      'text': gen.$1,
      'index': _index,
      'scores': Map<String, int>.from(_scores),
    });
    // Nobody tapped in time: show the answer, then move on.
    _advance = Timer(const Duration(seconds: 4), () {
      if (!mounted || _locked) return;
      _emit({
        'type': 'result',
        'message': 'محدش داس! المسألة كانت ${_hostPromptTrue ? 'صح' : 'غلط'}',
        'correct': false,
        'scores': Map<String, int>.from(_scores),
      });
      _advance = Timer(const Duration(milliseconds: 1400), () {
        if (mounted) _hostNextPrompt();
      });
    });
  }

  void _hostTap(String name) {
    if (!widget.isHost || _locked || name.isEmpty) return;
    _locked = true;
    _advance?.cancel();
    if (_hostPromptTrue) {
      _scores[name] = (_scores[name] ?? 0) + 1;
      _emit({
        'type': 'result',
        'message': '$name داس صح! ✅ +١',
        'correct': true,
        'scores': Map<String, int>.from(_scores),
      });
      if ((_scores[name] ?? 0) >= _toWin) {
        _hostFinish(winner: name);
        return;
      }
    } else {
      _scores[name] = max(0, (_scores[name] ?? 0) - 1);
      _emit({
        'type': 'result',
        'message': '$name داس غلط! ❌ المسألة كانت غلط −١',
        'correct': false,
        'scores': Map<String, int>.from(_scores),
      });
    }
    _advance = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) _hostNextPrompt();
    });
  }

  void _hostFinish({String? winner}) {
    _advance?.cancel();
    var who = winner;
    if (who == null) {
      var best = 0;
      for (final e in _scores.entries) {
        if (e.value > best) {
          best = e.value;
          who = e.key;
        }
      }
    }
    _emit({
      'type': 'game_over',
      'scores': Map<String, int>.from(_scores),
      'message': who == null ? 'خلصنا من غير نقاط!' : '$who كسب!',
    });
  }

  // ---- Player ----

  void _tap() {
    if (_phase != 'play' || _locked || _tapped) return;
    AudioService.playClick();
    setState(() => _tapped = true);
    if (widget.isHost) {
      _hostTap(widget.playerName ?? 'لاعب');
    } else {
      _emitToHost({'type': 'tap', 'playerName': widget.playerName ?? 'لاعب'});
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: _game,
      title: 'صح ولا غلط؟ (أونلاين)',
      backgroundColor: FunkyColors.lime,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: switch (_phase) {
          'play' => _buildPlay(),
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
        const Text('⚡', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'صح ولا غلط؟',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'مسألة بتيجي على الشاشة. لو المسألة صح دوس بسرعة قبل الكل، ولو غلط متدوسش. اللي بيدوس الأول بياخد النقطة، ولو المسألة غلط بيخسر نقطة.',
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
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'مسألة ${_ar(_index)} من ${_ar(_totalPrompts)}',
          style: flatCairo(
            fontSize: 13,
            color: FlatColors.ink.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: FlatColors.border),
          ),
          child: Text(
            _prompt,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: flatCairo(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _message,
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 18),
        if (!_locked && !_tapped)
          FunkyButton(
            label: 'دوس! ⚡',
            accent: FunkyColors.coral,
            icon: Icons.bolt_rounded,
            onPressed: _tap,
          )
        else
          Text(
            _tapped ? 'دست.. استنى النتيجة' : 'استنى المسألة الجاية',
            style: flatCairo(
              fontSize: 13,
              color: FlatColors.ink.withValues(alpha: 0.7),
            ),
          ),
        const SizedBox(height: 18),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 6,
          children: [
            for (final e
                in (_scores.entries.toList()
                  ..sort((a, b) => b.value.compareTo(a.value))))
              Text(
                '${e.key}: ${_ar(e.value)}',
                style: flatCairo(fontSize: 14, color: FlatColors.ink),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildOver() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🏆', style: TextStyle(fontSize: 70)),
        const SizedBox(height: 10),
        Text(
          _message,
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 14),
        for (final e
            in (_scores.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value))))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              '${e.key}: ${_ar(e.value)}',
              style: flatCairo(fontSize: 15, color: FlatColors.ink),
            ),
          ),
      ],
    );
  }
}
