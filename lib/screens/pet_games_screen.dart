import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../mascot/farfoush_rig.dart';
import '../services/pet_house_service.dart';
import '../services/pet_sfx.dart';
import '../services/pet_wallet_service.dart';
import '../theme/design_system.dart';
import '../theme/flat_theme.dart';
import 'pet_mini_game_screen.dart';

/// ألعاب فرفوش: ثلاث ألعاب قصيرة كلها بتدي عملة الشلة، ومفيش إعلانات.
///
/// كل لعبة ليها نفس الهيكل: هيدر بعدّاد ووقت، جولة قصيرة، وكارت نتيجة بيحوّل
/// اللي كسبه لعملات لما اللاعب يدوس «خد العملات».
class PetGamesScreen extends StatelessWidget {
  const PetGamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final games = <_GameEntry>[
      _GameEntry(
        title: 'فرفوش جعان',
        rule: 'الأكل بينزل، دوس عليه قبل ما يقع. كل لقمة عملة.',
        icon: Icons.lunch_dining_rounded,
        color: const Color(0xFFFFB74D),
        build: () => const PetMiniGameScreen(),
      ),
      _GameEntry(
        title: 'دغدغة',
        rule: 'فرفوش بيظهر في حتة جديدة، دوس عليه قبل ما يختفي.',
        icon: Icons.touch_app_rounded,
        color: const Color(0xFFFF8A65),
        build: () => const _TickleGame(),
      ),
      _GameEntry(
        title: 'خمّن اللون',
        rule: 'فرفوش بيطلب لون، دوس على اللون الصح.',
        icon: Icons.palette_rounded,
        color: const Color(0xFF64B5F6),
        build: () => const _ColorGame(),
      ),
      _GameEntry(
        title: 'رتّب الأكل',
        rule: 'دوس على الأكل من الأصغر للأكبر.',
        icon: Icons.restaurant_rounded,
        color: const Color(0xFF81C784),
        build: () => const _OrderGame(),
      ),
    ];
    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, Ds.gutter, 8),
              child: Row(
                children: <Widget>[
                  GestureDetector(
                    onTap: () => Navigator.of(context).maybePop(),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: FlatDecor.card(radius: 14),
                      child: const Icon(Icons.arrow_back_rounded, size: 22),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'ألعاب فرفوش',
                      style: flatCairo(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: FlatColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(Ds.gutter, 4, Ds.gutter, 24),
                itemCount: games.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) => _gameCard(context, games[i]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gameCard(BuildContext context, _GameEntry g) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => g.build()),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: FlatColors.border, width: 1.4),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: g.color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(g.icon, color: g.color, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    g.title,
                    style: flatCairo(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    g.rule,
                    style: flatCairo(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: FlatColors.ink.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.play_circle_fill_rounded,
                size: 34, color: Color(0xFFFFB300)),
          ],
        ),
      ),
    );
  }
}

class _GameEntry {
  const _GameEntry({
    required this.title,
    required this.rule,
    required this.icon,
    required this.color,
    required this.build,
  });

  final String title;
  final String rule;
  final IconData icon;
  final Color color;
  final Widget Function() build;
}

