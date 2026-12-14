import 'package:flutter/material.dart';

import 'flat_theme.dart';
import '../mascot/farfoush_rig.dart';

/// One scale for the whole app.
///
/// The screens grew one at a time, so gaps were 6, 10, 14, 18 and radii were
/// 14, 18, 20, 22, 26 with no rule behind any of them. That is what makes an
/// app read as assembled rather than designed: the eye cannot find the rhythm.
/// Everything below is a token, and screens should take numbers from here
/// instead of typing their own.
///
/// The scale is a 4-point grid, the type scale is five steps with fixed roles,
/// and there are exactly two shadows: resting and raised. A screen that needs a
/// third shadow needs a different design, not another number.
/// رد فعل اللمس: العنصر بيصغر شوية وهو مضغوط ويرجع بمرونة.
///
/// التطبيق كان كله ثابت: الدوسة بتفتح شاشة من غير أي إحساس إن الإصبع لمس
/// حاجة. الودجت دي بتلف أي عنصر قابل للدوس.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    required this.onTap,
    this.scale = 0.96,
  });

  final Widget child;
  final VoidCallback onTap;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? widget.scale : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class Ds {
  Ds._();

  // ---- spacing (4pt grid) ---------------------------------------------------
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s7 = 32;
  static const double s8 = 40;

  /// Space between top-level sections on a scrolling page.
  static const double section = 28;

  /// Side margin for page content.
  static const double gutter = 20;

  // ---- radii ---------------------------------------------------------------
  static const double rSm = 12;
  static const double rMd = 16;
  static const double rLg = 22;
  static const double rXl = 28;
  static const double rPill = 999;

  // ---- type scale ----------------------------------------------------------
  /// Screen title ("شِلَّة", "الإعدادات").
  static TextStyle display({Color? color, double size = 26}) =>
      FlatDecor.title(size: size, color: color);

  /// Section header on a page ("كل الألعاب").
  static TextStyle sectionTitle({Color? color}) =>
      FlatDecor.title(size: 19, color: color);

  /// Card title.
  static TextStyle cardTitle({Color? color}) =>
      FlatDecor.title(size: 16, color: color);

  /// Body copy.
  static TextStyle body({Color? color}) =>
      FlatDecor.body(size: 14, color: color ?? FlatColors.ink);

  /// Secondary line under a title.
  static TextStyle caption({Color? color}) => FlatDecor.body(
    size: 12.5,
    color: color ?? FlatColors.ink.withValues(alpha: 0.72),
  );

  /// Small label on a chip or a tab.
  static TextStyle label({Color? color}) => FlatDecor.body(
    size: 11.5,
    color: color ?? FlatColors.ink.withValues(alpha: 0.8),
  ).copyWith(fontWeight: FontWeight.w700);

  // ---- elevation -----------------------------------------------------------
  /// A card sitting on the page.
  static List<BoxShadow> get rest => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.05),
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ];

  /// A card that is the focus of its section (hero, CTA, the selected tile).
  static List<BoxShadow> get raised => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.10),
      blurRadius: 22,
      offset: const Offset(0, 10),
    ),
  ];

  /// Card surface with the theme border and the resting shadow.
  /// كارت الشاشات: الشكل نفسه بيتبع الثيم (حواف/حدود/ظل) مش اللون بس،
  /// فنفس الكارت اللي بيتعمله FlatDecor.card. الكروت اللي عايزة ظل أعلى
  /// بتزود ظل Ds.raised فوق ظل الثيم.
  static BoxDecoration card({double radius = rLg, bool raised = false}) {
    final base = FlatDecor.card(radius: radius);
    if (!raised) return base;
    return base.copyWith(boxShadow: [...?base.boxShadow, ...Ds.raised]);
  }

  /// الحالة الفاضية: فرفوش بيرسم الحالة بدل سطر نص جاف.
  ///
  /// شاشة فاضية بنص بس بتبان كأن حاجة بايظة؛ الطير بيفضل نفسه في وش
  /// المستخدم فيقول «لسه فاضي، اعمل كذا» من غير ما يبقى نبرة تحذير.
  static Widget emptyState({
    required String title,
    required String body,
    double birdSize = 96,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: s7, horizontal: s5),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FarfoushRig(size: birdSize, expression: 'idle'),
        const SizedBox(height: s3),
        Text(title, textAlign: TextAlign.center, style: cardTitle()),
        const SizedBox(height: s2),
        Text(body, textAlign: TextAlign.center, style: caption()),
      ],
    ),
  );

  /// A section header with a short accent bar before it, so sections read as
  /// sections and not as bigger body text.
  static Widget sectionHeader(String title, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.only(bottom: s3),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: FlatColors.accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: s2),
        Text(title, style: sectionTitle()),
        if (trailing != null) ...[const Spacer(), trailing],
      ],
    ),
  );
}
