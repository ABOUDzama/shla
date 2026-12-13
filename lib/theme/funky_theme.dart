import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_themes.dart';
import 'flat_theme.dart';

/// Funky party design system for شِلَّة.
/// Vivid, loud, but coherent: one deep space-purple base, a fixed set of
/// saturated accents, and shared gradient/glow building blocks so every
/// screen and game interior feels part of the same party.
class FunkyColors {
  FunkyColors._();

  /// The party palette belongs to the app, so it leans on the chosen theme:
  /// the base surfaces take the theme's hero colours (kept dark, because the
  /// game text on them is white) and every accent is mixed a little toward the
  /// theme accent. Without this, a screen painted with these colours looked
  /// exactly the same in all 24 themes.
  static ShlaPalette get _p => ThemeService.palette;

  static Color _shade(Color c, double maxLum) {
    final hsl = HSLColor.fromColor(c);
    if (hsl.lightness <= maxLum) return c;
    return hsl.withLightness(maxLum).toColor();
  }

  static Color _tint(Color c) => Color.lerp(c, _p.accent, 0.22) ?? c;

  // Base: near-black indigo, following the theme's own deep colours.
  static Color get bgDeep => _shade(_p.heroB, 0.055);
  static Color get bgMid => _shade(_p.heroA, 0.135);
  static Color get card => _shade(Color.lerp(_p.heroA, _p.accent, 0.10)!, 0.18);
  static Color get cardLight =>
      _shade(Color.lerp(_p.heroA, _p.accent, 0.18)!, 0.26);

  // Vivid accents, each nudged toward the theme's accent.
  static Color get magenta => _tint(const Color(0xFFFF2D92));
  static Color get violet => _tint(const Color(0xFF8B5CFF));
  static Color get cyan => _tint(const Color(0xFF00E5FF));
  static Color get lime => _tint(const Color(0xFFB6FF3B));
  static Color get amber => _tint(const Color(0xFFFFC233));
  static Color get coral => _tint(const Color(0xFFFF6B57));
  static Color get pink => _tint(const Color(0xFFFF5CD0));
  static Color get mint => _tint(const Color(0xFF3DFFC0));
  static Color get orange => _tint(const Color(0xFFFF8A00));
  static Color get sky => _tint(const Color(0xFF4DA6FF));

  static List<Color> get accents => [
    magenta,
    violet,
    cyan,
    lime,
    amber,
    coral,
    pink,
    mint,
    orange,
    sky,
  ];

  /// The app's signature gradient (buttons, highlights).
  static LinearGradient get partyGradient => LinearGradient(
    begin: Alignment.centerRight,
    end: Alignment.centerLeft,
    colors: [magenta, violet, cyan],
  );

  static LinearGradient get backgroundGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bgMid, bgDeep],
  );
}

class FunkyText {
  FunkyText._();

  /// Explicit emoji fallback so emoji inside Cairo-styled strings resolve
  /// everywhere (Android ships 'Noto Color Emoji' system-wide).
  static const List<String> emojiFallback = ['Noto Color Emoji'];

  static TextStyle headline({double size = 26, Color color = Colors.white}) =>
      GoogleFonts.cairo(
        fontSize: size,
        fontWeight: FontWeight.w900,
        color: color,
        height: 1.2,
      ).copyWith(fontFamilyFallback: emojiFallback);

  static TextStyle title({double size = 18, Color color = Colors.white}) =>
      GoogleFonts.cairo(
        fontSize: size,
        fontWeight: FontWeight.w800,
        color: color,
        height: 1.25,
      ).copyWith(fontFamilyFallback: emojiFallback);

  static TextStyle body({double size = 15, Color color = Colors.white}) =>
      GoogleFonts.cairo(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: color,
        height: 1.5,
      ).copyWith(fontFamilyFallback: emojiFallback);
}

class FunkyDecor {
  FunkyDecor._();

  /// A glowing rounded card lifted off the background: accent wash from
  /// the bottom, a bright top sheen, and a two-tone accent edge.
  static BoxDecoration glowCard(
    Color accent, {
    double radius = 26,
    double alpha = 0.22,
  }) {
    return BoxDecoration(
      color: FunkyColors.card,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: accent.withValues(alpha: 0.75), width: 1.8),
      boxShadow: [
        BoxShadow(
          color: accent.withValues(alpha: 0.40),
          blurRadius: 26,
          spreadRadius: -6,
          offset: const Offset(0, 12),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.35),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
      gradient: LinearGradient(
        begin: Alignment.bottomRight,
        end: Alignment.topLeft,
        stops: const [0.0, 0.55, 1.0],
        colors: [
          accent.withValues(alpha: alpha),
          FunkyColors.card,
          Colors.white.withValues(alpha: 0.07),
        ],
      ),
    );
  }

  /// A small vivid pill chip (badges, tags, timers).
  static BoxDecoration pill(Color accent) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(999),
      gradient: accentGradient(accent),
      boxShadow: [
        BoxShadow(
          color: accent.withValues(alpha: 0.4),
          blurRadius: 12,
          spreadRadius: -3,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }

  /// A two-stop vivid gradient derived from one accent.
  static LinearGradient accentGradient(Color accent) {
    final hsl = HSLColor.fromColor(accent);
    final shifted = hsl
        .withHue((hsl.hue + 45) % 360)
        .withSaturation((hsl.saturation * 0.95).clamp(0.0, 1.0))
        .toColor();
    return LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: [accent, shifted],
    );
  }
}

/// Full-screen funky background: deep purple gradient with two soft
/// accent glows. Used by scaffolds and screens behind the content.
class FunkyBackground extends StatelessWidget {
  final Color accent;
  final Widget? child;

  FunkyBackground({
    super.key,
    Color? accent,
    this.child,
  }) : accent = accent ?? FunkyColors.violet;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(gradient: FunkyColors.backgroundGradient),
      child: Stack(
        children: [
          Positioned(
            top: -70,
            left: -60,
            child: _GlowBlob(color: accent, size: 280),
          ),
          Positioned(
            bottom: -110,
            right: -70,
            child: _GlowBlob(
              color: FunkyDecor.accentGradient(accent).colors.last,
              size: 320,
            ),
          ),
          if (child != null) Positioned.fill(child: child!),
        ],
      ),
    );
  }
}

class _GlowBlob extends StatelessWidget {
  final Color color;
  final double size;

  const _GlowBlob({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: 0.35),
              color.withValues(alpha: 0.0),
            ],
          ),
        ),
      ),
    );
  }
}

/// Chunky gradient pill button used for primary actions across games.
class FunkyButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color accent;
  final IconData? icon;
  final double fontSize;

  FunkyButton({
    super.key,
    required this.label,
    this.onPressed,
    Color? accent,
    this.icon,
    this.fontSize = 17,
  }) : accent = accent ?? FunkyColors.magenta;

  @override
  Widget build(BuildContext context) {
    // Approved flat cartoon button: solid fill + darker bottom edge,
    // no gradient, no glow (XO trial direction, user-approved 2026-11-25).
    return Opacity(
      opacity: onPressed == null ? 0.55 : 1,
      child: Container(
        decoration: FlatDecor.button(accent, radius: 22),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(
                      icon,
                      color: FlatDecor.textOn(accent),
                      size: fontSize + 4,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: FunkyText.headline(
                        size: fontSize,
                        color: FlatDecor.textOn(accent),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
