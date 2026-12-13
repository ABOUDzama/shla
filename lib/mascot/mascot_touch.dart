import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/audio_service.dart';
import '../widgets/mascot_fx.dart';

/// فرفوش بيتلمس.
///
/// كان IgnorePointer: أي لمسة بتعدي لكارت تحته. الودجت دي بتلف أي رسمة لفرفوش
/// وتخليه كائن حي: دوسة = ضربة (اندفاع + سكواش + انفجار غضب)، تلات دوسات ورا
/// بعض = دوخة (ترنّح + نجوم)، مسك وسحب = يتبع الإصبع، إفلات = يرتد ويرجع.
///
/// مستقلة عن مكانه: الشاشة الرئيسية والاستوديو بيستخدموا نفس السلوك.
class MascotTouch extends StatefulWidget {
  const MascotTouch({
    super.key,
    required this.child,
    this.size = 88,
    this.onHoldChanged,
    this.enabled = true,
  });

  final Widget child;

  /// ارتفاع الرسمة، عشان حجم جزيئات الانفجار.
  final double size;

  /// بيتنادى لما يمسك/يسيب، عشان اللي حواليه يوقف حركته العادية.
  final ValueChanged<bool>? onHoldChanged;

  final bool enabled;

  @override
  State<MascotTouch> createState() => MascotTouchState();
}

class MascotTouchState extends State<MascotTouch>
    with TickerProviderStateMixin {
  late final AnimationController _punch;
  late final AnimationController _dizzy;
  /// ارتجاف المقاومة وهو ماسك (بيحاول يفلت من الإيد).
  late final AnimationController _flail;
  /// رجوعه لمكانه بعد الإفلات. كونترولر ثابت: إنشاء واحد جوّه الإفلات وتدميره
  /// في نفس اللحظة كان بيرمي assertion في الـlistener.
  late final AnimationController _return;
  Animation<double>? _returnAnim;
  Offset _returnFrom = Offset.zero;

  bool _held = false;
  Offset _drag = Offset.zero;
  double _tilt = 0;
  int _taps = 0;
  DateTime _tapWindow = DateTime.fromMillisecondsSinceEpoch(0);
  MascotFx? _fx;
  int _fxGen = 0;

  bool get isHeld => _held;

  @override
  void initState() {
    super.initState();
    _punch = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _dizzy = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    );
    _flail = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _return = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..addListener(() {
        final a = _returnAnim;
        if (a == null) return;
        setState(() => _drag = Offset.lerp(_returnFrom, Offset.zero, a.value)!);
      });
  }

  @override
  void dispose() {
    _punch.dispose();
    _dizzy.dispose();
    _flail.dispose();
    _return.dispose();
    super.dispose();
  }

  void _tap() {
    if (!widget.enabled) return;
    final now = DateTime.now();
    if (now.difference(_tapWindow).inMilliseconds > 1300) {
      _taps = 0;
      _tapWindow = now;
    }
    _taps++;
    if (_taps >= 3 && !_dizzy.isAnimating) {
      _taps = 0;
      AudioService.playTick();
      setState(() {
        _fx = MascotFx.stars;
        _fxGen++;
      });
      _dizzy.forward(from: 0);
      return;
    }
    AudioService.playClick();
    setState(() {
      _fx = MascotFx.anger;
      _fxGen++;
    });
    _punch.forward(from: 0);
  }

  void _grab(Offset global) {
    if (!widget.enabled) return;
    _punch.stop();
    _dizzy.stop();
    setState(() {
      _held = true;
      _drag = Offset.zero;
      _tilt = 0;
    });
    _flail.repeat();
    widget.onHoldChanged?.call(true);
  }

  void _move(Offset delta) {
    if (!_held) return;
    setState(() {
      _drag += delta;
      _tilt = (_tilt + delta.dx * 0.6).clamp(-18.0, 18.0);
    });
  }

  void _release() {
    if (!_held) return;
    setState(() {
      _held = false;
      _tilt = 0;
    });
    _flail.stop();
    widget.onHoldChanged?.call(false);
    // يرجع لمكانه على المسرح بحركة مرنة بدل ما يفضل مرمي في نص الشاشة.
    _returnFrom = _drag;
    _returnAnim = CurvedAnimation(parent: _return, curve: Curves.elasticOut);
    _return.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // الرسمة نفسها ما بتاخدش لمس، عشان أي حاجة تحتها (سكرول أو كارت)
          // تفضل شغالة في نفس اللحظة.
          IgnorePointer(
            child: AnimatedBuilder(
              animation: Listenable.merge([_punch, _dizzy, _flail]),
              builder: (context, child) {
                final punch = math.sin(_punch.value * math.pi);
                final dt = _dizzy.value;
                final wobble = math.sin(dt * math.pi * 6) * 0.30 * (1 - dt);
                final fl = _held
                    ? math.sin(_flail.value * math.pi * 2 * 6)
                    : 0.0;
                final fl2 = _held
                    ? math.cos(_flail.value * math.pi * 2 * 5)
                    : 0.0;
                return Transform.translate(
                  offset: _drag + Offset(fl * 2.2, -6 * punch + fl2 * 1.6),
                  child: Transform.rotate(
                    angle: wobble + _tilt * math.pi / 180,
                    child: Transform.scale(
                      scaleX: (1 + punch * 0.16) * (_held ? 1.06 : 1),
                      scaleY: (1 - punch * 0.12) * (_held ? 0.94 : 1),
                      child: child,
                    ),
                  ),
                );
              },
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  widget.child,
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
          // منطقة اللمس على جسم الطير بس، وطفلها مش بياخد hit فالسحب بيعدي.
          Positioned(
            left: widget.size * 0.16,
            top: widget.size * 0.10,
            width: widget.size * 0.68,
            height: widget.size * 0.76,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _tap,
              onLongPressStart: (d) => _grab(d.globalPosition),
              onLongPressMoveUpdate: (d) => _move(d.offsetFromOrigin - _drag),
              onLongPressEnd: (_) => _release(),
              onLongPressCancel: _release,
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}
