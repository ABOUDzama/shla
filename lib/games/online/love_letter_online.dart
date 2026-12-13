import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/love_letter_logic.dart';

/// رسالة حب (أونلاين): نفس محرك القواعد بتاع الأوفلاين (LoveLetterEngine)
/// بالحرف. كل لاعب بيشوف كارته هو بس — الكروت بتروح لكل لاعب لوحده بـ `__to`،
/// والغرفة بتشوف المكشوف (الرمي، الرموز، اللي خرج، والسجل).
class LoveLetterOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const LoveLetterOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<LoveLetterOnline> createState() => _LoveLetterOnlineState();
}

class _LoveLetterOnlineState extends State<LoveLetterOnline> {
  static const String _game = 'love_letter';

  String _phase = 'lobby'; // lobby, play, roundEnd, over
  int _round = 1;
  String _turn = '';
  String _banner = '';
  String _logLine = '';
  String _roundWinner = '';
  String _gameWinner = '';
  List<int> _myHand = [];
  String? _peekName;
  int? _peekCard;
  List<Map<String, dynamic>> _table = [];
  int _tokensToWin = 4;

  // Selection state for the current action.
  int? _pickedCard;
  String? _pickedTarget;
  int? _pickedGuess;

  final LoveLetterEngine _engine = LoveLetterEngine();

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
      case 'state':
        _round = (move['round'] as num?)?.toInt() ?? 1;
        _turn = move['turn']?.toString() ?? '';
        _banner = move['banner']?.toString() ?? '';
        _logLine = move['log']?.toString() ?? '';
        _tokensToWin = (move['tokensToWin'] as num?)?.toInt() ?? 4;
        _table =
            (move['table'] as List?)
                ?.map((e) => Map<String, dynamic>.from(e as Map))
                .toList() ??
            const [];
        _roundWinner = move['roundWinner']?.toString() ?? '';
        _gameWinner = move['gameWinner']?.toString() ?? '';
        _pickedCard = null;
        _pickedTarget = null;
        _pickedGuess = null;
        AudioService.playClick();
        if (move['gameOver'] == true) {
          setState(() => _phase = 'over');
        } else if (move['roundOver'] == true) {
          setState(() => _phase = 'roundEnd');
        } else {
          setState(() => _phase = 'play');
        }
        break;
      case 'hand':
        _myHand =
            (move['cards'] as List?)?.map((e) => (e as num).toInt()).toList() ??
            const [];
        setState(() {});
        break;
      case 'peek':
        _peekName = move['player']?.toString();
        _peekCard = (move['card'] as num?)?.toInt();
        HapticService.success();
        setState(() {});
        break;
      case 'play':
        if (!widget.isHost) return;
        _hostPlay(
          move['card'] as num?,
          move['target']?.toString(),
          move['guess'] as num?,
        );
        break;
      case 'next_round':
        if (!widget.isHost) return;
        _hostNextRound();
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

  // ---- Host ----

  void _hostStart() {
    if (!widget.isHost) return;
    _engine.startGame(_allNames());
    _hostDrawAndPublish();
  }

  void _hostDrawAndPublish() {
    _engine.draw();
    _hostPublish();
  }

  void _hostPublish() {
    final table = [
      for (final p in _engine.players)
        {
          'name': p.name,
          'out': p.out,
          'shielded': p.shielded,
          'tokens': p.tokens,
          'discard': [for (final c in p.discard) c.value],
          'discardTotal': p.discardTotal,
        },
    ];
    _emit({
      'type': 'state',
      'round': _engine.roundNumber,
      'turn': _engine.current?.name ?? '',
      'banner': _engine.banner ?? '',
      'log': _engine.log.isEmpty ? '' : _engine.log.last,
      'table': table,
      'tokensToWin': _engine.tokensToWin,
      'roundOver': _engine.roundOver,
      'gameOver': _engine.gameOver,
      'roundWinner': _engine.roundWinner ?? '',
      'gameWinner': _engine.gameWinner ?? '',
    });

    // Private hands, one player at a time.
    for (final p in _engine.players) {
      final cards = [for (final c in p.hand) c.value];
      if (p.name == widget.playerName && widget.isHost) {
        setState(() => _myHand = cards);
      } else {
        _emitToPlayer(p.name, {'type': 'hand', 'cards': cards});
      }
    }

    // Priest peek goes to the player who played it, only.
    final peeker = _engine.peekOwner;
    final peeked = _engine.peekPlayer;
    final card = _engine.peekCard;
    if (peeker != null && peeked != null && card != null) {
      if (peeker == widget.playerName && widget.isHost) {
        setState(() {
          _peekName = peeked;
          _peekCard = card.value;
        });
      } else {
        _emitToPlayer(peeker, {
          'type': 'peek',
          'player': peeked,
          'card': card.value,
        });
      }
    }
  }

