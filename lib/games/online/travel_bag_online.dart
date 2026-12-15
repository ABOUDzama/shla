import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import '../../services/raw_data_manager.dart';

import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../../services/socket_service.dart';
import '../../theme/flat_theme.dart';
import '../../theme/funky_theme.dart';
import '../../widgets/base_game_scaffold.dart';
import '../offline/bus_complete_game.dart' show BusCompleteGame;

/// شنطة السفر (أونلاين): الشلة بتشوف شنطة فيها حاجات، الشنطة بتتقفل، وكل
/// واحد بيكتب كل اللي فاكره. المضيف هو اللي بيصحح وبيوزع النقاط.
class TravelBagOnline extends StatefulWidget {
  final bool isHost;
  final String roomCode;
  final String? playerName;
  final List<dynamic>? roomPlayers;

  const TravelBagOnline({
    super.key,
    required this.isHost,
    required this.roomCode,
    this.playerName,
    this.roomPlayers,
  });

  @override
  State<TravelBagOnline> createState() => _TravelBagOnlineState();
}

class _TravelBagOnlineState extends State<TravelBagOnline> {
  static const String _game = 'travel_bag';

  /// أشياء الشنطة (محتوى مصري بسيط وسهل التذكر).
  static const List<String> items = [
    'فرشاة سنان',
    'شاحن موبايل',
    'تيشيرت',
    'شبشب',
    'نضارة شمس',
    'كريم شمس',
    'باور بانك',
    'سماعات',
    'مفاتيح',
    'محفظة',
    'مقص أظافر',
    'بونيه',
    'مياه',
    'ساندوتش',
    'كتاب',
    'كاميرا',
    'مناديل',
    'مظلة',
  ];

  /// الباك المختار من صفحة الباكات لو موجود، وإلا القايمة الأصلية.
  static List<String> get itemsForGame {
    final chosen = RawDataManager.chosenPackItems('travel_bag');
    if (chosen == null) return items;
    final out = <String>[];
    for (final it in chosen) {
      final t = (it['item'] ?? it['text'] ?? it['word'] ?? it['name'])
          ?.toString()
          .trim();
      if (t != null && t.isNotEmpty) out.add(t);
    }
    return out.isEmpty ? items : out;
  }

  final Random _rng = Random();
  String _phase = 'lobby'; // lobby, memorize, recall, results
  int _round = 1;
  List<String> _bag = const [];
  int _secondsLeft = 10;
  Timer? _timer;
  bool _sent = false;
  final TextEditingController _ctrl = TextEditingController();
  final Map<String, int> _totals = {};
  final List<Map<String, dynamic>> _scores = []; // host: {name, found}

  @override
  void initState() {
    super.initState();
    SocketService().socket.on('game_move', _onMove);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    SocketService().socket.off('game_move', _onMove);
    super.dispose();
  }

  void _emit(Map<String, dynamic> moveData) {
    moveData['gameName'] = _game;
    // The server relays a move to everyone except its sender, so a host would
    // never see its own state changes. Apply it locally first, exactly the way
    // guests apply it when it arrives.
    if (widget.isHost) {
      _onMove({'moveData': _ownMove(moveData)});
    }
    SocketService().sendGameMove(widget.roomCode, moveData);
  }

  /// A one-level copy of a move, so applying it locally cannot alias the
  /// host's own state: a handler that clears a map or list before refilling it
  /// from the move would otherwise wipe the very data it is reading.
  Map<String, dynamic> _ownMove(Map<String, dynamic> moveData) => {
    for (final e in moveData.entries)
      e.key: e.value is Map
          ? Map<String, dynamic>.from(e.value as Map)
          : e.value is List
          ? List<dynamic>.from(e.value as List)
          : e.value,
  };

  void _onMove(dynamic data) {
    if (!mounted) return;
    final move = (data is Map && data['moveData'] != null)
        ? Map<String, dynamic>.from(data['moveData'])
        : Map<String, dynamic>.from(data as Map);
    if (move['gameName'] != _game) return;

    switch (move['type']) {
      case 'memorize':
        _bag =
            (move['bag'] as List?)?.map((e) => e.toString()).toList() ??
            const [];
        _secondsLeft = (move['seconds'] as num?)?.toInt() ?? 10;
        _sent = false;
        _ctrl.clear();
        _scores.clear();
        AudioService.playSuccess();
        setState(() => _phase = 'memorize');
        _startCountdown();
        break;
      case 'recall':
        _timer?.cancel();
        setState(() => _phase = 'recall');
        break;
      case 'answer':
        if (!widget.isHost) return;
        final name = move['playerName']?.toString() ?? 'لاعب';
        _hostAnswers[name] = move['text']?.toString() ?? '';
        setState(() {});
        break;
      case 'round_end':
        _scores
          ..clear()
          ..addAll(
            ((move['scores'] as List?) ?? const []).map(
              (e) => {
                'name': (e as Map)['name']?.toString() ?? '',
                'found': (e['found'] as num?)?.toInt() ?? 0,
              },
            ),
          );
        if (move['totals'] is Map) {
          _totals
            ..clear()
            ..addAll(
              (move['totals'] as Map).map(
                (k, v) => MapEntry(k.toString(), (v as num).toInt()),
              ),
            );
        }
        HapticService.success();
        setState(() => _phase = 'results');
        break;
    }
  }

