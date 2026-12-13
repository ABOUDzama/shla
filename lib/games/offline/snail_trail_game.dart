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

class SnailTrailGame extends StatefulWidget {
  const SnailTrailGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<SnailTrailGame> createState() => _SnailTrailGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _SnailTrailGameState extends State<SnailTrailGame> {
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
  static const int _cols = 12;
  static const int _rows = 20;
  static const int _matchSeconds = 45;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  // -1 unpainted, otherwise owner player index.
  List<int> _cells = List<int>.filled(_cols * _rows, -1);
  List<int> _counts = [0, 0, 0, 0];
  int _secondsLeft = _matchSeconds;
  bool _running = false;
  Size _gridSize = Size.zero;
  final Map<int, int> _activePointers = {};
  // Bot wandering state: current cell + direction per bot seat.
  final Map<int, int> _botCell = {};
  final Map<int, int> _botDir = {};
  List<int> _winners = [];
  String _roundId = '';
  Timer? _clockTimer;
  Timer? _botTimer;

  static const List<List<int>> _dirs = [
    [1, 0],
    [-1, 0],
    [0, 1],
    [0, -1],
  ];

  void _cancelTimers() {
    _clockTimer?.cancel();
    _clockTimer = null;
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
      _cells = List<int>.filled(_cols * _rows, -1);
      _counts = List<int>.filled(4, 0);
      _secondsLeft = _matchSeconds;
      _running = true;
      _activePointers.clear();
      _botCell.clear();
      _botDir.clear();
      _winners = [];
      _phase = _Phase.playing;
    });
    // Each bot starts from a random cell and wanders.
    for (final b in _botSeats) {
      _botCell[b] = _random.nextInt(_cols * _rows);
      _botDir[b] = _random.nextInt(4);
      _paint(_botCell[b]!, b);
    }
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 5 && _secondsLeft > 0) ArcadeJuice.tick();
      if (_secondsLeft <= 0) _endByTime();
    });
    if (_botSeats.isNotEmpty) {
      _botTimer = Timer.periodic(const Duration(milliseconds: 130), (_) {
        if (!mounted || _phase != _Phase.playing || !_running) return;
        setState(() {
          for (final b in _botSeats) {
            // Wander: mostly keep going, sometimes turn (spiral-ish).
            if (_random.nextDouble() < 0.25) {
              _botDir[b] = _random.nextInt(4);
            }
            var cell = _botCell[b]!;
            var c = cell % _cols;
            var r = cell ~/ _cols;
            var d = _dirs[_botDir[b]!];
            var nc = c + d[0];
            var nr = r + d[1];
            if (nc < 0 || nc >= _cols || nr < 0 || nr >= _rows) {
              _botDir[b] = _random.nextInt(4);
              d = _dirs[_botDir[b]!];
              nc = (c + d[0]).clamp(0, _cols - 1);
              nr = (r + d[1]).clamp(0, _rows - 1);
            }
            cell = nr * _cols + nc;
            _botCell[b] = cell;
            _paint(cell, b);
          }
        });
      });
    }
  }

  void _paint(int cell, int player) {
    if (cell < 0 || cell >= _cells.length) return;
    final prev = _cells[cell];
    if (prev == player) return;
    if (prev >= 0) _counts[prev]--;
    _cells[cell] = player;
    _counts[player]++;
  }

  int _playerForPosition(Offset p) {
    if (_seats == 1) return 0;
    final left = p.dx < _gridSize.width / 2;
    final top = p.dy < _gridSize.height / 2;
    if (_seats == 2) return top ? 1 : 0;
    if (top) return left ? 1 : 0;
    return _seats == 4 ? (left ? 3 : 2) : 2;
  }

  void _paintAt(Offset local, int player) {
    if (_gridSize == Size.zero) return;
    final c = (local.dx / _gridSize.width * _cols).floor().clamp(0, _cols - 1);
    final r = (local.dy / _gridSize.height * _rows).floor().clamp(0, _rows - 1);
    setState(() => _paint(r * _cols + c, player));
  }

  void _onPointerDown(PointerDownEvent e) {
    if (_phase != _Phase.playing || !_running) return;
    final player = _playerForPosition(e.localPosition);
    if (_botSeats.contains(player)) return;
    _activePointers[e.pointer] = player;
    _paintAt(e.localPosition, player);
  }

  void _onPointerMove(PointerMoveEvent e) {
    final player = _activePointers[e.pointer];
    if (player == null) return;
    if (_phase != _Phase.playing || !_running) return;
    _paintAt(e.localPosition, player);
  }

  void _onPointerUp(PointerEvent e) {
    _activePointers.remove(e.pointer);
  }

  int _pct(int player) =>
      _cells.isEmpty ? 0 : (_counts[player] * 100 ~/ _cells.length);

  void _endByTime() {
    _running = false;
    _cancelTimers();
    final best = [for (var i = 0; i < _seats; i++) _counts[i]].reduce(max);
    if (_practice || best == 0) {
      _finish([]);
      return;
    }
    _finish([
      for (var i = 0; i < _seats; i++)
        if (_counts[i] == best) i,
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
              ? 'من غير بوتات هتتدرب لوحدك وتلوّن أكبر مساحة'
              : 'البوتات بتكمّل لحد ٤ لاعبين',
          style: _t(14, w: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
        _bigChoice('لا', () => _startMatch(_humans, false)),
      ],
    ),
  );

  /// Corner of the play area this seat taps from: mirrors the
  /// _tapperFor/_playerForPosition quadrant mapping, so the chip shows
  /// whose corner it is (name + colour, like Tap Race's zones).
  Alignment _cornerAlignment(int player) {
    if (_seats == 1) return Alignment.topRight;
    if (_seats == 2) {
      return player == 1 ? Alignment.topLeft : Alignment.bottomRight;
    }
    if (player == 0) return Alignment.topRight;
    if (player == 1) return Alignment.topLeft;
    return player == 2 ? Alignment.bottomRight : Alignment.bottomLeft;
  }

  Widget _cornerChip(int player) {
    final label = _botSeats.contains(player)
        ? 'بوت ${_arNum(player + 1)}'
        : PlayerNames.name(player);
    final color = _playerColors[player];
    return Align(
      alignment: _cornerAlignment(player),
      child: IgnorePointer(
        child: Container(
          margin: const EdgeInsets.all(8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: FlatColors.ink, width: 1.5),
          ),
          child: Text(label, style: _t(12, color: FlatDecor.textOn(color))),
        ),
      ),
    );
  }

  Widget _buildScoreChip(int player) {
    final label = _botSeats.contains(player)
        ? 'بوت ${_arNum(player + 1)}'
        : PlayerNames.name(player);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _playerColors[player], width: 2),
      ),
      child: Text('$label: ${_arNum(_pct(player))}٪', style: _t(14)),
    );
  }

  Widget _buildArena() {
    return Column(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [for (var i = 0; i < _seats; i++) _buildScoreChip(i)],
        ),
        const SizedBox(height: 6),
        Text(
          _practice
              ? 'اسحب صباعك ولوّن أكبر مساحة تقدر عليها!'
              : 'اسحب صباعك من ركنك ولوّن أرضك — وكل لون خصمك!',
          style: _t(16),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          'باقي ${_arNum(_secondsLeft)} ثانية',
          style: _t(14, w: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Stack(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  _gridSize = Size(constraints.maxWidth, constraints.maxHeight);
                  return Listener(
                    onPointerDown: _onPointerDown,
                    onPointerMove: _onPointerMove,
                    onPointerUp: _onPointerUp,
                    onPointerCancel: _onPointerUp,
                    child: Container(
                      decoration: BoxDecoration(
                        color: FlatColors.tileWhite,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: FlatColors.border, width: 2),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (var r = 0; r < _rows; r++)
                            Expanded(
                              child: Row(
                                children: [
                                  for (var c = 0; c < _cols; c++)
                                    Expanded(
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: _cells[r * _cols + c] < 0
                                              ? Colors.white
                                              : _playerColors[_cells[r * _cols +
                                                    c]],
                                          border: Border.all(
                                            color: FlatColors.border.withValues(
                                              alpha: 0.25,
                                            ),
                                            width: 0.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              for (var i = 0; i < _seats; i++) _cornerChip(i),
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
              Text('لوّنت ${_arNum(_pct(0))}٪ من الأرض 🐌', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! محدش لوّن حاجة', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'لوّن أرضك',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'لوّن أرضك',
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
        title: 'لوّن أرضك',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'لوّن أرضك',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'كل لاعب حلزون بلون.. اسحب صباعك على الأرض عشان تلوّنها بلونك، ولو عدّيت على لون خصمك بتسرقه وتلوّنه بلونك! كل صباع بيلوّن من الركن بتاعه. بعد ٤٥ ثانية اللي ملوّن أكبر مساحة يكسب!',
          icon: '🐌',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'لوّن أرضك',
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