  void _hostPlay(num? cardValue, String? targetName, num? guessValue) {
    final card = cardValue == null ? null : LlCard.byValue(cardValue.toInt());
    if (card == null) return;
    LlPlayer? target;
    if (targetName != null) {
      for (final p in _engine.players) {
        if (p.name == targetName) target = p;
      }
    }
    final guess = guessValue == null
        ? null
        : LlCard.byValue(guessValue.toInt());
    final ok = _engine.play(card, target: target, guess: guess);
    if (!ok) return;
    _engine.draw();
    _hostPublish();
  }

  void _hostNextRound() {
    _engine.nextRound();
    _hostDrawAndPublish();
  }

  // ---- Player ----

  bool get _myTurn => _phase == 'play' && _turn == (widget.playerName ?? '');

  List<int> get _playable {
    if (!_myTurn || _myHand.length < 2) return const [];
    // The Countess must go whenever she is held with the King or the Prince.
    if (_myHand.contains(7) && (_myHand.contains(6) || _myHand.contains(5))) {
      return const [7];
    }
    return List<int>.from(_myHand);
  }

  List<String> _targetsFor(int value) {
    final card = LlCard.byValue(value);
    if (card == null) return const [];
    final me = widget.playerName ?? '';
    switch (card) {
      case LlCard.guard:
      case LlCard.priest:
      case LlCard.baron:
      case LlCard.king:
        return [
          for (final p in _table)
            if (p['name'] != me && p['out'] != true && p['shielded'] != true)
              p['name'].toString(),
        ];
      case LlCard.prince:
        return [
          for (final p in _table)
            if (p['out'] != true && (p['name'] == me || p['shielded'] != true))
              p['name'].toString(),
        ];
      default:
        return const [];
    }
  }

