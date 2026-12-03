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

class _TowerBlock {
  final double x;
  final double w;
  const _TowerBlock(this.x, this.w);
}

class StackTowerGame extends StatefulWidget {
  const StackTowerGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<StackTowerGame> createState() => _StackTowerGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _StackTowerGameState extends State<StackTowerGame> {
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

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<_TowerBlock> _blocks = const [_TowerBlock(0, 0.35)];
  List<int> _heights = [0, 0, 0, 0];
  List<int> _alive = [];
  int _current = 0;
  double _curX = -0.9;
  int _dir = 1;
  double _speed = 0.03;
  List<int> _winners = [];
  String _roundId = '';

  // Debounce for drops: a second tap right after a drop (while the block
  // is still sliding back) must not count as the next drop.
  bool _canDrop = true;
  Timer? _dropTimer;

  void _addTimer(Timer t) => _timers.add(t);

  void _cancelTimers() {
    _dropTimer?.cancel();
    _dropTimer = null;
    _canDrop = true;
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

  bool get _isBotTurn => _botSeats.contains(_current);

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
      _blocks = const [_TowerBlock(0, 0.35)];
      _heights = List<int>.filled(4, 0);
      _alive = List<int>.generate(_seats, (i) => i);
      _current = 0;
      _winners = [];
      _curX = -0.9;
      _dir = 1;
      _speed = 0.03;
      _phase = _Phase.playing;
    });
    _startSlide();
    _maybeBotTurn();
  }

  void _startSlide() {
    _addTimer(
      Timer.periodic(const Duration(milliseconds: 30), (_) {
        if (!mounted || _phase != _Phase.playing) return;
        setState(() {
          _curX += _dir * _speed;
          if (_curX >= 0.9) {
            _curX = 0.9;
            _dir = -1;
          } else if (_curX <= -0.9) {
            _curX = -0.9;
            _dir = 1;
          }
        });
      }),
    );
  }

  void _maybeBotTurn() {
    if (!_isBotTurn || _phase != _Phase.playing) return;
    _addTimer(
      Timer(Duration(milliseconds: 600 + _random.nextInt(900)), () {
        if (mounted && _phase == _Phase.playing && _isBotTurn) _drop();
      }),
    );
  }

  void _drop() {
    if (_phase != _Phase.playing || !_canDrop) return;
    _canDrop = false;
    _dropTimer?.cancel();
    _dropTimer = Timer(const Duration(milliseconds: 150), () {
      if (mounted) _canDrop = true;
    });
    final prev = _blocks.last;
    final cw = prev.w;
    final l = max(prev.x - prev.w, _curX - cw);
    final r = min(prev.x + prev.w, _curX + cw);
    if (r <= l) {
      ArcadeJuice.fail();
      _cancelTimers();
      if (_practice) {
        setState(() {
          _winners = [];
          _phase = _Phase.over;
        });
        ArcadeJuice.lose();
        return;
      }
      final out = _current;
      _alive.remove(out);
      if (_alive.length == 1) {
        _finish([_alive.first]);
      } else {
        _current = _alive.firstWhere(
          (p) => p > out,
          orElse: () => _alive.first,
        );
        setState(() {
          _curX = -0.9;
          _dir = 1;
        });
        _startSlide();
        _maybeBotTurn();
      }
      return;
    }
    final newW = (r - l) / 2;
    final newX = (l + r) / 2;
    ArcadeJuice.score();
    setState(() {
      _blocks = [..._blocks, _TowerBlock(newX, newW)];
      _heights[_current]++;
      _speed = min(0.07, _speed + 0.002);
      _curX = -0.9;
      _dir = 1;
    });
    if (_practice) {
      _maybeBotTurn();
      return;
    }
    final idx = _alive.indexOf(_current);
    _current = _alive[(idx + 1) % _alive.length];
    _maybeBotTurn();
  }

  void _finish(List<int> winners) {
    if (_phase == _Phase.over) return;
    _cancelTimers();
    setState(() {
      _winners = winners;
      _phase = _Phase.over;
    });
    if (winners.any((w) => _botSeats.contains(w))) {
      ArcadeJuice.lose();
    } else {
      ArcadeJuice.win();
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
              ? 'من غير بوتات هتتدرب لوحدك وتبني أطول برج'
              : 'البوتات بتكمّل لحد ٤ لاعبين',
          style: _t(14, w: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
        _bigChoice('لا', () => _startMatch(_humans, false)),
      ],
    ),
  );

  Widget _blockWidget(_TowerBlock b, double width, Color color) {
    final bw = b.w * width;
    final left = (b.x + 1) / 2 * width - bw / 2;
    return Positioned(
      left: left,
      width: bw,
      child: Container(
        height: 20,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: FlatColors.ink, width: 2),
        ),
      ),
    );
  }

  Widget _buildArena() {
    final visible = _blocks.length > 12
        ? _blocks.sublist(_blocks.length - 12)
        : _blocks;
    final curColor = _playerColors[_current];
    final label = _botSeats.contains(_current)
        ? 'بوت ${_arNum(_current + 1)}'
        : PlayerNames.name(_current);
    return Column(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < _seats; i++)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _alive.contains(i) || _practice
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: _playerColors[i],
                    width: _current == i ? 3 : 2,
                  ),
                ),
                child: Text(
                  '${_botSeats.contains(i) ? 'بوت ${_arNum(i + 1)}' : PlayerNames.name(i)}: ${_arNum(_heights[i])}',
                  style: _t(14),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          _practice
              ? 'ابنِ أطول برج تقدر عليه!'
              : 'دور $label — دوس عشان تسقّط الطوبة',
          style: _t(18),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Expanded(
          child: GestureDetector(
            onTap: _isBotTurn ? null : _drop,
            child: Container(
              width: double.infinity,
              decoration: FlatDecor.card(radius: 24),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final h = constraints.maxHeight;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (var i = 0; i < visible.length; i++)
                        Positioned(
                          bottom: 12 + i * 21,
                          left: 0,
                          right: 0,
                          child: SizedBox(
                            height: 20,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                _blockWidget(
                                  visible[i],
                                  w,
                                  i == 0
                                      ? FlatColors.ink
                                      : _playerColors[i % 4],
                                ),
                              ],
                            ),
                          ),
                        ),
                      Positioned(
                        bottom: 12 + visible.length * 21,
                        left: 0,
                        right: 0,
                        child: SizedBox(
                          height: 20,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              _blockWidget(
                                _TowerBlock(_curX, _blocks.last.w),
                                w,
                                curColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: h - 30,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Text(
                            'ارتفاع البرج: ${_arNum(_blocks.length - 1)}',
                            style: _t(14, w: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _isBotTurn ? null : _drop,
            child: Text('أسقط! 🧱', style: _t(20, color: Colors.white)),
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
    final best = _heights.reduce(max);
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_practice) ...[
              Text('البرج وقع!', style: _t(26)),
              const SizedBox(height: 8),
              Text('أطول برج بنيته: ${_arNum(best)} طابق', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              // Draw: nobody won, no win recorded ([].every is vacuously
              // true, so this must come before the all-bots check).
              Text('تعادل! محدش كسب 🤝', style: _t(26)),
              const SizedBox(height: 8),
              Text('محدش كسب الجولة دي', style: _t(18)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'برج التكديس',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'برج التكديس',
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
        title: 'برج التكديس',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'برج التكديس',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'طوبة بتتحرك يمين وشمال فوق البرج.. دوس في الوقت الصح عشان تسقّطها! الجزء اللي يطلع برّه البرج بيتقطع، والطوبة بتضيق كل مرة. اللي يغلط ويوقّع الطوبة بيطلع برّه، وآخر واحد واقف يكسب!',
          icon: '🧱',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'برج التكديس',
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
