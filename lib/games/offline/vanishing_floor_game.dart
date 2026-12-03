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

/// الأرض بتختفي (Vanishing Floor): inspired by the Stickman Party idea of
/// blocks that disappear after being stepped on. Shared grid arena — drag
/// to move one tile at a time; stepped tiles crumble and fall away. Fall
/// = out; last standing wins; 60s cap, then most tiles visited wins.
class VanishingFloorGame extends StatefulWidget {
  const VanishingFloorGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<VanishingFloorGame> createState() => _VanishingFloorGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _VanishingFloorGameState extends State<VanishingFloorGame> {
  bool _showIntro = true;
  bool _entranceFaded = false;
  _Phase _phase = _Phase.pickPlayers;
  late final Random _random = widget.randomSeed != null
      ? Random(widget.randomSeed!)
      : Random();

  static const List<Color> _playerColors = [
    Color(0xFFFF8A5C),
    Color(0xFF4D8DFF),
    Color(0xFF35C99E),
    Color(0xFFFF6FA5),
  ];
  static const int _n = 6;
  static const int _matchSeconds = 60;
  static const double _crumbleSeconds = 0.9;

  static const List<List<int>> _starts = [
    [0, 0],
    [0, 5],
    [5, 0],
    [5, 5],
  ];

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  // 0 = solid, 1 = crumbling, 2 = hole.
  List<List<int>> _tiles = [];
  List<List<double>> _crumbleLeft = [];
  List<List<int>> _pos = [];
  List<bool> _alive = [true, true, true, true];
  List<int> _visited = [0, 0, 0, 0];
  int _bestVisited = 0;
  int _secondsLeft = _matchSeconds;
  bool _running = false;
  String _message = 'اسحب في أي اتجاه عشان تتحرك خطوة!';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _tickTimer;
  Timer? _clockTimer;
  Timer? _botTimer;
  Size _arenaSize = Size.zero;
  Offset? _dragStart;

  String _name(int seat) => _botSeats.contains(seat)
      ? 'بوت ${_arNum(seat + 1)}'
      : PlayerNames.name(seat);

  void _cancelTimers() {
    _tickTimer?.cancel();
    _tickTimer = null;
    _clockTimer?.cancel();
    _clockTimer = null;
    _botTimer?.cancel();
    _botTimer = null;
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
      _tiles = List.generate(_n, (_) => List<int>.filled(_n, 0));
      _crumbleLeft = List.generate(_n, (_) => List<double>.filled(_n, 0));
      _pos = [for (var i = 0; i < _seats; i++) List<int>.from(_starts[i])];
      _alive = List<bool>.filled(4, true);
      _visited = List<int>.filled(4, 1);
      _bestVisited = 1;
      _secondsLeft = _matchSeconds;
      _running = true;
      _message = 'اسحب في أي اتجاه عشان تتحرك خطوة!';
      _winners = [];
      _phase = _Phase.playing;
      for (var i = 0; i < _seats; i++) {
        _tiles[_pos[i][0]][_pos[i][1]] = 1;
        _crumbleLeft[_pos[i][0]][_pos[i][1]] = _crumbleSeconds * 3;
      }
    });
    _tickTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _step(0.1));
      _checkEnd();
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 5 && _secondsLeft > 0) ArcadeJuice.tick();
      if (_secondsLeft <= 0) _endByTime();
    });
    if (_botSeats.isNotEmpty) {
      _botTimer = Timer.periodic(const Duration(milliseconds: 900), (_) {
        if (!mounted || _phase != _Phase.playing || !_running) return;
        for (final b in _botSeats) {
          if (!_alive[b]) continue;
          final moves = <List<int>>[];
          for (final d in const [
            [-1, 0],
            [1, 0],
            [0, -1],
            [0, 1],
          ]) {
            final r = _pos[b][0] + d[0];
            final c = _pos[b][1] + d[1];
            if (r < 0 || r >= _n || c < 0 || c >= _n) continue;
            if (_tiles[r][c] == 2) continue;
            var occupied = false;
            for (var i = 0; i < _seats; i++) {
              if (i != b && _alive[i] && _pos[i][0] == r && _pos[i][1] == c) {
                occupied = true;
              }
            }
            if (!occupied) moves.add([r, c]);
          }
          if (moves.isNotEmpty) {
            // Prefer solid tiles over crumbling ones.
            moves.shuffle(_random);
            moves.sort(
              (a, c) => _tiles[a[0]][a[1]].compareTo(_tiles[c[0]][c[1]]),
            );
            _moveTo(b, moves.first[0], moves.first[1]);
          }
        }
      });
    }
  }

  void _step(double dt) {
    for (var r = 0; r < _n; r++) {
      for (var c = 0; c < _n; c++) {
        if (_tiles[r][c] == 1) {
          _crumbleLeft[r][c] -= dt;
          if (_crumbleLeft[r][c] <= 0) {
            _tiles[r][c] = 2;
            for (var i = 0; i < _seats; i++) {
              if (_alive[i] && _pos[i][0] == r && _pos[i][1] == c) {
                _alive[i] = false;
                ArcadeJuice.hit();
                _message = '${_name(i)} وقع مع الطوبة! ⬛';
              }
            }
          }
        }
      }
    }
  }

  void _moveTo(int player, int r, int c) {
    if (_phase != _Phase.playing || !_running || !_alive[player]) return;
    if (r < 0 || r >= _n || c < 0 || c >= _n) return;
    if ((_pos[player][0] - r).abs() + (_pos[player][1] - c).abs() != 1) {
      return;
    }
    for (var i = 0; i < _seats; i++) {
      if (i != player && _alive[i] && _pos[i][0] == r && _pos[i][1] == c) {
        return; // occupied
      }
    }
    if (_tiles[r][c] == 2) {
      // Stepped straight into a hole.
      setState(() {
        _pos[player] = [r, c];
        _alive[player] = false;
        _message = '${_name(player)} داس على حفرة ووقع! ⬛';
      });
      ArcadeJuice.hit();
      _checkEnd();
      return;
    }
    setState(() {
      _pos[player] = [r, c];
      _visited[player]++;
      _bestVisited = max(_bestVisited, _visited[player]);
      if (_tiles[r][c] == 0) {
        _tiles[r][c] = 1;
        _crumbleLeft[r][c] = _crumbleSeconds;
      }
    });
    ArcadeJuice.tap();
  }

  void _checkEnd() {
    if (_practice) return;
    final standing = [
      for (var i = 0; i < _seats; i++)
        if (_alive[i]) i,
    ];
    if (standing.length <= 1) {
      _finish(standing);
    }
  }

  void _endByTime() {
    _running = false;
    _cancelTimers();
    final best = [for (var i = 0; i < _seats; i++) _visited[i]].reduce(max);
    if (_practice) {
      _finish([]);
      return;
    }
    // Nobody moved a tile (everyone still on the starting 1): a draw,
    // not a win for whoever did nothing.
    if (best <= 1) {
      _finish([]);
      return;
    }
    _finish([
      for (var i = 0; i < _seats; i++)
        if (_visited[i] == best) i,
    ]);
  }

  void _finish(List<int> winners) {
    if (_phase == _Phase.over) return;
    _cancelTimers();
    setState(() {
      _winners = winners;
      _running = false;
      _phase = _Phase.over;
    });
    if (_practice) {
      ArcadeJuice.win();
    } else if (winners.isEmpty) {
      ArcadeJuice.lose();
    } else if (winners.any((w) => !_botSeats.contains(w))) {
      ArcadeJuice.win();
    } else {
      ArcadeJuice.lose();
    }
  }

  void _onPanStart(DragStartDetails d) {
    _dragStart = d.localPosition;
  }

  void _onPanEnd(DragEndDetails d) {
    final start = _dragStart;
    _dragStart = null;
    if (start == null || _phase != _Phase.playing || !_running) return;
    final delta = d.velocity.pixelsPerSecond;
    if (delta.distance < 100) return;
    // Which human token is nearest the drag start, in grid terms.
    // The grid is a centred square inside the arena container.
    final side = min(_arenaSize.width, _arenaSize.height);
    final cell = side / _n;
    final left = (_arenaSize.width - side) / 2;
    final top = (_arenaSize.height - side) / 2;
    final startCell = Offset(
      ((start.dx - left) / cell).floorToDouble(),
      ((start.dy - top) / cell).floorToDouble(),
    );
    var player = -1;
    var best = double.infinity;
    for (var i = 0; i < _seats; i++) {
      if (_botSeats.contains(i) || !_alive[i]) continue;
      final dx = (_pos[i][1] - startCell.dx).abs();
      final dy = (_pos[i][0] - startCell.dy).abs();
      final dist = dx + dy;
      if (dist < best) {
        best = dist;
        player = i;
      }
    }
    if (player < 0) return;
    int dr = 0, dc = 0;
    if (delta.dx.abs() > delta.dy.abs()) {
      dc = delta.dx > 0 ? 1 : -1;
    } else {
      dr = delta.dy > 0 ? 1 : -1;
    }
    _moveTo(player, _pos[player][0] + dr, _pos[player][1] + dc);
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
              ? 'من غير بوتات هتتدرب لوحدك وتعدّ الطوب اللي مشيت عليه'
              : 'البوتات بتكمّل لحد ٤ لاعبين',
          style: _t(14, w: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
        _bigChoice('لا', () => _startMatch(_humans, false)),
      ],
    ),
  );

  Alignment _cornerAlignment(int player) {
    if (_seats == 1) return Alignment.topRight;
    if (_seats == 2) {
      return player == 1 ? Alignment.topLeft : Alignment.bottomRight;
    }
    if (player == 0) return Alignment.bottomRight;
    if (player == 1) return Alignment.topLeft;
    return player == 2 ? Alignment.bottomLeft : Alignment.topRight;
  }

  Widget _cornerChip(int player) {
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
          child: Text(
            '${_name(player)} • ${_arNum(_visited[player])} 🧱',
            style: _t(12, color: FlatDecor.textOn(color)),
          ),
        ),
      ),
    );
  }

  Widget _buildArena() {
    return Column(
      children: [
        Text(
          _practice
              ? 'امشِ على أكبر عدد طوب قبل ما يخلص الوقت!'
              : 'آخر واحد واقف يكسب — الطوبة بتقع بعد ما تدوس عليها!',
          style: _t(18),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          'باقي ${_arNum(_secondsLeft)} ثانية',
          style: _t(16, w: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          _message,
          style: _t(14, w: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              _arenaSize = Size(constraints.maxWidth, constraints.maxHeight);
              final side = min(constraints.maxWidth, constraints.maxHeight);
              final cell = side / _n;
              final left = (constraints.maxWidth - side) / 2;
              final top = (constraints.maxHeight - side) / 2;
              return GestureDetector(
                onPanStart: _onPanStart,
                onPanEnd: _onPanEnd,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  decoration: FlatDecor.card(radius: 24),
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      for (var r = 0; r < _n; r++)
                        for (var c = 0; c < _n; c++)
                          Positioned(
                            left: left + c * cell + 2,
                            top: top + r * cell + 2,
                            child: Container(
                              width: cell - 4,
                              height: cell - 4,
                              decoration: BoxDecoration(
                                color: _tiles[r][c] == 2
                                    ? const Color(0xFF263238)
                                    : _tiles[r][c] == 1
                                    ? const Color(0xFFFFB74D)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: FlatColors.ink,
                                  width: 1.5,
                                ),
                              ),
                              child: _tiles[r][c] == 1
                                  ? Center(
                                      child: Text(
                                        '⚠️',
                                        style: TextStyle(fontSize: 12).copyWith(
                                          fontFamilyFallback: const [
                                            'Noto Color Emoji',
                                          ],
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                      for (var i = 0; i < _seats; i++)
                        if (_alive[i])
                          Positioned(
                            left: left + _pos[i][1] * cell + cell / 2 - 18,
                            top: top + _pos[i][0] * cell + cell / 2 - 18,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: _playerColors[i],
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: FlatColors.ink,
                                  width: 2,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  '${i + 1}',
                                  style: _t(
                                    16,
                                    color: FlatDecor.textOn(_playerColors[i]),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      for (var i = 0; i < _seats; i++) _cornerChip(i),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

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
              Text('مشيت على ${_arNum(_bestVisited)} طوبة 🧱', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! الكل وقع مع بعض 🤝', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'الأرض بتختفي',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'الأرض بتختفي',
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
        title: 'الأرض بتختفي',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'الأرض بتختفي',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'شبكة طوب وكل طوبة بتدوس عليها بتتكسر وتقع بعد ثانية! اسحب في أي اتجاه عشان تتحرك خطوة واحدة، ودور على طوب سليم تمشي عليه. اللي يقع في حفرة أو الطوبة تقع من تحته بيطلع برّه، وآخر واحد واقف يكسب. ولو خلصت الدقيقة، اللي مشي على طوب أكتر يكسب!',
          icon: '🧱',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'الأرض بتختفي',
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
