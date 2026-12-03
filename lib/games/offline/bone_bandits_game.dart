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

/// لصوص العضم: inspired by the verified 1234playergames.com description —
/// grab the bone and keep it from the other dogs; one touch steals it.
/// Hold it for 20 seconds total to win. Drag your dog in the arena.
class BoneBanditsGame extends StatefulWidget {
  const BoneBanditsGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<BoneBanditsGame> createState() => _BoneBanditsGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _BoneBanditsGameState extends State<BoneBanditsGame> {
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
  static const double _winHold = 20;
  static const int _matchSeconds = 60;
  static const double _grabDist = 0.075;
  static const double _stealDist = 0.07;

  static const List<Offset> _corners = [
    Offset(0.12, 0.85),
    Offset(0.88, 0.15),
    Offset(0.12, 0.15),
    Offset(0.88, 0.85),
  ];

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<Offset> _dogs = [];
  List<Offset?> _targets = [];
  Offset _bone = const Offset(0.5, 0.5);
  int _holder = -1;
  List<double> _held = [0, 0, 0, 0];
  double _bestHeld = 0;
  int _secondsLeft = _matchSeconds;
  bool _running = false;
  String _message = 'اسحب كلبك للعضمة!';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _tickTimer;
  Timer? _clockTimer;
  Size _arenaSize = Size.zero;
  int _dragDog = -1;

  String _name(int seat) => _botSeats.contains(seat)
      ? 'بوت ${_arNum(seat + 1)}'
      : PlayerNames.name(seat);

  void _cancelTimers() {
    _tickTimer?.cancel();
    _tickTimer = null;
    _clockTimer?.cancel();
    _clockTimer = null;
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
      _dogs = [for (var i = 0; i < _seats; i++) _corners[i]];
      _targets = List<Offset?>.filled(4, null);
      _bone = const Offset(0.5, 0.5);
      _holder = -1;
      _held = List<double>.filled(4, 0);
      _bestHeld = 0;
      _secondsLeft = _matchSeconds;
      _running = true;
      _message = 'اسحب كلبك للعضمة! 🦴';
      _winners = [];
      _phase = _Phase.playing;
    });
    _tickTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _step(0.1));
      if (!_practice && _holder >= 0 && _held[_holder] >= _winHold) {
        _finish([_holder]);
      }
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 5 && _secondsLeft > 0) ArcadeJuice.tick();
      if (_secondsLeft <= 0) _endByTime();
    });
  }

  void _step(double dt) {
    // Bot brains.
    for (final b in _botSeats) {
      if (_holder == b) {
        // Flee from the nearest opponent.
        var nearest = -1;
        var best = double.infinity;
        for (var i = 0; i < _seats; i++) {
          if (i == b) continue;
          final d = (_dogs[i] - _dogs[b]).distance;
          if (d < best) {
            best = d;
            nearest = i;
          }
        }
        if (nearest >= 0) {
          final away = _dogs[b] + (_dogs[b] - _dogs[nearest]);
          _targets[b] = Offset(
            away.dx.clamp(0.06, 0.94),
            away.dy.clamp(0.06, 0.94),
          );
        }
      } else if (_holder >= 0) {
        _targets[b] = _dogs[_holder]; // chase the carrier
      } else {
        _targets[b] = _bone; // chase the free bone
      }
    }
    // Move every dog toward its target.
    for (var i = 0; i < _seats; i++) {
      final t = _targets[i];
      if (t == null) continue;
      final d = t - _dogs[i];
      final dist = d.distance;
      if (dist < 0.01) continue;
      final speed = (i == _holder ? 0.30 : 0.38) * dt;
      final stepLen = min(speed, dist);
      _dogs[i] = _dogs[i] + d / dist * stepLen;
      _dogs[i] = Offset(
        _dogs[i].dx.clamp(0.05, 0.95),
        _dogs[i].dy.clamp(0.05, 0.95),
      );
    }
    // Bone pickup / steal.
    if (_holder < 0) {
      for (var i = 0; i < _seats; i++) {
        if ((_dogs[i] - _bone).distance < _grabDist) {
          _holder = i;
          _message = '${_name(i)} خطف العضمة! 🦴';
          ArcadeJuice.score();
          break;
        }
      }
    } else {
      // Carrier holds the bone at its own position.
      _bone = _dogs[_holder];
      _held[_holder] += dt;
      _bestHeld = max(_bestHeld, _held[_holder]);
      for (var i = 0; i < _seats; i++) {
        if (i == _holder) continue;
        if ((_dogs[i] - _dogs[_holder]).distance < _stealDist) {
          _holder = i;
          _message = '${_name(i)} سرق العضمة بلمسة واحدة! 🐕';
          ArcadeJuice.hit();
          break;
        }
      }
    }
  }

  void _endByTime() {
    _running = false;
    _cancelTimers();
    final best = [for (var i = 0; i < _seats; i++) _held[i]].reduce(max);
    if (_practice || best <= 0) {
      _finish([]);
      return;
    }
    _finish([
      for (var i = 0; i < _seats; i++)
        if ((_held[i] - best).abs() < 0.01) i,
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

  Offset _toNorm(Offset local) => Offset(
    (local.dx / _arenaSize.width).clamp(0.0, 1.0),
    (local.dy / _arenaSize.height).clamp(0.0, 1.0),
  );

  void _onPanStart(DragStartDetails d) {
    if (_phase != _Phase.playing || !_running) return;
    final p = _toNorm(d.localPosition);
    var nearest = -1;
    var best = double.infinity;
    for (var i = 0; i < _seats; i++) {
      if (_botSeats.contains(i)) continue;
      final dist = (_dogs[i] - p).distance;
      if (dist < best) {
        best = dist;
        nearest = i;
      }
    }
    if (nearest >= 0 && best < 0.3) {
      _dragDog = nearest;
      setState(() => _targets[nearest] = p);
    }
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_dragDog < 0) return;
    setState(() => _targets[_dragDog] = _toNorm(d.localPosition));
  }

  void _onPanEnd(DragEndDetails d) {
    _dragDog = -1;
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
              ? 'من غير بوتات هتتدرب لوحدك ضد ٣ بوتات بيحاولوا يسرقوا العضمة'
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
    return player == 2 ? Alignment.topLeft : Alignment.bottomLeft;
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
            '${_name(player)} — ${_held[player].toStringAsFixed(0)}ث',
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
              ? 'امسك العضمة ٢٠ ثانية قبل ما يخلص الوقت!'
              : 'أول كلب يمسك العضمة ${_arNum(20)} ثانية يكسب!',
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
              return GestureDetector(
                onPanStart: _onPanStart,
                onPanUpdate: _onPanUpdate,
                onPanEnd: _onPanEnd,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  decoration: FlatDecor.card(radius: 24),
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      if (_holder < 0)
                        Positioned(
                          left: _bone.dx * _arenaSize.width - 22,
                          top: _bone.dy * _arenaSize.height - 22,
                          child: Text(
                            '🦴',
                            style: TextStyle(fontSize: 44).copyWith(
                              fontFamilyFallback: const ['Noto Color Emoji'],
                            ),
                          ),
                        ),
                      for (var i = 0; i < _seats; i++)
                        Positioned(
                          left: _dogs[i].dx * _arenaSize.width - 24,
                          top: _dogs[i].dy * _arenaSize.height - 24,
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: _playerColors[i],
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _holder == i
                                    ? const Color(0xFFFFC53D)
                                    : FlatColors.ink,
                                width: _holder == i ? 4 : 2,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                _holder == i ? '🦴' : '🐕',
                                style: const TextStyle(fontSize: 26).copyWith(
                                  fontFamilyFallback: const [
                                    'Noto Color Emoji',
                                  ],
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
              Text(
                'مسكت العضمة ${_bestHeld.toStringAsFixed(0)} ثانية 🦴',
                style: _t(20),
              ),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! محدش مسك العضمة 🤝', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'لصوص العضم',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'لصوص العضم',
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
        title: 'لصوص العضم',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'لصوص العضم',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'عضمة في نص الحلبة وكل كلب عايزها! اسحب كلبك لحد العضمة عشان يخطفها، وبعدها اهرب من باقي الكلاب.. لمسة واحدة من أي كلب تاني بتسرقها منك! اللي يمسك العضمة ٢٠ ثانية يكسب، ولو خلصت الدقيقة الأكتر مسك يكسب.',
          icon: '🦴',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'لصوص العضم',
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
