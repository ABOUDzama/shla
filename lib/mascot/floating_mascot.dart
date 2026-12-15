import 'dart:math';
import 'package:shella/widgets/mascot_fx.dart';

import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import 'mascot_controller.dart';
import 'mascot_hero.dart';
import 'farfoush_rig.dart';

/// فرفوش عايم فوق التطبيق: صغير، بيتحرك لفوق ولتحت بهدوء، وثابت في كل
/// الشاشات. الضغط على جسمه بس هو اللي بيلعب ردة فعل، والباقي بيعدي للشاشة.
class FloatingMascot extends StatefulWidget {
  /// ارتفاع فرفوش بالبكسل المنطقي. صغير عن قصد.
  final double size;

  const FloatingMascot({super.key, this.size = 100});

  @override
  State<FloatingMascot> createState() => _FloatingMascotState();
}

class _FloatingMascotState extends State<FloatingMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bob;
  final Random _rng = Random();
  int _reactionIndex = 0;

  @override
  void initState() {
    super.initState();
    // عوم بطيء: دورة كل ٢.٦ ثانية، مسافة ٤ بكسل، ميسّاة من الطرفين.
    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  void _tap() {
    // كل لمسة بتبدأ بظهور مفاجئ خفيف، وبعدها رد فعل مختلف عشان ميبقاش
    // نفس الحركة كل مرة.
    if (_reactionIndex % 3 == 0) {
      MascotController.instance.onTapHello();
      fireMascotFx(MascotFx.sparkles);
    } else {
      switch (_reactionIndex % 3) {
        case 1:
          MascotController.instance.onGreetLean();
        default:
          MascotController.instance.onFriendJoined();
      }
    }
    _reactionIndex++;
    if (_rng.nextInt(10) == 0) {
      MascotController.instance.onLongWait();
      fireMascotFx(MascotFx.zzz);
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.size;
    final width = height; // the frame player is square
    return AnimatedBuilder(
      animation: _bob,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_bob.value);
        return Transform.translate(
          offset: Offset(0, -4 + 8 * t),
          child: child,
        );
      },
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // the mascot he approved: complete frames, nothing cut
            IgnorePointer(child: FarfoushRig(size: height, expression: 'idle')),
            // منطقة اللمس = جسم فرفوش بس، مش الصندوق كله.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _tap,
              child: SizedBox(
                width: width * 0.52,
                height: height * 0.58,
                child: const ColoredBox(color: Color(0x00000000)),
              ),
            ),
            // فقاعة الكلام: بتظهر لما فرفوش يعلّق (فوز، سلسلة، صندوق…)،
            // وبتكبر ناحية الشمال عشان تفضل على الشاشة وهو واقف على اليمين.
            Positioned(
              right: 0,
              bottom: height * 0.74,
              child: AnimatedBuilder(
                animation: MascotController.instance,
                builder: (context, _) {
                  final line = MascotController.instance.line;
                  return IgnorePointer(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.9, end: 1).animate(anim),
                          alignment: Alignment.bottomRight,
                          child: child,
                        ),
                      ),
                      child: line == null
                          ? const SizedBox.shrink()
                          : ConstrainedBox(
                              key: ValueKey<String>(line),
                              constraints: const BoxConstraints(maxWidth: 168),
                              child: MascotBubble(text: line),
                            ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// بيتقفل لما شاشة يكون فيها زرار سفلي، عشان فرفوش ميقفش على زرار أبداً.
final ValueNotifier<bool> floatingMascotHidden = ValueNotifier<bool>(false);

/// فرفوش العايم بيظهر في تابين بس (الهوم/الألعاب). أي تاب تاني (شلتي،
/// أونلاين، بلوتوث، الكأس، الترتيب، ١٢٣٤) بيقفلها الشاشة نفسها.
///
/// الافتراضي مفتوح عشان الشاشات اللي بتحط الطبقة لوحدها في الاختبار/التصوير
/// تفضل شغالة زي ما هي، والهوم هو اللي بيقفلها على التابات التانية.
final ValueNotifier<bool> floatingMascotTabAllowed = ValueNotifier<bool>(true);

/// عمق الـNavigator: ١ = الهوم لوحده. أي شاشة مفتوحة فوقه (كويز، إعدادات،
/// متجر، شات، نافذة) بتخلي فرفوش يختفي، عشان مايبقاش عايم فوق شاشة مش بتاعته.
final ValueNotifier<int> floatingMascotRouteDepth = ValueNotifier<int>(1);

/// بيتسجّل في MaterialApp.builder ويعدّ الشاشات المفتوحة.
class FloatingMascotRouteObserver extends NavigatorObserver {
  int _depth = 0;

  void _set(int v) {
    _depth = v < 1 ? 1 : v;
    floatingMascotRouteDepth.value = _depth;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _set(_depth + 1);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _set(_depth - 1);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _set(_depth - 1);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {}
}

/// شاشات الألعاب فيها زرار سفلي، ففرفوش بيتخبى فيها بدل ما يقف على الزرار.
class HidesFloatingMascot extends StatefulWidget {
  final Widget child;

  const HidesFloatingMascot({super.key, required this.child});

  @override
  State<HidesFloatingMascot> createState() => _HidesFloatingMascotState();
}

class _HidesFloatingMascotState extends State<HidesFloatingMascot> {
  @override
  void initState() {
    super.initState();
    // بعد الفريم، عشان الإخطار ميجيش وسط البناء
    WidgetsBinding.instance.addPostFrameCallback((_) {
      floatingMascotHidden.value = true;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      floatingMascotHidden.value = false;
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// طبقة فرفوش العايم فوق التطبيق كله. فرفوش بيقف فوق البار السفلي، المستخدم
/// يقدر يسحبه لأي مكان ويسيبه مثبت هناك، ومكانه بيتحفظ فيعمل بعد إعادة الفتح.
class FloatingMascotLayer extends StatefulWidget {
  final Widget child;
  final double size;

  /// ارتفاع البار السفلي اللي فرفوش بيقف فوقه.
  final double bottomReserve;

  const FloatingMascotLayer({
    super.key,
    required this.child,
    this.size = 100,
    this.bottomReserve = 92,
  });

  @override
  State<FloatingMascotLayer> createState() => _FloatingMascotLayerState();
}

class _FloatingMascotLayerState extends State<FloatingMascotLayer> {
  /// المكان المحفوظ كنسبة (٠..١) من المساحة اللي فرفوش يقدر يتحرك فيها.
  double? _fx;
  double? _fy;

  static const double _edge = 6;      // مسافة أمان من حواف الشاشة
  // الريشة ممكن ترسم شوية تحت صندوق فرفوش، فبنحجز هامش عشان أقدامه
  // تفضل فوق البار والسيف إيريا مهما كان حجمه.
  static const double _overhang = 0.14;
  static const double _aspect = 356 / 464;

  @override
  void initState() {
    super.initState();
    _fx = SettingsService.mascotPosX;
    _fy = SettingsService.mascotPosY;
  }

  void _save(BoxConstraints c) {
    final maxX = (c.maxWidth - widget.size * _aspect - _edge * 2).clamp(1.0, 1e6);
    final maxY = (c.maxHeight -
            widget.bottomReserve -
            widget.size * (1 + _overhang) -
            _edge * 2)
        .clamp(1.0, 1e6);
    final x = ((_fx ?? 0) * maxX).clamp(0.0, maxX) / maxX;
    final y = ((_fy ?? 0) * maxY).clamp(0.0, maxY) / maxY;
    _fx = x;
    _fy = y;
    SettingsService.setMascotPos(x, y);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, c) {
              final w = widget.size * _aspect;
              final h = widget.size;
              final maxX = (c.maxWidth - w - _edge * 2).clamp(0.0, 1e6);
              final maxY = (c.maxHeight -
                      widget.bottomReserve -
                      h * (1 + _overhang) -
                      _edge * 2)
                  .clamp(0.0, 1e6);
              // الافتراضي: الشمال فوق البار السفلي. بعد السحب: النسبة المحفوظة.
              final left = _fx == null ? 10.0 : _edge + _fx! * maxX;
              final top = _fy == null
                  ? (c.maxHeight - widget.bottomReserve - h * (1 + _overhang))
                      .clamp(_edge, 1e6)
                  : _edge + _fy! * maxY;
              return ValueListenableBuilder<bool>(
                valueListenable: floatingMascotHidden,
                builder: (context, hidden, _) {
                  if (hidden) return const SizedBox.shrink();
                  return Stack(
                    children: [
                      Positioned(
                        left: left,
                        top: top,
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onPanStart: (_) {},
                          onPanUpdate: (d) => setState(() {
                            final nl = (left + d.delta.dx)
                                .clamp(_edge, _edge + maxX);
                            final nt =
                                (top + d.delta.dy).clamp(_edge, _edge + maxY);
                            _fx = maxX <= 0 ? 0 : (nl - _edge) / maxX;
                            _fy = maxY <= 0 ? 0 : (nt - _edge) / maxY;
                          }),
                          onPanEnd: (_) => _save(c),
                          child: Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              FloatingMascot(size: widget.size),
                              Positioned.fill(
                                child: OverflowBox(
                                  maxWidth: widget.size * 2.4,
                                  maxHeight: widget.size * 2.4,
                                  child: MascotFxHost(size: widget.size * 2.4),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
