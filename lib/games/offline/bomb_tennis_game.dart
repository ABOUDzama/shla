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

/// تنس القنابل (Bomb Tennis): inspired by the Stickman Party idea of
/// hitting a bomb like a tennis ball before it explodes. Square court, one
/// player per edge; smack the bomb out of your quarter before its fuse
/// burns down, or lose a life. 3 lives, last standing wins; sudden death
/// after 90s.
class BombTennisGame extends StatefulWidget {
  const BombTennisGame({super.key, this.randomSeed});
  final int? randomSeed;

  @override
  State<BombTennisGame> createState() => _BombTennisGameState();
}

enum _Phase { pickPlayers, pickBots, playing, over }

class _BombTennisGameState extends State<BombTennisGame> {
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
  static const int _lives = 3;
  static const double _fuse = 1.2;
  static const double _suddenDeathAt = 90;
  static const double _matchCap = 150;
  static const int _practiceSeconds = 45;

  int _humans = 2;
  bool _practice = false;
  final Set<int> _botSeats = {};
  int _seats = 2;

  Offset _bomb = const Offset(0.5, 0.5);
  Offset _vel = const Offset(0.3, 0.25);
  double _speed = 0.45;
  List<int> _livesLeft = [_lives, _lives, _lives, _lives];
  List<bool> _alive = [true, true, true, true];
  List<int> _hits = [0, 0, 0, 0];
  int _bestHits = 0;
  double _quarterTime = 0;
  int _quarterOwner = -1;
  double _elapsed = 0;
  int _secondsLeft = _practiceSeconds;
  bool _running = false;
  String _message = 'القنبلة في النص.. جهّز إيدك!';
  List<int> _winners = [];
  String _roundId = '';
  Timer? _tickTimer;
  Timer? _clockTimer;

  String _name(int seat) => _botSeats.contains(seat)
      ? 'بوت ${_arNum(seat + 1)}'
      : PlayerNames.name(seat);

  bool get _suddenDeath => _elapsed >= _suddenDeathAt;