  void _submit() {
    if (!_myTurn || _pickedCard == null) return;
    final targets = _targetsFor(_pickedCard!);
    if (targets.isNotEmpty && _pickedTarget == null) return;
    if (_pickedCard == 1 && _pickedGuess == null) return;
    AudioService.playClick();
    final payload = <String, dynamic>{
      'type': 'play',
      'card': _pickedCard,
      'target': _pickedTarget,
      'guess': _pickedGuess,
    };
    if (widget.isHost) {
      _hostPlay(_pickedCard, _pickedTarget, _pickedGuess);
    } else {
      _emitToHost(payload);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: _game,
      title: 'رسالة حب (أونلاين)',
      backgroundColor: FunkyColors.pink,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: switch (_phase) {
          'play' => _buildPlay(),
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
        const Text('💌', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'رسالة حب',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'نفس قواعد الأوفلاين بالحرف. كل واحد بيشوف كارته هو بس على موبايله، والباقي بيشوف المكشوف: الرمي والرموز واللي خرج.',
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
    return SingleChildScrollView(
      child: Column(
        children: [
          Text(
            'الجولة $_round — الدور على $_turn',
            textAlign: TextAlign.center,
            style: flatCairo(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: FlatColors.ink,
            ),
          ),
          if (_banner.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              _banner,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 13,
                color: FlatColors.ink.withValues(alpha: 0.75),
              ),
            ),
          ],
          if (_peekName != null && _peekCard != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: FlatColors.tileWhite,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: FunkyColors.violet),
              ),
              child: Text(
                'سر الكاهن: $_peekName معاه ${LlCard.byValue(_peekCard!)?.label ?? ''}',
                textAlign: TextAlign.center,
                style: flatCairo(fontSize: 13, color: FlatColors.ink),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final p in _table)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: FlatColors.tileWhite,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: p['out'] == true
                          ? FlatColors.border
                          : FunkyColors.pink,
                    ),
                  ),
                  child: Text(
                    '${p['name']} ${p['out'] == true ? '💀' : '❤️' * (p['tokens'] as num).toInt()}'
                    '${p['shielded'] == true ? ' 🛡️' : ''}',
                    style: flatCairo(fontSize: 12, color: FlatColors.ink),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (_myHand.isEmpty)
            Text(
              'مستني كارته..',
              style: flatCairo(fontSize: 14, color: FlatColors.ink),
            )
          else ...[
            Text(
              _myTurn ? 'كارتك: اختار كارت' : 'كارتك (مستني دورك)',
              style: flatCairo(
                fontSize: 13,
                color: FlatColors.ink.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 8),
            for (final v in _myHand)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FunkyButton(
                    label:
                        '${LlCard.byValue(v)?.value} — ${LlCard.byValue(v)?.label}',
                    accent: _pickedCard == v
                        ? FunkyColors.coral
                        : FlatColors.tilePastels[2],
                    onPressed: _myTurn && _playable.contains(v)
                        ? () => setState(() {
                            _pickedCard = v;
                            _pickedTarget = null;
                            _pickedGuess = null;
                          })
                        : null,
                  ),
                ),
              ),
            if (_myTurn && _pickedCard != null) ...[
              if (_targetsFor(_pickedCard!).isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'اختار لاعب',
                  style: flatCairo(fontSize: 13, color: FlatColors.ink),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final n in _targetsFor(_pickedCard!))
                      GestureDetector(
                        onTap: () => setState(() => _pickedTarget = n),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _pickedTarget == n
                                ? FunkyColors.coral
                                : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: FlatColors.border),
                          ),
                          child: Text(
                            n,
                            style: flatCairo(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _pickedTarget == n
                                  ? Colors.white
                                  : FlatColors.ink,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (_pickedCard == 1) ...[
                const SizedBox(height: 8),
                Text(
                  'خمّن كارته',
                  style: flatCairo(fontSize: 13, color: FlatColors.ink),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    for (var v = 2; v <= 8; v++)
                      GestureDetector(
                        onTap: () => setState(() => _pickedGuess = v),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _pickedGuess == v
                                ? FunkyColors.coral
                                : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: FlatColors.border),
                          ),
                          child: Text(
                            LlCard.byValue(v)?.label ?? '',
                            style: flatCairo(
                              fontSize: 12,
                              color: _pickedGuess == v
                                  ? Colors.white
                                  : FlatColors.ink,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              FunkyButton(
                label: 'العب الكارت',
                accent: FlatColors.tilePastels[2],
                icon: Icons.play_arrow_rounded,
                onPressed: _submit,
              ),
            ],
          ],
          if (_logLine.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              _logLine,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 12,
                color: FlatColors.ink.withValues(alpha: 0.6),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRoundEnd() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('💌', style: TextStyle(fontSize: 60)),
        const SizedBox(height: 10),
        Text(
          _roundWinner.isEmpty ? 'الجولة خلصت' : '$_roundWinner خد رمز الجولة',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        for (final p in _table)
          Text(
            '${p['name']}: ${p['tokens']} من $_tokensToWin',
            style: flatCairo(fontSize: 15, color: FlatColors.ink),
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
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🏆', style: TextStyle(fontSize: 70)),
        const SizedBox(height: 10),
        Text(
          _gameWinner.isEmpty ? 'خلصنا!' : '$_gameWinner كسب قلب الشلة!',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 14),
        for (final p in _table)
          Text(
            '${p['name']}: ${p['tokens']}',
            style: flatCairo(fontSize: 15, color: FlatColors.ink),
          ),
      ],
    );
  }
}
