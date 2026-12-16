import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/audio_service.dart';
import '../widgets/mascot_fx.dart';
import 'farfoush_rig.dart';
import 'floating_mascot.dart';
import 'mascot_controller.dart';
import 'mascot_perches.dart';

/// ارتفاع الشريط المحجوز القديم (٩٦). اتشال بقرار عبود: زقزوق بيطير حر
/// ويعدّي على الكروت، فالثابت ده سايب للاختبارات بس ومش مستخدم في التطبيق.
const double kFloatingMascotBand = 96;

/// زقزوق (Zaqzouq) الطاير فوق التطبيق كله — الاسم الرسمي من عبود، ١٦ ديسمبر.
///
/// الدورة اللي هو بيعملها: يطير مسافة قصيرة، يقف على حافة كارت (أقدامه على
/// الخط)، يعمل حركات شوية (وقوف، تعبير، غمزة)، وبعدها يطير لكارت تاني —
/// مش نفس الكارت مرتين ورا بعض.
///
/// كل الحركة ميسّاة، مفيش حركة خطية. ومش بياخد أي لمسة: أي كارت تحته بيفتح
/// عادي، لأنه IgnorePointer.
/// زقزوق: الماسكوت الصغير اللي بيطير حر في الرئيسية وتاب ١٢٣٤، بينزل على
/// الأرض يحفر ويرجع يطير. (الاسم الرسمي من عبود، ١٦ ديسمبر.)
class DriftingMascotLayer extends StatefulWidget {
  final Widget child;

  /// ارتفاع فرفوش بالبكسل المنطقي.
  final double size;

  /// ممنوع يقف فوق الخط ده (هيدر الشاشة).
  final double topReserve;

  /// ممنوع ينزل تحت الخط ده (البار السفلي والسيف إيريا).
  final double bottomReserve;

  /// شريط محجوز فوق البار السفلي. لو أكبر من صفر، فرفوش بيتحرك جواه بس
  /// (أفقي كامل، رأسي محدود)، فمستحيل يغطي كارت أو نص.
  final double bandHeight;

  /// مكان ثابت للطير (للتصوير والاختبار بس): بيوقف دورة الطيران ويحطّه هنا،
  /// عشان لقطة تفاعل تبقى على إحداثيات معروفة. فاضي في التطبيق العادي.
  final Offset? fixedPos;

  const DriftingMascotLayer({
    super.key,
    required this.child,
    this.size = 88,
    this.topReserve = 112,
    this.bottomReserve = 118,
    this.bandHeight = 0,
    this.fixedPos,
  });

  @override
  State<DriftingMascotLayer> createState() => _DriftingMascotLayerState();
}

