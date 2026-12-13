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

class _Shell {
  Offset pos;
  Offset vel;
  int owner;
  _Shell(this.pos, this.vel, this.owner);
}

/// حرب الدبابات (Tank Fight): each player owns a tank in a square arena.
/// The tank spins on its own — hold your corner button to drive forward
/// and fire shells in the direction you're facing. A hit knocks the enemy
/// out for a moment and scores a kill for the shooter. First to 5 kills
/// wins; a 150s cap falls back to most kills (0-0 is a draw).
class TankFightGame extends StatefulWidget {
  const TankFightGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<TankFightGame> createState() => _TankFightGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _TankFightGameState extends State<TankFightGame> {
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
  static const int _killsToWin = 5;
  static const double _matchCap = 150;
  static const double _practiceSeconds = 45;
  static const double _driveSpeed = 0.38;
  static const double _shellSpeed = 1.0;
  static const double _fireCooldown = 0.7;
  static const double _respawnDelay = 1.5;
  static const double _invulnTime = 1.0;
  static const double _tankRadius = 0.055;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<Offset> _tanks = List.filled(4, const Offset(0.5, 0.5));
  List<double> _angles = List.filled(4, 0);
  List<double> _spin = List.filled(4, 1.5);
  List<bool> _holding = List.filled(4, false);
  List<double> _fireIn = List.filled(4, 0);
  List<int> _kills = List.filled(4, 0);
  List<bool> _alive = List.filled(4, true);
  List<double> _respawnIn = List.filled(4, 0);
  List<double> _invulnIn = List.filled(4, 0);
  List<_Shell> _shells = [];
  // Practice-only moving targets.
  List<Offset> _dummies = [];
  List<Offset> _dummyVel = [];
  int _practiceHits = 0;
  double _elapsed = 0;
  String _message = 'دبابتك بتلف لوحدها.. دوس وامشي واضرب في الوقت الصح!';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _tickTimer;

  String _name(int seat) => _botSeats.contains(seat)
      ? 'بوت ${_arNum(seat + 1)}'
      : PlayerNames.name(seat);

  int get _secondsLeft =>
      (_practiceSeconds - _elapsed).ceil().clamp(0, _practiceSeconds.toInt());
  int get _capLeft => (_matchCap - _elapsed).ceil().clamp(0, _matchCap.toInt());

  static Offset _spawnOf(int seat) => const [
    Offset(0.5, 0.85),
    Offset(0.5, 0.15),
    Offset(0.15, 0.5),
    Offset(0.85, 0.5),
  ][seat];

  static double _facingOf(int seat) => const [-pi / 2, pi / 2, 0.0, pi][seat];

  void _cancelTimers() {
    _tickTimer?.cancel();
    _tickTimer = null;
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
      _tanks = [for (var i = 0; i < 4; i++) _spawnOf(i)];
      _angles = [for (var i = 0; i < 4; i++) _facingOf(i)];
      _spin = [for (var i = 0; i < 4; i++) 1.5 + i * 0.12];
      _holding = List.filled(4, false);
      _fireIn = List.filled(4, 0);
      _kills = List.filled(4, 0);
      _alive = List.filled(4, true);
      _respawnIn = List.filled(4, 0);
      _invulnIn = List.filled(4, 0);
      _shells = [];
      _practiceHits = 0;
      _elapsed = 0;
      _message = 'دبابتك بتلف لوحدها.. دوس وامشي واضرب في الوقت الصح!';
      _winners = [];
      _phase = _Phase.playing;
      if (_practice) {
        _dummies = [for (var i = 0; i < 3; i++) _randomDummy()];
        _dummyVel = [
          for (var i = 0; i < 3; i++)
            Offset(
              (_random.nextDouble() - 0.5) * 0.2,
              (_random.nextDouble() - 0.5) * 0.2,
            ),
        ];
      } else {
        _dummies = [];
        _dummyVel = [];
      }
    });
    _tickTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _phase != _Phase.playing) return;
      setState(() => _step(0.05));
      _checkEnd();
    });
  }

  Offset _randomDummy() => Offset(
    0.2 + _random.nextDouble() * 0.6,
    0.2 + _random.nextDouble() * 0.6,
  );

  void _fire(int seat) {
    final dir = Offset(cos(_angles[seat]), sin(_angles[seat]));
    _shells.add(_Shell(_tanks[seat] + dir * 0.07, dir * _shellSpeed, seat));
    _fireIn[seat] = _fireCooldown;
    ArcadeJuice.tap();
  }

  void _step(double dt) {
    _elapsed += dt;
    // Bots: hold the button when roughly aimed at an enemy, plus random
    // wandering bursts so they keep moving even when off-aim.
    for (var i = 0; i < _seats; i++) {
      if (!_botSeats.contains(i) || !_alive[i]) continue;
      var bestDiff = 99.0;
      for (var j = 0; j < _seats; j++) {
        if (j == i || !_alive[j]) continue;
        final to = _tanks[j] - _tanks[i];
        final want = atan2(to.dy, to.dx);
        var diff = (want - _angles[i]).abs() % (2 * pi);
        if (diff > pi) diff = 2 * pi - diff;
        bestDiff = min(bestDiff, diff);
      }
      _holding[i] = bestDiff < 0.6 || _random.nextDouble() < 0.10;
    }
    // Tanks spin, drive and fire.
    for (var i = 0; i < _seats; i++) {
      if (!_alive[i]) {
        _respawnIn[i] -= dt;
        if (_respawnIn[i] <= 0) {
          _alive[i] = true;
          _tanks[i] = _spawnOf(i);
          _angles[i] = _facingOf(i);
          _invulnIn[i] = _invulnTime;
        }
        continue;
      }
      _angles[i] += _spin[i] * dt;
      if (_invulnIn[i] > 0) _invulnIn[i] -= dt;
      if (_fireIn[i] > 0) _fireIn[i] -= dt;
      if (_holding[i]) {
        final dir = Offset(cos(_angles[i]), sin(_angles[i]));
        final next = _tanks[i] + dir * _driveSpeed * dt;
        _tanks[i] = Offset(
          next.dx.clamp(0.07, 0.93),
          next.dy.clamp(0.07, 0.93),
        );
        if (_fireIn[i] <= 0) _fire(i);
      }
    }
    // Practice dummies drift around.
    for (var i = 0; i < _dummies.length; i++) {
      var next = _dummies[i] + _dummyVel[i] * dt;
      var v = _dummyVel[i];
      if (next.dx < 0.12 || next.dx > 0.88) v = Offset(-v.dx, v.dy);
      if (next.dy < 0.12 || next.dy > 0.88) v = Offset(v.dx, -v.dy);
      _dummyVel[i] = v;
      _dummies[i] = Offset(
        next.dx.clamp(0.12, 0.88),
        next.dy.clamp(0.12, 0.88),
      );
    }
    // Shells fly and hit tanks (or practice dummies).
    final deadShells = <_Shell>{};
    for (final shell in _shells) {
      shell.pos += shell.vel * dt;
      if (shell.pos.dx < 0.02 ||
          shell.pos.dx > 0.98 ||
          shell.pos.dy < 0.02 ||
          shell.pos.dy > 0.98) {
        deadShells.add(shell);
        continue;
      }
      if (_practice) {
        for (var i = 0; i < _dummies.length; i++) {
          if ((shell.pos - _dummies[i]).distance < 0.06) {
            deadShells.add(shell);
            _practiceHits++;
            ArcadeJuice.score();
            _message = 'إصابة! 🎯 ${_arNum(_practiceHits)}';
            _dummies[i] = _randomDummy();
            break;
          }
        }
        continue;
      }
      for (var j = 0; j < _seats; j++) {
        if (j == shell.owner || !_alive[j] || _invulnIn[j] > 0) continue;
        if ((shell.pos - _tanks[j]).distance < _tankRadius + 0.02) {
          deadShells.add(shell);
          _registerKill(shell.owner, j);
          break;
        }
      }
    }
    _shells.removeWhere(deadShells.contains);
  }

  void _registerKill(int shooter, int victim) {
    ArcadeJuice.hit();
    _kills[shooter]++;
    _alive[victim] = false;
    _respawnIn[victim] = _respawnDelay;
    _holding[victim] = false;
    _message =
        '${_name(shooter)} دمّر دبابة ${_name(victim)}! 💥 ${_arNum(_kills[shooter])} / ${_arNum(_killsToWin)}';
  }

  void _checkEnd() {
    if (_phase != _Phase.playing) return;
    if (_practice) {
      if (_elapsed >= _practiceSeconds) _finish([]);
      return;
    }
    for (var i = 0; i < _seats; i++) {
      if (_kills[i] >= _killsToWin) {
        _finish([i]);
        return;
      }
    }
    if (_elapsed >= _matchCap) {
      final best = [for (var i = 0; i < _seats; i++) _kills[i]].reduce(max);
      if (best == 0) {
        _finish([]);
        return;
      }
      final tied = [
        for (var i = 0; i < _seats; i++)
          if (_kills[i] == best) i,
      ];
      // A mixed human+bot tie crowns the humans only.
      final humans = tied.where((t) => !_botSeats.contains(t)).toList();
      _finish(humans.isNotEmpty ? humans : tied);
    }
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
    } else if (winners.isEmpty) {
      ArcadeJuice.lose();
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
              ? 'من غير بوتات هتتدرب لوحدك على أهداف متحركة'
              : 'البوتات بتكمّل لحد ٤ لاعبين',
          style: _t(14, w: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        _bigChoice('اه 🤖', () => _startMatch(_humans, true)),
        _bigChoice('لا', () => _startMatch(_humans, false)),
      ],
    ),
  );

  Alignment _edgeAlignment(int seat) => const [
    Alignment.bottomCenter,
    Alignment.topCenter,
    Alignment.centerLeft,
    Alignment.centerRight,
  ][seat];

  Widget _tankButton(int seat) {
    final color = _playerColors[seat];
    final onColor = FlatDecor.textOn(color);
    final isBot = _botSeats.contains(seat);
    final dead = !_alive[seat];
    return Align(
      alignment: _edgeAlignment(seat),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: GestureDetector(
          key: ValueKey('tank_$seat'),
          onTapDown: isBot || dead
              ? null
              : (_) => setState(() => _holding[seat] = true),
          onTapUp: isBot || dead
              ? null
              : (_) => setState(() => _holding[seat] = false),
          onTapCancel: () {
            if (!isBot) setState(() => _holding[seat] = false);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: EdgeInsets.symmetric(
              horizontal: seat < 2 ? 18 : 10,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: color.withValues(
                alpha: dead ? 0.3 : (_holding[seat] ? 1 : 0.75),
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _holding[seat] && !dead
                    ? const Color(0xFFE5484D)
                    : FlatColors.ink,
                width: _holding[seat] && !dead ? 3 : 1.5,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _name(seat),
                  style: flatCairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: onColor,
                  ),
                ),
                Text(
                  dead
                      ? '💥 راجع بعد ${_arNum(_respawnIn[seat].ceil())}'
                      : 'إصابات: ${_arNum(_kills[seat])}',
                  style: flatCairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: onColor,
                  ),
                ),
                Text(
                  _holding[seat] && !dead ? 'اضرب!! 🚜' : 'دوس وامشي',
                  style: flatCairo(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: onColor,
                  ),
                ),
              ],
            ),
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
              ? 'درّب تصويبك على الأهداف المتحركة — باقي ${_arNum(_secondsLeft)} ثانية!'
              : 'أول واحد يجيب ${_arNum(_killsToWin)} إصابات يكسب — باقي ${_arNum(_capLeft)} ثانية!',
          style: _t(16),
          textAlign: TextAlign.center,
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
              final size = Size(constraints.maxWidth, constraints.maxHeight);
              return Container(
                decoration: FlatDecor.card(radius: 24),
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    // Practice targets.
                    for (final d in _dummies)
                      Positioned(
                        left: d.dx * size.width - 16,
                        top: d.dy * size.height - 16,
                        child: Text(
                          '🎯',
                          style: TextStyle(fontSize: 32).copyWith(
                            fontFamilyFallback: const ['Noto Color Emoji'],
                          ),
                        ),
                      ),
                    // Shells.
                    for (final shell in _shells)
                      Positioned(
                        left: shell.pos.dx * size.width - 5,
                        top: shell.pos.dy * size.height - 5,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFC53D),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: FlatColors.ink,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    // Tanks.
                    for (var i = 0; i < _seats; i++)
                      if (_alive[i])
                        Positioned(
                          left: _tanks[i].dx * size.width - 19,
                          top: _tanks[i].dy * size.height - 19,
                          child: Opacity(
                            opacity: _invulnIn[i] > 0 ? 0.55 : 1,
                            child: Transform.rotate(
                              angle: _angles[i],
                              child: SizedBox(
                                width: 38,
                                height: 38,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 26,
                                      decoration: BoxDecoration(
                                        color: _playerColors[i],
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: FlatColors.ink,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      right: 0,
                                      child: Container(
                                        width: 14,
                                        height: 5,
                                        color: FlatColors.ink,
                                      ),
                                    ),
                                    Container(
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: FlatColors.tileWhite,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: FlatColors.ink,
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        Positioned(
                          left: _tanks[i].dx * size.width - 16,
                          top: _tanks[i].dy * size.height - 16,
                          child: Text(
                            '💥',
                            style: TextStyle(fontSize: 32).copyWith(
                              fontFamilyFallback: const ['Noto Color Emoji'],
                            ),
                          ),
                        ),
                    for (var i = 0; i < _seats; i++) _tankButton(i),
                  ],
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
                'جبت ${_arNum(_practiceHits)} إصابة على الأهداف 🎯',
                style: _t(20),
              ),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! 🤝', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'حرب الدبابات',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'حرب الدبابات',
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
        title: 'حرب الدبابات',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'حرب الدبابات',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'دبابتك بتلف لوحدها! دوس على زرّك عشان تمشي لقدّام وتضرب قذيفة في اتجاه المدفع، وسيبها في الوقت الصح عشان تصيب اللي قدامك. كل إصابة بتدمّر دبابة الخصم لحظات وبتحسب لك نقطة، وأول واحد يجيب ٥ إصابات يكسب الماتش!',
          icon: '🚜',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'حرب الدبابات',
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