  void _startCountdown() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _secondsLeft -= 1);
      if (_secondsLeft <= 0) {
        t.cancel();
        setState(() => _phase = 'recall');
        if (widget.isHost) _emit({'type': 'recall'});
      }
    });
  }

  // ---- Host ----

  void _hostStart() {
    if (!widget.isHost) return;
    final pool = List<String>.from(itemsForGame)..shuffle(_rng);
    final bag = pool.take(8).toList();
    _bag = bag;
    _emit({'type': 'memorize', 'bag': bag, 'seconds': 10, 'round': _round});
  }

  void _hostScore(Map<String, String> answers) {
    final scored = <Map<String, dynamic>>[];
    answers.forEach((name, text) {
      final normalized = BusCompleteGame.normalizeForCompare(text);
      var found = 0;
      for (final item in _bag) {
        if (normalized.contains(BusCompleteGame.normalizeForCompare(item))) {
          found += 1;
        }
      }
      scored.add({'name': name, 'found': found});
      _totals[name] = (_totals[name] ?? 0) + found;
    });
    scored.sort((a, b) => (b['found'] as int).compareTo(a['found'] as int));
    _emit({'type': 'round_end', 'scores': scored, 'totals': _totals});
  }

  final Map<String, String> _hostAnswers = {};

  // ---- Player ----

  void _submit() {
    if (_sent) return;
    AudioService.playClick();
    setState(() => _sent = true);
    final text = _ctrl.text.trim();
    _emit({
      'type': 'answer',
      'playerName': widget.playerName ?? 'لاعب',
      'text': text,
    });
  }

  @override
  Widget build(BuildContext context) {
    return BaseGameScaffold(
      isHost: widget.isHost,
      gameName: _game,
      title: 'شنطة السفر (أونلاين)',
      backgroundColor: FunkyColors.orange,
      roomCode: widget.roomCode,
      myId: SocketService().socket.id,
      playerName: widget.playerName,
      light: true,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: switch (_phase) {
          'memorize' => _buildMemorize(),
          'recall' => _buildRecall(),
          'results' => _buildResults(),
          _ => _buildLobby(),
        },
      ),
    );
  }

  Widget _buildLobby() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🧳', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 14),
        Text(
          'شنطة السفر',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'شوفوا شنطة فيها 8 حاجات، وبعد 10 ثواني الشنطة بتتقفل. اكتبوا كل اللي فاكروه — كل حاجة صح بنقطة.',
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 14,
            color: FlatColors.ink.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: 22),
        if (widget.isHost)
          FunkyButton(
            label: 'افتح الشنطة',
            accent: FlatColors.tilePastels[2],
            icon: Icons.play_arrow_rounded,
            onPressed: _hostStart,
          )
        else
          Text(
            'مستنيين المضيف',
            style: flatCairo(fontSize: 15, color: FlatColors.ink),
          ),
      ],
    );
  }

  Widget _buildMemorize() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'فاضل $_secondsLeft ثانية',
          style: flatCairo(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: FunkyColors.coral,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final i in _bag)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: FlatColors.tileWhite,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: FlatColors.border),
                ),
                child: Text(
                  i,
                  style: flatCairo(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: FlatColors.ink,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildRecall() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'الشنطة اتقفلت 🧳',
          style: flatCairo(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'اكتب كل اللي فاكره، افصل بينهم بفاصلة',
          style: flatCairo(fontSize: 13, color: FlatColors.ink),
        ),
        const SizedBox(height: 12),
        if (!_sent)
          TextField(
            controller: _ctrl,
            maxLines: 3,
            textAlign: TextAlign.right,
            textDirection: TextDirection.rtl,
            style: flatCairo(fontSize: 15, color: FlatColors.ink),
            decoration: InputDecoration(
              hintText: 'فرشاة سنان، شاحن، ...',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        const SizedBox(height: 10),
        if (!_sent)
          FunkyButton(
            label: 'ابعت',
            accent: FlatColors.tilePastels[2],
            icon: Icons.send_rounded,
            onPressed: _submit,
          )
        else
          Text('وصلت ✅', style: flatCairo(fontSize: 15, color: FlatColors.ink)),
        if (widget.isHost) ...[
          const SizedBox(height: 16),
          TextButton(
            onPressed: () {
              // Host scores whatever answers arrived so far.
              _hostAnswers[widget.playerName ?? 'لاعب'] = _ctrl.text;
              _hostScore(_hostAnswers);
            },
            child: Text(
              'احسب النتيجة',
              style: flatCairo(fontSize: 13, color: FlatColors.ink),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildResults() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🧳', style: TextStyle(fontSize: 56)),
        const SizedBox(height: 10),
        Text(
          'الشنطة كانت:',
          style: flatCairo(fontSize: 15, color: FlatColors.ink),
        ),
        const SizedBox(height: 8),
        Text(
          _bag.join(' · '),
          textAlign: TextAlign.center,
          style: flatCairo(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 16),
        for (final s in _scores)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              '${s['name']}: ${s['found']} صح',
              style: flatCairo(fontSize: 15, color: FlatColors.ink),
            ),
          ),
        const SizedBox(height: 18),
        if (widget.isHost)
          FunkyButton(
            label: 'شنطة جديدة',
            accent: FlatColors.tilePastels[2],
            icon: Icons.refresh_rounded,
            onPressed: () {
              setState(() => _round += 1);
              _hostStart();
            },
          ),
      ],
    );
  }
}