/// هيكل مشترك: خلفية الغرفة + عدّاد + كارت نتيجة + تحويل العملات.
mixin _GameShell<T extends StatefulWidget> on State<T> {
  int score = 0;
  bool over = false;
  double timeLeft = 0;

  void endGame() {
    if (over) return;
    setState(() => over = true);
  }

  Future<void> claim(int coins) async {
    if (coins > 0) await PetWalletService.add(coins);
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  Widget shell({
    required Widget body,
    required String title,
    required String hint,
    required VoidCallback onStart,
    required bool started,
    int? coinsOverride,
  }) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            'assets/pet_house/room_living.webp',
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Colors.black.withValues(alpha: 0.5),
                  Colors.black.withValues(alpha: 0.2),
                  Colors.black.withValues(alpha: 0.6),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Stack(
              children: <Widget>[
                body,
                Padding(
                  padding: const EdgeInsets.fromLTRB(Ds.gutter, 8, Ds.gutter, 0),
                  child: Row(
                    children: <Widget>[
                      GestureDetector(
                        onTap: () => Navigator.of(context).maybePop(),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(Icons.close_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title,
                          style: flatCairo(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(Icons.paid_rounded,
                                size: 16, color: Color(0xFFE0A100)),
                            const SizedBox(width: 5),
                            Text(
                              '${coinsOverride ?? score}',
                              style: flatCairo(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF2A2A2A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (!started) _startCard(title, hint, onStart),
                if (over) _resultCard(coinsOverride ?? score, onStart),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _startCard(String title, String hint, VoidCallback onStart) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 26),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              title,
              style: flatCairo(
                fontSize: 21,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: FlatColors.ink.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: FlatColors.accent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: onStart,
                child: Text(
                  'يلا نلعب',
                  style: flatCairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultCard(int coins, VoidCallback onStart) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 26),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'خلصت الجولة',
              style: flatCairo(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(Icons.paid_rounded, size: 26, color: Color(0xFFE0A100)),
                const SizedBox(width: 8),
                Text(
                  '+$coins',
                  style: flatCairo(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF1E9E52),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: FlatColors.accent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => claim(coins),
                child: Text(
                  'خد العملات',
                  style: flatCairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            TextButton(
              onPressed: onStart,
              child: Text(
                'جولة تانية',
                style: flatCairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: FlatColors.ink.withValues(alpha: 0.6),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- دغدغة

class _TickleGame extends StatefulWidget {
  const _TickleGame();

  @override
  State<_TickleGame> createState() => _TickleGameState();
}

class _TickleGameState extends State<_TickleGame>
    with SingleTickerProviderStateMixin, _GameShell {
  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  double _left = 15;
  Alignment _spot = const Alignment(0, 0.1);
  double _scale = 1;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _left = 15;
      _spot = const Alignment(0, 0.1);
    });
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 120), (t) {
      if (!mounted) return;
      setState(() {
        _left -= 0.12;
        if (_left <= 0) {
          _left = 0;
          t.cancel();
          endGame();
        }
      });
    });
    _move();
  }

  void _move() {
    Future<void>.delayed(Duration(milliseconds: 700 + _rnd.nextInt(500)), () {
      if (!mounted || over || !_started) return;
      setState(() {
        _spot = Alignment(
          -0.7 + _rnd.nextDouble() * 1.4,
          -0.35 + _rnd.nextDouble() * 1.0,
        );
        _scale = 0.72 + _rnd.nextDouble() * 0.16;
      });
      _move();
    });
  }

  void _tap() {
    if (over) return;
    setState(() {
      score++;
      _spot = Alignment(
        -0.7 + _rnd.nextDouble() * 1.4,
        -0.35 + _rnd.nextDouble() * 1.0,
      );
    });
    PetSfx.chirp();
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'دغدغة · ${_left.toStringAsFixed(0)}ث',
      hint: 'فرفوش بيظهر في حتة جديدة. دوس عليه بسرعة قبل ما يختفي، كل دغدغة عملة.',
      onStart: _start,
      started: _started,
      body: Stack(
        children: <Widget>[
          if (_started && !over)
            Align(
              alignment: _spot,
              child: GestureDetector(
                onTap: _tap,
                behavior: HitTestBehavior.opaque,
                child: Transform.scale(
                  scale: _scale,
                  child: const FarfoushRig(size: 150, idleMotion: true, blink: true),
                ),
              ),
            ),
          if (_started && !over)
            Align(
              alignment: const Alignment(0, 0.95),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Ds.gutter),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (_left / 15).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: Colors.white24,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(Color(0xFFFFC93C)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- الألوان

class _ColorGame extends StatefulWidget {
  const _ColorGame();

  @override
  State<_ColorGame> createState() => _ColorGameState();
}

class _ColorGameState extends State<_ColorGame> with _GameShell {
  static const List<(String, Color)> _colors = <(String, Color)>[
    ('أحمر', Color(0xFFE53935)),
    ('أزرق', Color(0xFF1E88E5)),
    ('أخضر', Color(0xFF43A047)),
    ('أصفر', Color(0xFFFDD835)),
  ];

  final math.Random _rnd = math.Random();
  bool _started = false;
  int _ask = 0;
  int _round = 0;
  int _right = 0;
  String _flash = '';

  void _start() {
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _right = 0;
      _round = 0;
      _ask = _rnd.nextInt(4);
      _flash = '';
    });
  }

  void _tap(int i) {
    if (!_started || over) return;
    final bool correct = i == _ask;
    setState(() {
      _round++;
      if (correct) {
        score++;
        _right++;
        _flash = 'صح! +1';
      } else {
        _flash = 'غلط — كان ${_colors[_ask].$1}';
      }
      _ask = _rnd.nextInt(4);
    });
    if (_round >= 8) {
      Future<void>.delayed(const Duration(milliseconds: 420), () {
        if (mounted) endGame();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'خمّن اللون · ${_round}/8',
      hint: 'فرفوش بيطلب لون، دوس على اللون الصح. ٨ أسئلة، كل واحدة عملة.',
      onStart: _start,
      started: _started,
      body: Column(
        children: <Widget>[
          const Spacer(),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      'عايز اللون ${_colors[_ask].$1}',
                      style: flatCairo(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: FlatColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _flash,
                    style: flatCairo(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  GridView.count(
                    shrinkWrap: true,
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    children: <Widget>[
                      for (var i = 0; i < _colors.length; i++)
                        GestureDetector(
                          onTap: () => _tap(i),
                          child: Container(
                            decoration: BoxDecoration(
                              color: _colors[i].$2,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.6),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          const Spacer(),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- الترتيب

class _OrderGame extends StatefulWidget {
  const _OrderGame();

  @override
  State<_OrderGame> createState() => _OrderGameState();
}

class _OrderGameState extends State<_OrderGame> with _GameShell {
  final math.Random _rnd = math.Random();
  bool _started = false;
  int _round = 0;
  List<PetFood> _items = <PetFood>[];
  final List<int> _picked = <int>[];
  String _flash = '';

  void _start() {
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _round = 0;
      _flash = '';
      _deal();
    });
  }

  /// الترتيب من الأصغر للأكبر، والاختيار من الأكل اللي عندنا.
  void _deal() {
    final list = <PetFood>[...PetFood.all];
    list.shuffle(_rnd);
    // بنعكس الترتيب عشوائياً عشان ما يبقاش دايماً بنفس الشكل.
    if (_rnd.nextBool()) list.setAll(0, list.reversed.toList());
    _items = list;
    _picked.clear();
  }

  void _tap(int i) {
    if (!_started || over || _picked.contains(i)) return;
    final sorted = <int>[...List<int>.generate(_items.length, (k) => k)]
      ..sort((a, b) => _items[a].fill.compareTo(_items[b].fill));
    final expected = sorted[_picked.length];
    setState(() {
      if (i == expected) {
        _picked.add(i);
        if (_picked.length == _items.length) {
          score += 2;
          _round++;
          _flash = 'تمام! +2';
          if (_round >= 3) {
            Future<void>.delayed(const Duration(milliseconds: 420), () {
              if (mounted) endGame();
            });
          } else {
            _deal();
          }
        }
      } else {
        _flash = 'مش الترتيب — ابدأ من الأصغر';
        _picked.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'رتّب الأكل · $_round/3',
      hint: 'دوس على الأكل بالترتيب من الأصغر للأكبر. كل ترتيب صح بيدّي عملتين.',
      onStart: _start,
      started: _started,
      body: Column(
        children: <Widget>[
          const Spacer(),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: <Widget>[
                  Text(
                    _flash,
                    style: flatCairo(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: <Widget>[
                      for (var i = 0; i < _items.length; i++)
                        GestureDetector(
                          onTap: () => _tap(i),
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 160),
                            opacity: _picked.contains(i) ? 0.25 : 1,
                            child: Container(
                              width: 70,
                              height: 70,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Center(
                                child: Text(
                                  _items[i].emoji,
                                  style: const TextStyle(fontSize: 34),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          const Spacer(),
        ],
      ),
    );
  }
}
