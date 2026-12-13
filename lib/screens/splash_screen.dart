import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../mascot/farfoush_rig.dart';
import '../theme/design_system.dart';
import '../theme/flat_theme.dart';

/// الافتتاحية: فرفوش بيطير، الاسم بيطلع، وبعدها الشاشة الحقيقية.
///
/// قبل كده التطبيق كان بيفتح على الشاشة الرئيسية على طول، وأول ثانية كانت
/// صور الأرت بتتحمّل قدام المستخدم. دلوقتي الثانيتين دول هما أول انطباع،
/// وبيلبسوا وقت التحميل اللي كان بيبان كأن التطبيق واقف.
class SplashGate extends StatefulWidget {
  const SplashGate({
    super.key,
    required this.child,
    this.hold = const Duration(milliseconds: 1750),
  });

  final Widget child;
  final Duration hold;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  bool _done = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.hold, () {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: _done ? widget.child : const SplashView(),
    );
  }
}

/// الشاشة نفسها، مفصولة عشان الهارنس يقدر يصوّرها لوحدها.
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [FlatColors.bg, FlatColors.bg2],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // هالة خفيفة ورا الطير: بتخلي الشاشة تبان مقصودة مش فاضية.
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          FlatColors.accent.withValues(alpha: 0.22),
                          FlatColors.accent.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ).animate().fadeIn(duration: 700.ms).scale(
                        begin: const Offset(0.8, 0.8),
                        curve: Curves.easeOutCubic,
                      ),
                  FarfoushRig(size: 236, flying: true)
                  .animate()
                  .fadeIn(duration: 260.ms)
                  .scale(
                    begin: const Offset(0.62, 0.62),
                    end: const Offset(1, 1),
                    duration: 620.ms,
                    curve: Curves.easeOutBack,
                  )
                  .then()
                  .moveY(begin: 0, end: -6, duration: 900.ms)
                      .then()
                      .moveY(begin: -6, end: 0, duration: 900.ms),
                ],
              ),
              const SizedBox(height: Ds.s4),
              Text(
                'شِلَّة',
                style: Ds.display(size: 54),
              )
                  .animate()
                  .fadeIn(delay: 240.ms, duration: 340.ms)
                  .slideY(begin: 0.22, end: 0, curve: Curves.easeOutCubic),
              const SizedBox(height: Ds.s2),
              Text(
                'العاب تليق بالشلة',
                style: Ds.caption(),
              ).animate().fadeIn(delay: 420.ms, duration: 320.ms),
            ],
          ),
        ),
      ),
    );
  }
}