  double get _fuseNow => _suddenDeath ? _fuse / 2 : _fuse;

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
      _livesLeft = List<int>.filled(4, _lives);
      _alive = List<bool>.filled(4, true);
      _hits = List<int>.filled(4, 0);
      _bestHits = 0;
      _quarterTime = 0;
      _quarterOwner = -1;
      _elapsed = 0;
      _secondsLeft = _practiceSeconds;
      _running = true;
      _message = 'القنبلة في النص.. جهّز إيدك!';
      _winners = [];
      _phase = _Phase.playing;
      _resetBomb();
    });
    _tickTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      setState(() => _step(0.05));
      _checkEnd();
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase != _Phase.playing || !_running) return;
      if (_practice) {
        setState(() => _secondsLeft--);
        if (_secondsLeft <= 0) _finish([]);
      }
    });
  }

  /// Pure state mutation: callers must already be inside setState (tick)
  /// or wrap the call themselves (edge-button tap).
  void _resetBomb() {
    final a = _random.nextDouble() * 2 * pi;
    _bomb = const Offset(0.5, 0.5);
    _speed = 0.45;
    _vel = Offset(cos(a), sin(a)) * 0.45;
    _quarterTime = 0;
    _quarterOwner = -1;
  }

  /// Which seat owns the quarter the bomb is in (-1 = neutral middle).
  /// Quarters with no seat (left/right with 2 seats, right with 3) remap
  /// to the nearest top/bottom seat by height, so the fuse keeps ticking
  /// instead of freezing while the bomb sits in a dead quarter.
  int _quarterOf(Offset p) {
    final inBottom = p.dy > 0.75;
    final inTop = p.dy < 0.25;
    final inLeft = p.dx < 0.25;
    final inRight = p.dx > 0.75;
    if (!inBottom && !inTop && !inLeft && !inRight) return -1;
    // Corners: the more extreme axis decides.
    int q;
    if ((inBottom || inTop) && (inLeft || inRight)) {
      final yPen = inBottom ? p.dy - 0.75 : 0.25 - p.dy;
      final xPen = inLeft ? 0.25 - p.dx : p.dx - 0.75;
      if (yPen >= xPen) {
        q = inBottom ? 0 : 1;
      } else {
        q = inLeft ? 2 : 3;
      }
    } else if (inBottom) {
      q = 0;
    } else if (inTop) {
      q = 1;
    } else if (inLeft) {
      q = 2;
    } else {
      q = 3;
    }
    if (q >= _seats) q = p.dy >= 0.5 ? 0 : 1;
    return q;
  }

  void _step(double dt) {
    _elapsed += dt;
    var next = _bomb + _vel * dt;
    // Bounce off the court walls.
    var vx = _vel.dx;
    var vy = _vel.dy;
    if (next.dx < 0.03 || next.dx > 0.97) vx = -vx;
    if (next.dy < 0.03 || next.dy > 0.97) vy = -vy;
    _vel = Offset(vx, vy);
    next = Offset(next.dx.clamp(0.03, 0.97), next.dy.clamp(0.03, 0.97));
    _bomb = next;

    final q = _quarterOf(_bomb);
    if (q < 0 || q >= _seats || !_alive[q]) {
      _quarterOwner = -1;
      _quarterTime = 0;
      return;
    }
    if (q != _quarterOwner) {
      _quarterOwner = q;
      _quarterTime = 0;
    }
    _quarterTime += dt;
    // Bots smack it away once it lingers in their quarter.
    if (_botSeats.contains(q) && _quarterTime > 0.25) {
      if (_random.nextDouble() < 0.55) _smack(q);
      return;
    }
    if (_quarterTime >= _fuseNow) _explode(q);
  }

  void _smack(int player) {
    if (_phase != _Phase.playing || !_running || !_alive[player]) return;
    if (_quarterOwner != player) return;
    ArcadeJuice.score();
    _hits[player]++;
    _bestHits = max(_bestHits, _hits[player]);
    _speed = min(1.1, _speed * 1.12);
    // Send the bomb back toward the opposite side.
    final away = switch (player) {
      0 => Offset((_random.nextDouble() - 0.5) * 0.6, -1),
      1 => Offset((_random.nextDouble() - 0.5) * 0.6, 1),
      2 => Offset(1, (_random.nextDouble() - 0.5) * 0.6),
      _ => Offset(-1, (_random.nextDouble() - 0.5) * 0.6),
    };
    final len = sqrt(away.dx * away.dx + away.dy * away.dy);
    _vel = Offset(away.dx / len * _speed, away.dy / len * _speed);
    _quarterOwner = -1;
    _quarterTime = 0;
    _message = '${_name(player)} شاط القنبلة بعيد! 🧨';
  }

  void _explode(int player) {
    ArcadeJuice.hit();
    if (_suddenDeath) {
      _livesLeft[player] = 0;
      _alive[player] = false;
      _message = 'موت مفاجئ! القنبلة انفجرت عند ${_name(player)}! 💥';
    } else {
      _livesLeft[player]--;
      if (_livesLeft[player] <= 0) _alive[player] = false;
      _message = 'القنبلة انفجرت عند ${_name(player)}! 💥 −١ قلب';
    }
    _resetBomb();
  }

  void _checkEnd() {
    if (_practice) return;
    final standing = [
      for (var i = 0; i < _seats; i++)
        if (_alive[i]) i,
    ];
    if (standing.length <= 1) {
      _finish(standing);
      return;
    }
    if (_elapsed >= _matchCap) {
      // Absolute cap: most lives, then most hits; a full tie is a draw.
      final bestLives = [
        for (var i = 0; i < _seats; i++) _livesLeft[i],
      ].reduce(max);
      final tied = [
        for (var i = 0; i < _seats; i++)
          if (_livesLeft[i] == bestLives) i,
      ];
      if (tied.length == 1) {
        _finish(tied);
        return;
      }
      final bestHits = [for (final i in tied) _hits[i]].reduce(max);
      final hitTied = [
        for (final i in tied)
          if (_hits[i] == bestHits) i,
      ];
      if (hitTied.length == 1) {
        _finish(hitTied);
      } else {
        _finish([]);
      }
    }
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
              ? 'من غير بوتات هتتدرب لوحدك وتعدّ ضرباتك'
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

  Widget _edgeButton(int seat) {
    final color = _playerColors[seat];
    final onColor = FlatDecor.textOn(color);
    final danger = _quarterOwner == seat;
    final lives = '❤️' * _livesLeft[seat] + '💔' * (_lives - _livesLeft[seat]);
    return Align(
      alignment: _edgeAlignment(seat),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: GestureDetector(
          key: ValueKey('edge_$seat'),
          onTap: _botSeats.contains(seat) || !_alive[seat]
              ? null
              : () => setState(() => _smack(seat)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: EdgeInsets.symmetric(
              horizontal: seat < 2 ? 18 : 10,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: color.withValues(
                alpha: _alive[seat] ? (danger ? 1 : 0.75) : 0.3,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: danger ? const Color(0xFFE5484D) : FlatColors.ink,
                width: danger ? 3 : 1.5,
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
                  lives,
                  style: const TextStyle(
                    fontSize: 12,
                  ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
                ),
                Text(
                  danger ? 'اضرب!! 🧨' : 'ضربات: ${_arNum(_hits[seat])}',
                  style: flatCairo(
                    fontSize: 13,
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
              ? 'اضرب القنبلة بعيد عن ركنك — باقي ${_arNum(_secondsLeft)} ثانية!'
              : _suddenDeath
              ? 'موت مفاجئ! 💀 أي انفجار بيقصي صاحبه'
              : 'آخر واحد عنده قلوب يكسب — القنبلة بتسرّع مع كل ضربة!',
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
                    // Danger tint on the quarter the bomb is sitting in.
                    if (_quarterOwner >= 0)
                      Positioned(
                        left: _quarterOwner == 2
                            ? 0
                            : _quarterOwner == 3
                            ? size.width * 0.75
                            : 0,
                        top: _quarterOwner == 1
                            ? 0
                            : _quarterOwner == 0
                            ? size.height * 0.75
                            : 0,
                        width: _quarterOwner < 2
                            ? size.width
                            : size.width * 0.25,
                        height: _quarterOwner < 2
                            ? size.height * 0.25
                            : size.height,
                        child: Container(
                          color: const Color(0xFFE5484D).withValues(
                            alpha:
                                0.15 +
                                0.35 *
                                    (_quarterTime / _fuseNow).clamp(0.0, 1.0),
                          ),
                        ),
                      ),
                    Positioned(
                      left: _bomb.dx * size.width - 20,
                      top: _bomb.dy * size.height - 20,
                      child: Text(
                        '🧨',
                        style: TextStyle(fontSize: 40).copyWith(
                          fontFamilyFallback: const ['Noto Color Emoji'],
                        ),
                      ),
                    ),
                    for (var i = 0; i < _seats; i++) _edgeButton(i),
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
              Text('ضربت القنبلة ${_arNum(_bestHits)} ضربة 🧨', style: _t(20)),
            ] else if (_winners.isEmpty) ...[
              Text('تعادل! 🤝', style: _t(24)),
            ] else if (_winners.every((w) => _botSeats.contains(w))) ...[
              BotsWinLabel(
                gameTitle: 'تنس القنابل',
                roundId: _roundId,
                players: [
                  for (var i = 0; i < _humans; i++) PlayerNames.name(i),
                ],
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ] else ...[
              VictoryFriends(
                gameTitle: 'تنس القنابل',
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
        title: 'تنس القنابل',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'تنس القنابل',
          playersLabel: '١-٤ لاعبين',
          showBotsChip: true,
          description:
              'قنبلة بتتنطط في الملعب وبتسرّع مع كل ضربة! كل لاعب ليه ضلع: لما القنبلة تدخل ربعك دوس على زرّك عشان تشوطها بعيد قبل ما فتيلها يخلص. لو انفجرت عندك بتخسر قلب من التلاتة، وآخر واحد عنده قلوب يكسب. بعد ٩٠ ثانية الموت المفاجئ: أي انفجار بيقصي صاحبه!',
          icon: '🧨',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }
    final scaffold = OfflineGameScaffold(
      title: 'تنس القنابل',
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
