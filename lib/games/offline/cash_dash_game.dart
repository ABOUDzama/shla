import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter_animate/flutter_animate.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../widgets/victory_friends.dart';
import '../../services/player_names.dart';
import '../../services/results_service.dart';
import '../../services/arcade_juice.dart';
import '../../widgets/game_intro_widget.dart';
import '../../theme/flat_theme.dart';

String _arNum(int n) {
  const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return n
      .toString()
      .split('')
      .map((c) => int.tryParse(c) != null ? d[int.parse(c)] : c)
      .join();
}

class _CashItem {
  int id;
  int value; // 1 coin, 3 banknote
  double x; // 0..1 across the centre
  double y; // 0..1 down the centre
  double dx;
  double dy;
  int ageTicks;
  _CashItem(this.id, this.value, this.x, this.y, this.dx, this.dy)
    : ageTicks = 0;
}

class CashDashGame extends StatefulWidget {
  const CashDashGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<CashDashGame> createState() => _CashDashGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _CashDashGameState extends State<CashDashGame> {
  bool _showIntro = true;
  bool _entranceFaded = false;
  _Phase _phase = _Phase.pickPlayers;
  late final Random _random = widget.randomSeed != null
      ? Random(widget.randomSeed!)
      : Random();
  final List<Timer> _timers = [];

  static const List<Color> _playerColors = [
    Color(0xFFFF8A5C),
    Color(0xFF4D8DFF),
    Color(0xFF35C99E),
    Color(0xFFFF6FA5),
  ];
  static const int _matchSeconds = 60;
  static const int _toWin = 15;
  static const int _maxAgeTicks = 80; // ~4s at 50ms

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<int> _scores = [0, 0, 0, 0];
  int _bestScore = 0;
  int _secondsLeft = _matchSeconds;
  bool _running = false;
  List<_CashItem> _items = [];
  int _nextItemId = 1;
  Size _centreSize = Size.zero;
  final Map<int, int> _dragging = {}; // pointer id -> item id
  final Map<int, GlobalKey> _safeKeys = {
    for (var i = 0; i < 4; i++) i: GlobalKey(),
  };
  List<int> _winners = [];
  String _roundId = '';
  Timer? _clockTimer;
  Timer? _moveTimer;
  Timer? _spawnTimer;
  Timer? _botTimer;

  void _cancelTimers() {
    _clockTimer?.cancel();
    _clockTimer = null;
    _moveTimer?.cancel();
    _moveTimer = null;
    _spawnTimer?.cancel();
    _spawnTimer = null;
    _botTimer?.cancel();
    _botTimer = null;
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  @override
  void dispose() {
    _cancelTimers();
    super.dispose();
  }

  void _startMatch(int humans, bool withBots) {
    ArcadeJuice.tap();
    _roundId = ResultsService.newRoundId();
    _cancelTimers();
    _humans = humans;
    _practice = humans == 1 && !withBots;
    _seats = _practice ? 1 : (withBots ? 4 : humans);
    _botSeats
      ..clear()
      ..addAll([for (var i = humans; i < _seats && withBots; i++) i]);
    setState(() {
      _scores = List<int>.filled(4, 0);
      _bestScore = 0;
      _secondsLeft = _matchSeconds;
      _running = true;
      _items = [];
      _dragging.clear();
      _winners = [];
      _phase = _Phase.playing;
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 5 && _secondsLeft > 0) ArcadeJuice.tick();
      if (_secondsLeft <= 0) _endByTime();
    });
    _moveTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() {
        for (final item in _items) {
          if (_dragging.containsValue(item.id)) continue;
          item.x += item.dx;
          item.y += item.dy;
          if (item.x < 0.05 || item.x > 0.95) item.dx = -item.dx;
          if (item.y < 0.08 || item.y > 0.92) item.dy = -item.dy;
          item.ageTicks++;
        }
        _items.removeWhere((i) => i.ageTicks > _maxAgeTicks);
      });
    });
    _spawnTimer = Timer.periodic(const Duration(milliseconds: 900), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      if (_items.length >= 5) return;
      setState(() {
        _items.add(
          _CashItem(
            _nextItemId++,
            _random.nextDouble() < 0.7 ? 1 : 3,
            0.2 + _random.nextDouble() * 0.6,
            0.2 + _random.nextDouble() * 0.6,
            (_random.nextDouble() - 0.5) * 0.012,
            (_random.nextDouble() - 0.5) * 0.012,
          ),
        );
      });
    });
    if (_botSeats.isNotEmpty) {
      _botTimer = Timer.periodic(const Duration(milliseconds: 900), (_) {
        if (!mounted || _phase != _Phase.playing || !_running) return;
        for (final b in _botSeats) {
          if (_items.isEmpty) break;
          if (_random.nextDouble() < 0.5) {
            final item = _items[_random.nextInt(_items.length)];
            _collect(b, item);
          }
        }
      });
    }
  }

  void _collect(int player, _CashItem item) {
    if (_phase != _Phase.playing || !_running) return;
    if (!_items.contains(item)) return;
    setState(() {
      _items.remove(item);
      _scores[player] += item.value;
      _bestScore = max(_bestScore, _scores[player]);
    });
    ArcadeJuice.score();
    if (!_practice && _scores[player] >= _toWin) {
      _finish([player]);
    }
  }

  int? _dropTargetPlayer(Offset globalPosition) {
    for (var p = 0; p < _seats; p++) {
      final ctx = _safeKeys[p]?.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final topLeft = box.localToGlobal(Offset.zero);
      if ((topLeft & box.size).contains(globalPosition)) return p;
    }
    return null;
  }

  void _onPointerDown(PointerDownEvent e) {
    if (_phase != _Phase.playing || !_running) return;
    if (_centreSize == Size.zero) return;
    _CashItem? hit;
    var bestDist = 42.0;
    for (final item in _items) {
      final cx = item.x * _centreSize.width;
      final cy = item.y * _centreSize.height;
      final dist = (Offset(cx, cy) - e.localPosition).distance;
      if (dist < bestDist) {
        bestDist = dist;
        hit = item;
      }
    }
    if (hit != null) _dragging[e.pointer] = hit.id;
  }

  void _onPointerMove(PointerMoveEvent e) {
    final id = _dragging[e.pointer];
    if (id == null) return;
    if (_phase != _Phase.playing || !_running) return;
    if (_centreSize == Size.zero) return;
    final idx = _items.indexWhere((i) => i.id == id);
    if (idx < 0) return;
    setState(() {
      _items[idx].x = (e.localPosition.dx / _centreSize.width).clamp(
        0.05,
        0.95,
      );
      _items[idx].y = (e.localPosition.dy / _centreSize.height).clamp(
        0.05,
        0.95,
      );
    });
  }

  void _onPointerUp(PointerUpEvent e) {
    final id = _dragging.remove(e.pointer);
    if (id == null) return;
    final idx = _items.indexWhere((i) => i.id == id);
    if (idx < 0) return;
    final player = _dropTargetPlayer(e.position);
    if (player != null && !_botSeats.contains(player)) {
      _collect(player, _items[idx]);
    }
  }

  void _endByTime() {
    _running = false;
    _cancelTimers();
    final best = [for (var i = 0; i < _seats; i++) _scores[i]].reduce(max);
    if (_practice || best == 0) {
      _finish([]);
      return;
    }
    _finish([
      for (var i = 0; i < _seats; i++)
        if (_scores[i] == best) i,
    ]);
  }

  void _finish(List<int> winners) {
    if (_phase == _Phase.over) return;
    _cancelTimers();
    setState(() {
      _winners = winners;
      _phase = _Phase.over;
    });
    if (_practice) {
      ArcadeJuice.win();
    } else if (winners.any((w) => !_botSeats.contains(w))) {
      ArcadeJuice.win();
    } else {
      ArcadeJuice.lose();
    }
  }

  TextStyle _t(double size, {Color? color, FontWeight w = FontWeight.w800}) =>
      flatCairo(
        fontSize: size,
        fontWeight: w,
        color: color ?? FlatColors.ink,
      ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']);

  Widget _bigChoice(String label, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: SizedBox(
      width: 220,
      child: FilledButton(
        onPressed: onTap,
        child: Text(label, style: _t(18, color: Colors.white)),
      ),
    ),
  );

  Widget _buildPicker() => Center(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('كام لاعب؟', style: _t(26)),
          const SizedBox(height: 20),
          _bigChoice('لاعب واحد', () {
            _humans = 1;
            setState(() => _phase = _Phase.pickBots);
          }),
          for (final n in [2, 3, 4])
            _bigChoice('${_arNum(n)} لاعبين', () {
              _humans = n;
              if (n == 4) {
                _startMatch(4, false);
              } else {
                setState(() => _phase = _Phase.pickBots);
              }
            }),
        ],
      ),
    ),
  );

  Widget _buildBots() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('نضيف بوتات؟', style: _t(26)),
        const SizedBox(height: 8),
        Text(
          _humans == 1
              ? 'من غير بوتات هتتدرب لوحدك وتشوف أعلى مبلغ'
              : 'البوتات بتكمّل لحد ٤ لاعبين',
          style: _t(14, w: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
        _bigChoice('لا', () => _startMatch(_humans, false)),
      ],
    ),
  );

  Widget _buildSafe(int player) {
    final isTop = _seats == 2 ? player == 1 : _seats > 2 && player < 2;
    final label = _botSeats.contains(player)
        ? 'بوت ${_arNum(player + 1)}'
        : PlayerNames.name(player);
    final color = _playerColors[player];
    final onZone = FlatDecor.textOn(color);
    final content = Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'خزنة $label 💰',
            style: flatCairo(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: onZone,
            ),
          ),
          Text(
            _arNum(_scores[player]),
            style: flatCairo(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: onZone,
            ),
          ),
        ],
      ),
    );
    return Expanded(
      child: Container(
        key: _safeKeys[player],
        margin: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color, width: 2),
        ),
        child: isTop ? Transform.rotate(angle: pi, child: content) : content,
      ),
    );
  }

  Widget _buildCentre() {
    return LayoutBuilder(
      builder: (context, constraints) {
        _centreSize = Size(constraints.maxWidth, constraints.maxHeight);
        return Listener(
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerUp,
          onPointerCancel: (e) => _dragging.remove(e.pointer),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            decoration: FlatDecor.card(radius: 24),
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (final item in _items)
                  Positioned(
                    left: item.x * _centreSize.width - 26,
                    top: item.y * _centreSize.height - 26,
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: item.value == 3
                            ? const Color(0xFF35C99E)
                            : const Color(0xFFFFC233),
                        shape: BoxShape.circle,
                        border: Border.all(color: FlatColors.ink, width: 2),
                      ),
                      child: Center(
                        child: Text(
                          item.value == 3 ? '💵' : '🪙',
                          style: const TextStyle(fontSize: 26).copyWith(
                            fontFamilyFallback: const ['Noto Color Emoji'],
                          ),
                        ),
                      ),
                    ),
                  ),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8,
                  child: Center(
                    child: Text(
                      'اسحب الفلوس لخزنتك قبل ما تختفي! العملة = ١ والورقة = ٣',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildArena() {
    final safes = List.generate(_seats, _buildSafe);
    return Column(
      children: [
        Text(
          _practice
              ? 'اجمع أكبر مبلغ تقدر عليه!'
              : 'أول واحد يوصل ${_arNum(_toWin)} جنيه يكسب',
          style: _t(20),
        ),
        const SizedBox(height: 2),
        Text(
          'باقي ${_arNum(_secondsLeft)} ثانية',
          style: _t(16, w: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _seats == 1
              ? Column(
                  children: [
                    Expanded(child: _buildCentre()),
                    safes[0],
                  ],
                )
              : _seats == 2
              ? Column(
                  children: [
                    safes[1],
                    Expanded(child: _buildCentre()),
                    safes[0],
                  ],
                )
              : Column(
                  children: [
                    Expanded(child: Row(children: [safes[1], safes[0]])),
                    Expanded(child: _buildCentre()),
                    Expanded(
                      child: Row(
                        children: _seats == 4
                            ? [safes[3], safes[2]]
                            : [const Expanded(child: SizedBox()), safes[2]],
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  /// Winners who are humans: a mixed human+bot tie crowns and
  /// records only the humans (the over screen notes the tie
  /// with the bot instead of also recording a bot win).
  List<int> get _humanWinners =>
      _winners.where((w) => !_botSeats.contains(w)).toList();

  Widget _buildOver() {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_practice) ...[
              Text('خلص الوقت!', style: _t(26)),
              const SizedBox(height: 8),
              Text('جمعت ${_arNum(_bestScore)} جنيه 💰', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! محدش جمع فلوس', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'اجمع الفلوس',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'اجمع الفلوس',
                winnerName: _humanWinners
                    .map((w) => PlayerNames.name(w))
                    .join(' و '),
                winnerSeats: _humanWinners,
                playerCount: _seats,
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
              ),
              if (_humanWinners.length < _winners.length) ...[
                const SizedBox(height: 8),
                Text('تعادل مع البوت! 🤖', style: _t(16, w: FontWeight.w700)),
              ],
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => setState(() => _phase = _Phase.pickPlayers),
              child: Text('العب تاني', style: _t(18, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return OfflineGameScaffold(
        title: 'اجمع الفلوس',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'اجمع الفلوس',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'فلوس بتطلع في النص وبتعوم.. اسحب العملة (١ جنيه) أو الورقة (٣ جنيه) لخزنتك اللي في ركنك قبل ما تختفي بعد كام ثانية! البوتات هتخطفها منك لو اتأخرت. أول واحد يوصل ١٥ جنيه يكسب، ولو خلصت الـ٦٠ ثانية الأعلى مبلغ يكسب!',
          icon: '💰',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'اجمع الفلوس',
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: switch (_phase) {
            _Phase.pickPlayers => _buildPicker(),
            _Phase.pickBots => _buildBots(),
            _Phase.playing => _buildArena(),
            _Phase.over => _buildOver(),
          },
        ),
      ),
    );
    if (_entranceFaded) return scaffold;
    _entranceFaded = true;
    return scaffold.animate().fadeIn(duration: 300.ms);
  }
}
