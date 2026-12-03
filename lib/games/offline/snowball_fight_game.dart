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

class _Snowball {
  Offset pos;
  Offset dir; // unit vector
  int owner;
  _Snowball(this.pos, this.dir, this.owner);
}

/// حرب كرات التلج (Snowball Fight): inspired by the Stickman Party idea of
/// throwing snowballs at opponents while dodging. Shared arena, 60s timer.
/// Drag to move, tap your corner button to lob a snowball at the nearest
/// opponent (auto-aim, short wind-up). A hit is +1 and briefly slows the
/// victim down. Most points at 60s wins.
class SnowballFightGame extends StatefulWidget {
  const SnowballFightGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<SnowballFightGame> createState() => _SnowballFightGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _SnowballFightGameState extends State<SnowballFightGame> {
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
  static const int _matchSeconds = 60;
  static const double _windUp = 0.3;
  static const double _slowSeconds = 2;

  static const List<Offset> _corners = [
    Offset(0.15, 0.85),
    Offset(0.85, 0.15),
    Offset(0.15, 0.15),
    Offset(0.85, 0.85),
  ];

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  List<Offset> _pos = [];
  List<Offset?> _targets = [];
  List<double> _slowLeft = [0, 0, 0, 0];
  List<double> _windUpLeft = [0, 0, 0, 0];
  List<double> _throwCooldown = [0, 0, 0, 0];
  List<_Snowball> _balls = [];
  List<int> _scores = [0, 0, 0, 0];
  int _bestScore = 0;
  int _secondsLeft = _matchSeconds;
  bool _running = false;
  String _message = 'اسحب لاعبك وارمِ التلج على اللي قدامك!';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _tickTimer;
  Timer? _clockTimer;
  Size _arenaSize = Size.zero;
  int _dragPlayer = -1;
  List<double> _botWanderIn = [0, 0, 0, 0];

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
    // Practice still needs targets to hit: solo practice plays
    // 1 human vs 3 bots.
    _seats = (_practice || withBots) ? 4 : humans;
    _botSeats
      ..clear()
      ..addAll([for (var i = humans; i < _seats; i++) i]);
    setState(() {
      _pos = [for (var i = 0; i < _seats; i++) _corners[i]];
      _targets = List<Offset?>.filled(4, null);
      _slowLeft = List<double>.filled(4, 0);
      _windUpLeft = List<double>.filled(4, 0);
      _throwCooldown = List<double>.filled(4, 0);
      _balls = [];
      _scores = List<int>.filled(4, 0);
      _bestScore = 0;
      _secondsLeft = _matchSeconds;
      _running = true;
      _message = 'اسحب لاعبك وارمِ التلج على اللي قدامك!';
      _winners = [];
      _phase = _Phase.playing;
    });
    _tickTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _step(0.1));
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 5 && _secondsLeft > 0) ArcadeJuice.tick();
      if (_secondsLeft <= 0) _endByTime();
    });
  }

  int? _nearestOpponent(int player) {
    var nearest = -1;
    var best = double.infinity;
    for (var i = 0; i < _seats; i++) {
      if (i == player) continue;
      final d = (_pos[i] - _pos[player]).distance;
      if (d < best) {
        best = d;
        nearest = i;
      }
    }
    return nearest < 0 ? null : nearest;
  }

  void _step(double dt) {
    // Bots wander and throw.
    for (final b in _botSeats) {
      _botWanderIn[b] -= dt;
      if (_botWanderIn[b] <= 0) {
        _targets[b] = Offset(
          0.1 + _random.nextDouble() * 0.8,
          0.1 + _random.nextDouble() * 0.8,
        );
        _botWanderIn[b] = 1.0 + _random.nextDouble() * 1.5;
      }
      if (_throwCooldown[b] <= 0 && _windUpLeft[b] <= 0) {
        _startThrow(b);
      }
    }
    for (var i = 0; i < _seats; i++) {
      _slowLeft[i] = max(0, _slowLeft[i] - dt);
      _throwCooldown[i] = max(0, _throwCooldown[i] - dt);
      if (_windUpLeft[i] > 0) {
        _windUpLeft[i] -= dt;
        if (_windUpLeft[i] <= 0) _launch(i);
      }
      final t = _targets[i];
      if (t != null) {
        final d = t - _pos[i];
        final dist = d.distance;
        if (dist > 0.01) {
          final speed = (_slowLeft[i] > 0 ? 0.15 : 0.38) * dt;
          _pos[i] = _pos[i] + d / dist * min(speed, dist);
          _pos[i] = Offset(
            _pos[i].dx.clamp(0.06, 0.94),
            _pos[i].dy.clamp(0.06, 0.94),
          );
        }
      }
    }
    // Snowballs fly; a hit scores for the thrower and slows the victim.
    final spent = <_Snowball>[];
    for (final b in _balls) {
      b.pos += b.dir * 0.9 * dt;
      var hit = false;
      for (var i = 0; i < _seats; i++) {
        if (i == b.owner) continue;
        if ((b.pos - _pos[i]).distance < 0.07) {
          _scores[b.owner]++;
          _bestScore = max(_bestScore, _scores[b.owner]);
          _slowLeft[i] = _slowSeconds;
          _message = '${_name(b.owner)} صاب ${_name(i)} بكورة تلج! ❄️ +١';
          ArcadeJuice.hit();
          hit = true;
          break;
        }
      }
      if (hit || b.pos.dx < 0 || b.pos.dx > 1 || b.pos.dy < 0 || b.pos.dy > 1) {
        spent.add(b);
      }
    }
    _balls.removeWhere(spent.contains);
  }

  void _startThrow(int player) {
    if (_phase != _Phase.playing || !_running) return;
    if (_windUpLeft[player] > 0 || _throwCooldown[player] > 0) return;
    if (_nearestOpponent(player) == null) return;
    _windUpLeft[player] = _windUp;
    _throwCooldown[player] = 1.0;
    ArcadeJuice.tap();
  }

  void _launch(int player) {
    final target = _nearestOpponent(player);
    if (target == null) return;
    final dir = _pos[target] - _pos[player];
    final len = dir.distance;
    if (len < 0.01) return;
    _balls.add(_Snowball(_pos[player], dir / len, player));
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
      final dist = (_pos[i] - p).distance;
      if (dist < best) {
        best = dist;
        nearest = i;
      }
    }
    if (nearest >= 0 && best < 0.3) {
      _dragPlayer = nearest;
      setState(() => _targets[nearest] = p);
    }
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_dragPlayer < 0) return;
    setState(() => _targets[_dragPlayer] = _toNorm(d.localPosition));
  }

  void _onPanEnd(DragEndDetails d) {
    _dragPlayer = -1;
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
              ? 'من غير بوتات هتتدرب لوحدك ضد ٣ بوتات بيتحركوا'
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

  Widget _throwButton(int player) {
    final color = _playerColors[player];
    final onColor = FlatDecor.textOn(color);
    final winding = _windUpLeft[player] > 0;
    final cooling = _throwCooldown[player] > 0;
    return Align(
      alignment: _cornerAlignment(player),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: GestureDetector(
          key: ValueKey('throw_$player'),
          onTap: _botSeats.contains(player)
              ? null
              : () => setState(() => _startThrow(player)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(
                alpha: winding ? 1 : (cooling ? 0.45 : 0.85),
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: winding ? const Color(0xFFFFC53D) : FlatColors.ink,
                width: winding ? 3 : 1.5,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _name(player),
                  style: flatCairo(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: onColor,
                  ),
                ),
                Text(
                  winding
                      ? 'جهّز..! ❄️'
                      : 'ارمِ! ❄️ ${_arNum(_scores[player])}',
                  style: flatCairo(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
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
              ? 'صيب البوتات أكتر عدد في الدقيقة!'
              : 'أكتر واحد يصيب في ${_arNum(_matchSeconds)} ثانية يكسب!',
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
                      for (final b in _balls)
                        Positioned(
                          left: b.pos.dx * _arenaSize.width - 14,
                          top: b.pos.dy * _arenaSize.height - 14,
                          child: Text(
                            '❄️',
                            style: TextStyle(fontSize: 26).copyWith(
                              fontFamilyFallback: const ['Noto Color Emoji'],
                            ),
                          ),
                        ),
                      for (var i = 0; i < _seats; i++)
                        Positioned(
                          left: _pos[i].dx * _arenaSize.width - 24,
                          top: _pos[i].dy * _arenaSize.height - 24,
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: _playerColors[i].withValues(
                                alpha: _slowLeft[i] > 0 ? 0.55 : 1,
                              ),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _windUpLeft[i] > 0
                                    ? const Color(0xFFFFC53D)
                                    : FlatColors.ink,
                                width: _windUpLeft[i] > 0 ? 4 : 2,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                _slowLeft[i] > 0 ? '🥶' : '❄️',
                                style: const TextStyle(fontSize: 26).copyWith(
                                  fontFamilyFallback: const [
                                    'Noto Color Emoji',
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      for (var i = 0; i < _seats; i++) _throwButton(i),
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
              Text('صبت ${_arNum(_scores[0])} كورة تلج ❄️', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! محدش صاب حد 🤝', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'حرب كرات التلج',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'حرب كرات التلج',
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
        title: 'حرب كرات التلج',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'حرب كرات التلج',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'كل لاعب في الحلبة بيرمي تلج على اللي قدامه! اسحب صباعك عشان تتحرك، ودوس على زرّك في الركن عشان ترمي كورة تلج على أقرب خصم ليك. اللي يتصاب بياخد +١ للرامي وبيبطّأ ثانيتين! بعد ٦٠ ثانية الأكتر إصابات يكسب.',
          icon: '❄️',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'حرب كرات التلج',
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