class _DriftingMascotLayerState extends State<DriftingMascotLayer>
    with TickerProviderStateMixin {
  final math.Random _rnd = math.Random(20261211);

  /// حركة الطيران من مكان لمكان.
  late final AnimationController _leg;

  /// عوم خفيف وهو واقف.
  late final AnimationController _bob;

  /// حيوان أرضي: بيدفن رجليه في الأرض ويحفر نبضة قصيرة، وبعدها يقف
  /// وينفّس، وبعدها يرجع يحفر — مش رفرفة مستمرة.
  bool _digging = false;
  Timer? _digTimer;
  int _hopsSinceDig = 0;
  int _hopsUntilDig = 3;

  Timer? _step;

  Offset? _pos;
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  bool _flying = false;

  /// الرحلة الحالية بتنتهي بحفرة على الأرض مش بوقوف على كارت.
  bool _nextIsDig = false;
  bool _mirror = false;
  /// طاير في مكانه (في الهوا مش على حافة كارت) وهو بيعمل حركات.
  bool _hovering = false;

  /// التعبير اللي بيعمله وهو واقف. idle = الوقوف العادي.
  String _expr = 'idle';

  /// رد فعل جاي من الماسكوت كونترولر (إجابة صح، خسارة، ملل). بيغلب دورة
  /// الحركة لحد ما وقته يخلص وبعدها بيرجع للعادي.
  Timer? _reactionTimer;
  bool _reacting = false;

  /// حالة الكونترولر ← تعبير من الفريمات المعتمدة.
  static const Map<MascotState, String> _reactionExpr = <MascotState, String>{
    MascotState.happy: 'laugh',
    MascotState.excited: 'party',
    MascotState.sad: 'sad',
    MascotState.sleepy: 'sleepy',
    MascotState.thinking: 'think',
    MascotState.bounce: 'hi',
    MascotState.sag: 'sad',
    MascotState.pop: 'wow',
    MascotState.tilt: 'ok',
    MascotState.lean: 'cool',
  };

  int _lastPerch = -1;

  /// عدّاد محاولات اختيار مكان: يمنع أي لفّ لا نهائي لو كل الحواف ممنوعة.
  int _targetTries = 0;

  /// إحداثيات الطبقة بالنسبة للشاشة، عشان مقارنة النصوص تبقى في نفس المساحة.
  Offset _origin = Offset.zero;

  /// مش بنرسم الطير قبل ما الصفحة تقولنا مناطق النصوص: أول كام فريم كان
  /// بيظهر فوق صورة الشلة قبل ما أي منطقة تتسجّل.
  bool _ready = false;

  // ---- لمس فرفوش: ضرب، دوخة، مسك وإفلات -------------------------------------
  // كان IgnorePointer خالص: أي لمسة بتعدي عليه لكارت تحته. بقى كائن حي:
  // دوسة = ضربة، تلات دوسات ورا بعض = دوخة، مسك وسحب = يتبع الإصبع، إفلات = ينزل
  // ويرتد ويرجع لدورته.
  late final AnimationController _punch;
  late final AnimationController _dizzy;
  late final AnimationController _fall;

  /// مقاومة المسك: بيرفرف ويحاول يفلت طول ما هو في الإيد.
  late final AnimationController _squirm;
  bool _held = false;
  Offset? _holdPos;
  Offset _fallFrom = Offset.zero;
  Offset _fallTo = Offset.zero;
  double _tilt = 0;
  int _taps = 0;
  DateTime _tapWindow = DateTime.fromMillisecondsSinceEpoch(0);
  /// انفجار صغير حوالين فرفوش مع كل ضربة/دوخة، واتجاه الضربة عشان يندفع ناحية
  /// اللمسة بدل ما يتنفض في مكانه.
  MascotFx? _fx;
  int _fxGen = 0;
  double _lungeX = 0;
  double _lungeY = 0;

  static const List<String> _performSet = <String>[
    'hi',
    'ok',
    'laugh',
    'think',
    'wow',
    'cool',
  ];

  static const double _edge = 6;

  @override
  void initState() {
    super.initState();
    _leg = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..addListener(() {
      final t = Curves.easeInOutCubic.transform(_leg.value);
      setState(() => _pos = Offset.lerp(_from, _to, t));
    });
    _leg.addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      setState(() => _flying = false);
      if (_nextIsDig) {
        _nextIsDig = false;
        _startDigging();
      } else {
        _perform();
      }
    });
    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat(reverse: true);
    _punch = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _dizzy = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    );
    _squirm = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _fall = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..addListener(() {
      final t = Curves.bounceOut.transform(_fall.value);
      setState(() => _pos = Offset.lerp(_fallFrom, _fallTo, t));
    });
    _fall.addStatusListener((st) {
      if (st == AnimationStatus.completed && mounted && widget.fixedPos == null) {
        _flyToNextPerch();
      }
    });
    MascotController.instance.addListener(_onMascotState);
    if (widget.fixedPos == null) {
      // مهلة صغيرة: الصفحة اللي تحته بتنشر مناطق «ممنوع الوقوف عليها» في
      // أول فريم، ولو الطير اختار مكانه قبلها بيقف فوق كلام.
      _step = Timer(const Duration(milliseconds: 350), () {
        if (!mounted) return;
        // مش بنظهر غير لما الصفحة تكون نشرت مناطق النصوص: قبل كده الصورة
        // الكبيرة لسه من غير ارتفاع، فأي مكان يبان فاضي وهو مش فاضي.
        void show() {
          if (!mounted || _ready) return;
          // المكان المبدئي اتحسب قبل ما الصفحة تنشر نصوصها: نعيد حسابه
          // مرة واحدة دلوقتي، وإلا الطير يفضل واقف على صورة/نص.
          final avoid = MascotPerches.localAvoid(_origin);
          final p0 = _pos;
          if (p0 != null && avoid.isNotEmpty) {
            final box = context.findRenderObject() as RenderBox?;
            final w = box?.size.width ?? 0;
            final h = box?.size.height ?? 0;
            _pos = MascotPerches.nudgeClearIn(
                  avoid,
                  p0,
                  Size(widget.size, widget.size),
                  minY: widget.bandHeight > 0
                      ? math.max(widget.topReserve,
                          h - widget.bottomReserve - widget.bandHeight)
                      : widget.topReserve,
                  maxY: h - widget.bottomReserve,
                  maxX: w,
                ) ??
                p0;
          }
          setState(() => _ready = true);
          _flyToNextPerch();
        }

        if (MascotPerches.avoid.value.isNotEmpty) {
          show();
        } else {
          Timer(const Duration(milliseconds: 500), show);
        }
      });
    }
  }

  /// رد الفعل بيوصل من أي شاشة (إجابة، نتيجة ماتش، ملل) وبيتترجم لتعبير.
  void _onMascotState() {
    if (!mounted) return;
    final state = MascotController.instance.state;
    final expr = _reactionExpr[state];
    _reactionTimer?.cancel();
    if (expr == null) {
      if (_reacting) {
        setState(() {
          _reacting = false;
          _expr = 'idle';
        });
      }
      return;
    }
    setState(() {
      _reacting = true;
      _expr = expr;
    });
    _reactionTimer = Timer(state.hold, () {
      if (!mounted) return;
      setState(() {
        _reacting = false;
        _expr = 'idle';
      });
    });
  }

  @override
  void dispose() {
    MascotController.instance.removeListener(_onMascotState);
    _reactionTimer?.cancel();
    _step?.cancel();
    _digTimer?.cancel();
    _leg.stop();
    _bob.stop();
    _punch.stop();
    _dizzy.stop();
    _fall.stop();
    _squirm.stop();
    _squirm.dispose();
    _leg.dispose();
    _bob.dispose();
    _punch.dispose();
    _dizzy.dispose();
    _fall.dispose();
    MascotPerches.lastPlaced.value = null;
    super.dispose();
  }

  Size get _screen {
    final box = context.findRenderObject() as RenderBox?;
    return box?.size ?? const Size(430, 932);
  }

  /// نقطة الوقوف على حافة كارت: أقدامه على خط الكارت العلوي، والكارت
  /// نفسه هو اللي بيحدد المكان.
  /// المكان الجاي: نقطة عشوائية في المنطقة الآمنة، لكن مترجّحة ناحية حواف
  /// الكروت لأن الوقوف على حافة كارت أحلى شكل. لو النقطة اللي وقعت مش على
  /// حافة كارت، بيقف في الهوا ويعمل حركاته هناك.
  Offset? _nextTarget() {
    // قياس جديد للحظتها، مش رقم من أول تحميل.
    MascotPerches.remeasure?.call();
    final s = _screen;
    final maxX = math.max(_edge, s.width - widget.size - _edge);
    // الطول الكامل للسبريت لازم يفضل فوق البار، مش نقطة البداية بس.
    final maxY = math.max(
      widget.topReserve,
      s.height - widget.bottomReserve - widget.size,
    );
    if (widget.bandHeight > 0) {
      // شريط محجوز: الطول بيتحدد بالشريط، والعرض كامل. مفيش وقوف على كروت،
      // وواقف على الأرض (وضع الوقوف) مش بيرفرف في الهوا.
      _hovering = false;
      final minY = math.max(
        widget.topReserve,
        s.height - widget.bottomReserve - widget.bandHeight,
      );
      final top = math.max(minY, maxY);
      if (FarfoushRig.isGroundSkin(FarfoushRig.skin)) {
        // أرجله على خط الأرض في آخر الشريط، والحركة أفقية بس.
        return Offset(_edge + _rnd.nextDouble() * (maxX - _edge), top);
      }
      final avoid = MascotPerches.localAvoid(_origin);
      for (var i = 0; i < 16; i++) {
        final x = _edge + _rnd.nextDouble() * (maxX - _edge);
        final y = minY + _rnd.nextDouble() * (top - minY);
        final rect = Offset(x, y) & Size(widget.size, widget.size);
        if (!avoid.any((r) => r.overlaps(rect))) return Offset(x, y);
      }
      return Offset(_edge + _rnd.nextDouble() * (maxX - _edge), top);
    }
    final pts = MascotPerches.points.value;
    final edgeBias = _rnd.nextDouble() < 0.7 && pts.isNotEmpty;
    if (edgeBias) {
      final usable = <int>[];
      for (var i = 0; i < pts.length; i++) {
        if (i != _lastPerch) usable.add(i);
      }
      if (usable.isEmpty) {
        usable.addAll(List<int>.generate(pts.length, (i) => i));
      }
      final i = usable[_rnd.nextInt(usable.length)];
      _lastPerch = i;
      final p = pts[i];
      _hovering = false;
      final x = (p.dx - widget.size / 2).clamp(_edge, maxX);
      final y = (p.dy - widget.size + 5).clamp(widget.topReserve, maxY);
      final rect = Offset(x, y) & Size(widget.size, widget.size);
      if (_targetTries < 6 &&
          MascotPerches.localAvoid(_origin).any((r) => r.overlaps(rect))) {
        // الحافة دي فوق كلام: يجرّب حافة تانية، وبعد ٦ محاولات يعوّم.
        _targetTries++;
        final next = _nextTarget();
        _targetTries = 0;
        return next;
      }
      return Offset(x.toDouble(), y.toDouble());
    }
    // نقطة عشوائية في عمود المحتوى كله بين الهيدر والبار. صورة الشلة وصف
    // الباكات مسموحين: هو عايزه عايم فوق كل حاجة، واللي بيتجنبه بس الحاجات
    // اللي فيها زرار.
    _hovering = true;
    // نقطة عايمة، لكن مش فوق كارت فيه كلام: أي نقطة جسم الطير فيها يقطع
    // منطقة ممنوعة بتترمي، وبنجرّب كذا نقطة قبل ما نستسلم.
    final avoid = MascotPerches.localAvoid(_origin);
    Offset? fallback;
    for (var i = 0; i < 14; i++) {
      final x = _edge + _rnd.nextDouble() * (maxX - _edge);
      final y = widget.topReserve +
          _rnd.nextDouble() * (maxY - widget.topReserve);
      final rect = Offset(x, y) & Size(widget.size, widget.size);
      fallback ??= Offset(x, y);
      if (!avoid.any((r) => r.overlaps(rect))) return Offset(x, y);
    }
    return fallback;
  }

  void _flyToNextPerch() {
    _step?.cancel();
    final target = _nextTarget();
    if (target == null) {
      // مفيش كروت متاحة (شاشة تانية مثلًا): يفضل عايم في الهامش.
      _step = Timer(const Duration(milliseconds: 900), () {
        if (mounted) _flyToNextPerch();
      });
      return;
    }
    _from = _pos ?? target;
    _to = target;
    _mirror = _to.dx < _from.dx;
    final dist = (_to - _from).distance;
    _leg.duration = Duration(
      milliseconds: (700 + dist * 1.1).clamp(700, 1600).round(),
    );
    setState(() {
      _flying = true;
      _expr = 'idle';
    });
    _leg.forward(from: 0);
  }

  /// وهو واقف: تعبير، وقفة، تعبير تاني، وبعدها طلعة جديدة.
  void _perform() {
    _step?.cancel();
    if (_reacting) {
      // في رد فعل شغال: نسيب التعبير بتاعه، وبعد ما يخلص نكمل الدورة.
      _step = Timer(const Duration(milliseconds: 900), () {
        if (mounted) _perform();
      });
      return;
    }
    final first = _performSet[_rnd.nextInt(_performSet.length)];
    var second = _performSet[_rnd.nextInt(_performSet.length)];
    if (second == first) second = _performSet[(1 + _rnd.nextInt(4)) % _performSet.length];
    setState(() => _expr = first);
    _step = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      setState(() => _expr = 'idle');
      _step = Timer(const Duration(milliseconds: 800), () {
        if (!mounted) return;
        setState(() => _expr = second);
        _step = Timer(const Duration(milliseconds: 1000), () {
          if (!mounted) return;
          setState(() => _expr = 'idle');
          _step = Timer(const Duration(milliseconds: 900), () {
            if (!mounted) return;
            _hopsSinceDig++;
            if (_hopsSinceDig >= _hopsUntilDig) {
              _digOnGround();
            } else {
              _flyToNextPerch();
            }
          });
        });
      });
    });
  }

  /// نقطة الأرض: آخر مساحة المحتوى فوق البار السفلي، أرجله على الخط.
  Offset _groundSpot() {
    final s = _screen;
    final maxX = math.max(_edge, s.width - widget.size - _edge);
    final y = s.height - widget.bottomReserve - widget.size;
    final avoid = MascotPerches.localAvoid(_origin);
    for (var i = 0; i < 12; i++) {
      final x = _edge + _rnd.nextDouble() * (maxX - _edge);
      final rect = Offset(x, y) & Size(widget.size, widget.size);
      if (!avoid.any((r) => r.overlaps(rect))) return Offset(x, y);
    }
    return Offset(_edge + _rnd.nextDouble() * (maxX - _edge), y);
  }

  /// ينزل على الأرض ويحفر نبضتين، وبعدها يطير تاني.
  void _digOnGround() {
    _step?.cancel();
    final target = _groundSpot();
    _from = _pos ?? target;
    _to = target;
    _mirror = _to.dx < _from.dx;
    _nextIsDig = true;
    _leg.duration = Duration(
      milliseconds: (700 + (_to - _from).distance * 1.1).clamp(700, 1600).round(),
    );
    setState(() {
      _flying = true;
      _hovering = false;
      _expr = 'idle';
    });
    _leg.forward(from: 0);
  }

  void _startDigging() {
    _hopsSinceDig = 0;
    _hopsUntilDig = 2 + _rnd.nextInt(3);
    setState(() => _digging = true);
    final hold = 2400 + _rnd.nextInt(800);
    _digTimer = Timer(Duration(milliseconds: hold), () {
      if (!mounted) return;
      setState(() => _digging = false);
      // لحظة صغيرة على الأرض قبل ما يطير.
      _digTimer = Timer(const Duration(milliseconds: 260), () {
        if (!mounted) return;
        _flyToNextPerch();
      });
    });
  }

  /// دوسة: ضربة سريعة لقدام.
  void _tapMascot() {
    final now = DateTime.now();
    if (now.difference(_tapWindow).inMilliseconds > 1300) {
      _taps = 0;
      _tapWindow = now;
    }
    _taps++;
    if (_taps >= 3 && !_dizzy.isAnimating) {
      _taps = 0;
      _dizzy.forward(from: 0);
      AudioService.playTick();
      setState(() {
        _expr = 'wow';
        _fx = MascotFx.stars;
        _fxGen++;
      });
      Timer(const Duration(milliseconds: 1750), () {
        if (mounted) setState(() => _expr = 'idle');
      });
      return;
    }
    AudioService.playClick();
    setState(() {
      _fx = MascotFx.anger;
      _fxGen++;
      _lungeX = 0;
      _lungeY = -6;
    });
    _punch.forward(from: 0);
  }

  void _grab(Offset global) {
    if (_pos == null) return;
    _step?.cancel();
    _leg.stop();
    _fall.stop();
    _dizzy.stop();
    if (!_squirm.isAnimating) _squirm.repeat();
    setState(() {
      _held = true;
      _holdPos = global;
    });
  }

  void _dragTo(Offset global) {
    if (!_held) return;
    setState(() {
      final prev = _holdPos ?? global;
      _tilt = ((global.dx - prev.dx) * 3.0 + _tilt * 0.6).clamp(-18.0, 18.0);
      _holdPos = global;
      // مكانه الحقيقي بيتحرك مع الإصبع، عشان الإفلات مايعملش نقلة.
      _pos = Offset(global.dx - widget.size / 2, global.dy - widget.size / 2);
    });
  }

  void _release() {
    if (!_held) return;
    _squirm.stop();
    final box = context.findRenderObject() as RenderBox?;
    final size = box?.size ?? const Size(360, 720);
    final p = _pos ?? Offset.zero;
    final restY = (p.dy).clamp(
      widget.topReserve.toDouble(),
      size.height - widget.bottomReserve - widget.size,
    );
    _fallFrom = p;
    _fallTo = Offset(p.dx.clamp(6.0, size.width - widget.size - 6), restY);
    setState(() {
      _held = false;
      _tilt = 0;
    });
    // لحظة التحرر: نطة قصيرة لفوق مع رفرفة سريعة قبل ما يرجع لدورته.
    _punch.forward(from: 0);
    _fall.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final rb = context.findRenderObject() as RenderBox?;
        if (rb != null && rb.hasSize) _origin = rb.localToGlobal(Offset.zero);
        // أول خط مسموح للطير: في وضع الشريط المحجوز هو سقف الشريط.
        final double minY = widget.bandHeight > 0
            ? math.max(widget.topReserve,
                c.maxHeight - widget.bottomReserve - widget.bandHeight)
            : widget.topReserve;
        if (widget.fixedPos != null) {
          _pos = widget.fixedPos;
        } else if (_pos == null && c.maxWidth > 0) {
          // أول ظهور: في الهامش، وبعد أول فريم بيطير لأول كارت. لو الهامش
          // نفسه فوق صورة أو نص، بناخد أقرب مكان فاضي.
          final start = Offset(c.maxWidth * 0.06, widget.topReserve + 40);
          _pos = MascotPerches.nudgeClearIn(
                MascotPerches.localAvoid(_origin),
                start,
                Size(widget.size, widget.size),
                minY: minY,
                maxY: c.maxHeight - widget.bottomReserve,
                maxX: c.maxWidth,
              ) ??
              start;
        }
        final pos = _pos;
        return Stack(
          children: [
            Positioned.fill(child: widget.child),
            if (pos != null)
              ListenableBuilder(
                listenable: Listenable.merge(<Listenable>[
                  floatingMascotHidden,
                  floatingMascotTabAllowed,
                  floatingMascotRouteDepth,
                ]),
                builder: (context, _) {
                  // مكانه المحدد: تاب الألعاب/الهوم بس، وأول ما تتفتح أي
                  // شاشة فوقه بيختفي تماماً.
                  final onScreen = floatingMascotTabAllowed.value &&
                      floatingMascotRouteDepth.value <= 1 &&
                      !floatingMascotHidden.value;
                  if (!onScreen || !_ready) return const SizedBox.shrink();
                  // شبكة أمان أخيرة قبل الرسم: لو المكان الحالي بيقطع أي
                  // نص، بنرفعه لفوق لحد ما يبقى فاضي. الاختيار نفسه بيحاول
                  // يتجنب النصوص، وده بيمنع أي حالة شاذة توصل للشاشة.
                  final localAvoid = MascotPerches.localAvoid(_origin);
                  // لو مفيش مكان فاضي حوالين المكان الحالي، بندور من زاوية
                  // تانية (تحت على اليمين) قبل ما نفكر نستخبى. الاستخباء آخر
                  // حل: الطير الغايب أسوأ من الطير اللي اتحرك شوية.
                  final spot = Size(widget.size, widget.size);
                  // وهو نازل يحفر (أو بيحفر) مفيش «مكان ممنوع»: عبود عايزه
                  // يعدّي على الكروت وينزل على الأرض زي ما هو.
                  final onGround = _digging || _nextIsDig;
                  final safePos = (_held || onGround)
                      ? pos
                      : (MascotPerches.nudgeClearIn(
                            localAvoid,
                            pos,
                            spot,
                            minY: minY,
                            maxY: c.maxHeight - widget.bottomReserve,
                            maxX: c.maxWidth,
                          ) ??
                          MascotPerches.nudgeClearIn(
                            localAvoid,
                            Offset(
                              math.max(6.0, c.maxWidth - widget.size - 10),
                              math.max(
                                widget.topReserve,
                                c.maxHeight - widget.bottomReserve - widget.size,
                              ),
                            ),
                            spot,
                            minY: minY,
                            maxY: c.maxHeight - widget.bottomReserve,
                            maxX: c.maxWidth,
                          ));
                  // بنسجّل المكان بإحداثيات الشاشة، عشان الاختبار يقدر
                  // يقارنه بمناطق النصوص المسجّلة زي ما هي.
                  if (safePos != null) {
                    MascotPerches.lastPlaced.value =
                        (safePos & Size(widget.size, widget.size))
                            .shift(_origin);
                  }
                  if (safePos == null && !_held) {
                    // مفيش مكان فاضي خالص: نستخبى بدل ما نغطي كلام.
                    MascotPerches.lastPlaced.value = null;
                    return const SizedBox.shrink();
                  }
                  final held = _holdPos;
                  final left = held != null
                      ? held.dx - widget.size / 2
                      : safePos!.dx;
                  final top = held != null
                      ? held.dy - widget.size / 2
                      : safePos!.dy +
                          (_flying ||
                                  _held ||
                                  FarfoushRig.isGroundSkin(FarfoushRig.skin)
                              ? 0
                              : _bob.value * 4);
                  return Positioned(
                    left: left,
                    top: top,
                    child: SizedBox(
                      width: widget.size,
                      height: widget.size,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          // الرسمة نفسها ما بتاخدش لمس: أي دوسة عليها لازم
                          // توصل للي تحتها كمان (سكرول أو كارت).
                          IgnorePointer(
                            child: AnimatedBuilder(
                              animation: Listenable.merge([
                                _punch,
                                _dizzy,
                                _squirm,
                              ]),
                              builder: (context, child) {
                                final punch =
                                    math.sin(_punch.value * math.pi);
                                final dt = _dizzy.value;
                                final wobble =
                                    math.sin(dt * math.pi * 6) * 0.30 * (1 - dt);
                                final scaleX =
                                    (1 + punch * 0.16) * (_held ? 1.06 : 1);
                                final scaleY =
                                    (1 - punch * 0.12) * (_held ? 0.94 : 1);
                                // وهو في الإيد: بيرفرف ويلوي ويحاول يشد
                                // ناحية بره الإيد، مش بيستسلم في مكانه.
                                final squirmT = _squirm.value * math.pi * 2;
                                final kick = _held ? math.sin(squirmT) : 0.0;
                                return Transform.translate(
                                  offset: Offset(
                                    _lungeX * punch + kick * 3.5,
                                    _lungeY * punch +
                                        (_held ? math.sin(squirmT * 2) * 2 : 0),
                                  ),
                                  child: Transform.rotate(
                                    angle: wobble +
                                        (_tilt * math.pi / 180) +
                                        (_held ? kick * 0.075 : 0),
                                    child: Transform.scale(
                                      scaleX: (_mirror ? -1 : 1) * scaleX,
                                      scaleY: scaleY,
                                      child: child,
                                    ),
                                  ),
                                );
                              },
                              child: Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.center,
                                children: [
                                  // ظل على الأرض تحت رجليه: من غيره الشخصية
                                  // بتبان ملزوقة في الهوا مهما كان مكانها.
                                  Positioned(
                                    bottom: widget.size * 0.055,
                                    child: IgnorePointer(
                                      child: Container(
                                        width: widget.size * 0.62,
                                        height: widget.size * 0.13,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.all(
                                            Radius.elliptical(
                                              widget.size * 0.28,
                                              widget.size * 0.06,
                                            ),
                                          ),
                                          gradient: RadialGradient(
                                            colors: <Color>[
                                              Colors.black.withValues(alpha: 0.34),
                                              Colors.black.withValues(alpha: 0.0),
                                            ],
                                            stops: const <double>[0.15, 1.0],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  AnimatedBuilder(
                                    animation: _bob,
                                    builder: (context, _) =>
                                    ValueListenableBuilder<String>(
                                    valueListenable: FarfoushRig.skinNotifier,
                                    builder: (context, skin, __) => FarfoushRig(
                                    key: ValueKey<String>('drift_rig_$skin'),
                                    size: widget.size,
                                    // الحيوان الأرضي بيلعب نبضة الحفر وهو
                                    // واقف على الأرض، مش بيرفرف في الهوا.
                                    // الحيوان الأرضي بيحفر وهو واقف على حافة
                                    // كارت بس؛ وهو عايم في الهوا بيقف عادي.
                                    // على الأرض: فريمات الحفر (زقزوق) أو حفر
                                    // الحيوان الأرضي (fl_*) — مش رفرفة.
                                    digging: _digging,
                                    flying: _digging
                                        ? false
                                        : (FarfoushRig.isGroundSkin(skin)
                                            ? (!_held && _flying)
                                            : _flying || _hovering || _held),
                                    expression: _expr,
                                    blink: !_flying &&
                                        !_held &&
                                        !FarfoushRig.isGroundSkin(skin),
                              // ممسوك: فريمات الخوف (رفرفة + لوي + رفس +
                              // لحظة تجمّد) بدل الطيران الهادي.
                                    ),
                                  )),
                                  if (_fx != null)
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: MascotFxOverlay(
                                          key: ValueKey<int>(_fxGen),
                                          fx: _fx!,
                                          mascotHeight: widget.size,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          // منطقة اللمس: جسم الطير بس، وطفلها مش بياخد hit
                          // (SizedBox فاضي) فالسحب بيوصل للسكرول تحتها.
                          Positioned(
                            left: widget.size * 0.16,
                            top: widget.size * 0.10,
                            width: widget.size * 0.68,
                            height: widget.size * 0.76,
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              // المسك بيبدأ لحظة ما الصباع ينزل، مش بعد
                              // long-press: الإحساس لازم يبقى فوري.
                              onTapDown: (d) => _grab(d.globalPosition),
                              onTapUp: (_) => _release(),
                              onTapCancel: _release,
                              onTap: _tapMascot,
                              onLongPressStart: (d) => _grab(d.globalPosition),
                              onLongPressMoveUpdate: (d) =>
                                  _dragTo(d.globalPosition),
                              onLongPressEnd: (_) => _release(),
                              onLongPressCancel: _release,
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
