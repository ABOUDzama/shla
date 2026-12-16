import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../mascot/farfoush_rig.dart';
import '../services/pet_house_service.dart';
import '../services/pet_best_service.dart';
import '../services/pet_wallet_service.dart';
import '../theme/design_system.dart';
import '../theme/flat_theme.dart';
import '../widgets/shla_coin.dart';

/// لعبة الشلة السريعة: الأكل بينزل من فوق وفرفوش بيستنى، واللاعب بيدوس على
/// الأكل قبل ما يقع. كل لقمة بتدي عملة، والكومبو بيدي زيادة.
///
/// عشرين ثانية بس، عشان تبقى حاجة تعملها في البيت في أي وقت من غير ما تقطع
/// الرعاية، والنتيجة بتتحول لعملة الشلة اللي بتتصرف في المحل.
class PetMiniGameScreen extends StatefulWidget {
  const PetMiniGameScreen({super.key});

  @override
  State<PetMiniGameScreen> createState() => _PetMiniGameScreenState();
}

class _Treat {
  _Treat({
    required this.food,
    required this.x,
    required this.y,
    required this.speed,
    required this.size,
  });

  final PetFood food;
  double x;
  double y;
  final double speed;
  final double size;
}

class _PetMiniGameScreenState extends State<PetMiniGameScreen>
    with SingleTickerProviderStateMixin {
  static const double _roundSeconds = 20;

  final math.Random _rnd = math.Random();
  final List<_Treat> _treats = <_Treat>[];
  final List<_Pop> _pops = <_Pop>[];

  Ticker? _ticker;
  Duration _last = Duration.zero;
  double _timeLeft = _roundSeconds;
  double _spawnEvery = 0.85;
  double _spawnClock = 0;
  int _score = 0;
  int _combo = 0;
  int _bestCombo = 0;

  /// أفضل نتيجة محفوظة، وهل الجولة دي كسرتها.
  int _best = 0;
  bool _newRecord = false;
  bool _over = false;
  bool _started = false;
  bool _munch = false;

  @override
  void initState() {
    super.initState();
    PetBestService.ensureLoaded('catch').then((_) {
      if (mounted) setState(() => _best = PetBestService.best('catch'));
    });
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  /// نهاية الجولة: نسجّل أفضل نتيجة قبل ما نعرض الكارت.
  Future<void> _record() async {
    // الكارت بيتحدّث من قيمة الذاكرة على طول، والتخزين يمشي في الخلفية:
    // الـawait على التخزين كان بيخلي «أفضل نتيجة» تفضل صفر لحظة عرض الكارت.
    final before = PetBestService.values['catch'] ?? 0;
    final isRecord = _score > before;
    if (mounted) {
      setState(() {
        _best = isRecord ? _score : before;
        _newRecord = isRecord && _score > 0;
      });
    }
    await PetBestService.record('catch', _score);
  }

  void _start() {
    setState(() {
      _started = true;
      _over = false;
      _treats.clear();
      _pops.clear();
      _score = 0;
      _combo = 0;
      _bestCombo = 0;
      _timeLeft = _roundSeconds;
      _spawnClock = 0;
      _spawnEvery = 0.85;
    });
    _last = Duration.zero;
    _ticker?.dispose();
    _ticker = createTicker(_tick)..start();
  }

  void _tick(Duration elapsed) {
    final dt = _last == Duration.zero
        ? 0.016
        : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (!mounted || _over) return;

    setState(() {
      _timeLeft -= dt;
      if (_timeLeft <= 0) {
        _timeLeft = 0;
        _over = true;
        _treats.clear();
        _pops.clear();
        _ticker?.stop();
        _record();
        return;
      }
      // اللعبة بتتسارع: الأكل ينزل أسرع وبيظهر أكتر.
      final progress = 1 - (_timeLeft / _roundSeconds);
      _spawnEvery = 0.85 - 0.45 * progress;
      _spawnClock += dt;
      if (_spawnClock >= _spawnEvery) {
        _spawnClock = 0;
        final food = PetFood.all[_rnd.nextInt(PetFood.all.length)];
        _treats.add(
          _Treat(
            food: food,
            x: 0.1 + _rnd.nextDouble() * 0.8,
            y: -0.1,
            speed: 0.34 + _rnd.nextDouble() * 0.16 + 0.18 * progress,
            size: 54 + _rnd.nextDouble() * 10,
          ),
        );
      }
      for (final t in _treats) {
        t.y += t.speed * dt;
      }
      final lost = _treats.where((t) => t.y > 1.02).toList();
      if (lost.isNotEmpty) {
        _treats.removeWhere((t) => t.y > 1.02);
        // فايتة = خسارة حقيقية: نقطة بتنقص والسلسلة تتصفر.
        _combo = 0;
        _score = (_score - lost.length).clamp(0, 999);
      }
      _pops.removeWhere((p) => p.life <= 0);
      for (final p in _pops) {
        p.life -= dt;
        p.dy -= 40 * dt;
      }
    });
  }

  void _catch(_Treat t) {
    if (_over) return;
    setState(() {
      _treats.remove(t);
      _score++;
      _combo++;
      _bestCombo = math.max(_bestCombo, _combo);
      _pops.add(_Pop(x: t.x, y: t.y, label: _combo >= 3 ? '+$coins' : '+1'));
      _munch = true;
    });
    Future<void>.delayed(const Duration(milliseconds: 260), () {
      if (mounted) setState(() => _munch = false);
    });
  }

  /// كل لقمة عملة، وكل ٣ كومبو ورا بعض بيدّوا عملة زيادة.
  int get coins => _score + (_bestCombo >= 3 ? (_bestCombo ~/ 3) : 0);

  Future<void> _claim() async {
    final n = coins;
    if (n > 0) await PetWalletService.add(n);
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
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
                  Colors.black.withValues(alpha: 0.55),
                  Colors.black.withValues(alpha: 0.18),
                  Colors.black.withValues(alpha: 0.62),
                ],
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => Stack(
              children: <Widget>[
                for (final t in _treats) _treatView(t, box.biggest),
                for (final p in _pops) _popView(p, box.biggest),
                Align(
                  alignment: const Alignment(0, 0.92),
                  child: IgnorePointer(
                    child: FarfoushRig(
                      size: 150,
                      reaction: _munch ? 'mouthopen' : null,
                      idleMotion: !_munch,
                    ),
                  ),
                ),
                // الهيدر فوق الأكل، عشان العدّاد ما يتغطاش.
                _hud(),
                if (!_started) _startCard(),
                if (_over) _resultCard(),
              ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hud() {
    return Padding(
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
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: (_timeLeft / _roundSeconds).clamp(0.0, 1.0),
                minHeight: 10,
                backgroundColor: Colors.white.withValues(alpha: 0.28),
                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFFC93C)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const ShlaCoin(size: 16),
                const SizedBox(width: 5),
                Text(
                  '${_score + (_bestCombo >= 3 ? _bestCombo ~/ 3 : 0)}',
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
    );
  }

  Widget _treatView(_Treat t, Size box) {
    final w = box.width;
    final h = box.height;
    return Positioned(
          left: t.x * w - t.size / 2,
          top: t.y * h,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _catch(t),
            child: Container(
              width: t.size,
              height: t.size,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.9),
                shape: BoxShape.circle,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  t.food.emoji,
                  style: TextStyle(fontSize: t.size * 0.56),
                ),
              ),
            ),
          ),
        );
  }

  Widget _popView(_Pop p, Size box) {
    return Positioned(
        left: p.x * box.width - 30,
        top: p.y * box.height + p.dy,
        child: Opacity(
          opacity: (p.life / 0.7).clamp(0.0, 1.0),
          child: Text(
            p.label,
            style: flatCairo(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: const Color(0xFFFFD84D),
            ),
          ),
        ),
      );
  }

  Widget _card({required List<Widget> children}) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 26),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(24),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }

  Widget _startCard() {
    return _card(
      children: <Widget>[
        Text(
          'فرفوش جعان',
          style: flatCairo(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'دوس على الأكل قبل ما يقع. كل لقمة عملة، والكومبو بيدي زيادة.',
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
            onPressed: _start,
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
    );
  }

  Widget _resultCard() {
    final n = coins;
    return _card(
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
            const ShlaCoin(size: 26),
            const SizedBox(width: 8),
            Text(
              '+$n',
              style: flatCairo(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF1E9E52),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (_newRecord) ...<Widget>[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1C9),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  'نتيجة جديدة!',
                  style: flatCairo(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF8A5B00),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              'أفضل نتيجة: $_best',
              style: flatCairo(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: FlatColors.ink.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'لقمتين $n · أحسن كومبو $_bestCombo',
          style: flatCairo(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: FlatColors.ink.withValues(alpha: 0.6),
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
            onPressed: _claim,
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
          onPressed: _start,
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
    );
  }
}

class _Pop {
  _Pop({required this.x, required this.y, required this.label});
  final double x;
  final double y;
  final String label;
  double dy = 0;
  double life = 0.7;
}
