import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_themes.dart';

/// Flat/cartoon design direction (PREVIEW, not yet wired app-wide).
/// Grounded in observed App Store screenshots:
/// - WePlay home: light cream bg, flat pastel rounded game tiles with a
///   cartoon character + plain title, tiny "New"/"Popular" tags.
/// - WePlay "Who's the Imposter": flat info card, circular avatars,
///   narrator chat feed, one solid action button.
/// - Heads Up!: flat solid color moments, giant type, no gradients.
/// Applied so far only to the Mafia deal screen (direction preview under
/// user review). On approval these tokens promote the whole app.
class FlatColors {
  static ShlaPalette get _p => ThemeService.palette;

  static Color get bg => _p.bg;
  static Color get bg2 => _p.bg2;
  static Color get ink => _p.ink;
  static Color get border => _p.border;
  static Color get tileWhite => _p.surface;
  static Color get accent => _p.accent;
  static Color get onTile => _p.onTile;
  static Color get heroA => _p.heroA;
  static Color get heroB => _p.heroB;
  static bool get isDark => _p.isDark;

  // Flat pastel tile colors for game cards (WePlay-style rotation).
  static List<Color> get tilePastels => _p.tilePastels;

  /// Darker mint for success text on light backgrounds (5.4:1 on white;
  /// the pastel mint itself is only 2.1:1).
  static Color get mintDark => _p.mintDark;

  /// Text-safe player red/blue for labels on white/cream (5.3:1 / 5.8:1);
  /// the mafia/detective fills are only ~3:1, fine for fills and borders,
  /// not for normal-size text.
  static Color get playerRed => _p.playerRed;
  static Color get playerBlue => _p.playerBlue;

  // Role/phase solids.
  static Color get mafia => _p.mafia;
  static Color get doctor => _p.doctor;
  static Color get detective => _p.detective;
  static Color get villager => _p.villager;
  static Color get night => _p.night;
  static Color get day => _p.day;
}



/// نفس شكل الزرار بس بيباهت لما الزرار يبقى مقفول: في ثيمات sharp/ticket/outline
/// الحد السميك بيفضل شغال لو سايبينه زي ما هو، فالزرار المقفول بيبان شغال.
/// شكل الزرار حسب الثيم: sharp حواف حادة بحد سميك، pill كبسولة،
/// ticket حد جانبي تخين، block بلوك بظل ناشف، outline مفرّغ بحد ملوّن،
/// soft الحواف الناعمة الأصلية.
OutlinedBorder flatButtonBorder({double radius = 30, Color? tint}) {
  final style = ThemeService.palette.buttonStyle;
  final line = tint ?? FlatColors.accent;
  switch (style) {
    case ShlaButtonStyle.sharp:
      return RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius * 0.16),
        side: BorderSide(color: line, width: 2.5),
      );
    case ShlaButtonStyle.pill:
      return const StadiumBorder();
    case ShlaButtonStyle.ticket:
      return RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius * 0.34),
        side: BorderSide(color: line, width: 3),
      );
    case ShlaButtonStyle.block:
      return RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius * 0.45),
      );
    case ShlaButtonStyle.outline:
      return RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius * 0.7),
        side: BorderSide(color: line, width: 2.5),
      );
    case ShlaButtonStyle.funky:
      return RoundedRectangleBorder(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(8),
          topRight: Radius.circular(26),
          bottomRight: Radius.circular(8),
          bottomLeft: Radius.circular(26),
        ),
        side: BorderSide(color: line, width: 3),
      );
    case ShlaButtonStyle.soft:
      return RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
  }
}

/// نفس شكل الزرار بس الحد بيباهت لما الزرار يبقى مقفول: في ثيمات
/// sharp/ticket/outline الحد السميك لو سايب زي ما هو بيخلي الزرار المقفول
/// يبان شغال، وده عكس اللي اتعمل في كل شاشة.
WidgetStateProperty<OutlinedBorder> flatButtonShape({
  double radius = 30,
  Color? tint,
}) =>
    WidgetStateProperty.resolveWith((states) {
      final border = flatButtonBorder(radius: radius, tint: tint);
      if (!states.contains(WidgetState.disabled)) return border;
      if (border is RoundedRectangleBorder) {
        return border.copyWith(
          side: BorderSide(
            color: (tint ?? FlatColors.accent).withValues(alpha: 0.30),
            width: 2,
          ),
        );
      }
      return border;
    });

bool get _blockButtons =>
    ThemeService.palette.buttonStyle == ShlaButtonStyle.block ||
    ThemeService.palette.buttonStyle == ShlaButtonStyle.funky;
bool get _hollowButtons =>
    ThemeService.palette.buttonStyle == ShlaButtonStyle.outline;

/// ستايل موحّد للزرار الرئيسي بحيث حالته المقفولة تبان مقفولة من أول نظرة:
/// نفس اللون باهت + مفيش ظل + النص باهت. من غير كده الزرار المقفول بيبان
/// شبه الشغال وبيخلي اللاعب يدوس ومفيش حاجة بتحصل. الشكل والتعبئة بيتبعوا
/// الثيم: في ثيم outline الزرار بيبقى مفرّغ بحد بلون الثيم، وفي block بياخد
/// ظل ناشف، وفي sharp/ticket حد سميك.
ButtonStyle flatPrimaryButtonStyle(
  Color bg, {
  Color fg = Colors.white,
  double radius = 30,
  EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
}) {
  final hollow = _hollowButtons;
  final fill = hollow ? FlatColors.tileWhite : bg;
  // أبيض على تعبئة فاتحة بيبقى مش مقروء؛ بنختار لون النص بالتباين مش بالافتراض.
  final text = hollow
      ? FlatColors.ink
      : (fg == Colors.white ? FlatDecor.textOn(fill) : fg);
  return ElevatedButton.styleFrom(
    backgroundColor: fill,
    foregroundColor: text,
    disabledBackgroundColor: fill.withValues(alpha: hollow ? 0.55 : 0.28),
    disabledForegroundColor: text.withValues(alpha: 0.70),
    padding: padding,
    elevation: _blockButtons ? 6 : 0,
    shadowColor: _blockButtons ? FlatColors.ink : Colors.transparent,
  ).copyWith(shape: flatButtonShape(radius: radius, tint: bg));
}

/// ستايل الزراير على مستوى التطبيق: الحالة المقفولة بتبان باهتة من غير ظل،
/// فمفيش زرار بيبان شغال وهو مش شغال، والشكل بيتبع الثيم. ده بيغطي كل زرار
/// مش حاطط ستايل بنفسه.
ButtonStyle flatElevatedButtonTheme({Color? bg, Color? fg, double radius = 24}) =>
    ElevatedButton.styleFrom(
      // في ثيم outline الزرار مفرّغ: تعبئة سطح + نص ink، وإلا النص الافتراضي
      // بيطلع أبيض على أبيض في الثيمات الغامقة.
      backgroundColor: _hollowButtons ? FlatColors.tileWhite : bg,
      foregroundColor: _hollowButtons ? FlatColors.ink : fg,
      disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
      disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
      elevation: _blockButtons ? 5 : 0,
      shadowColor: _blockButtons ? FlatColors.ink : Colors.transparent,
    ).copyWith(
      shape: flatButtonShape(radius: radius, tint: bg ?? FlatColors.accent),
    );

ButtonStyle flatFilledButtonTheme({Color? bg, Color? fg, double radius = 24}) =>
    FilledButton.styleFrom(
      backgroundColor: bg,
      foregroundColor: fg,
      disabledBackgroundColor: FlatColors.ink.withValues(alpha: 0.14),
      disabledForegroundColor: FlatColors.ink.withValues(alpha: 0.45),
    ).copyWith(
      shape: flatButtonShape(radius: radius, tint: bg ?? FlatColors.accent),
    );

class FlatDecor {
  /// Flat white card: thin cream border, no glow, no gradient.
  static BoxDecoration card({double radius = 24}) {
    // شكل الكارت بيتبع الثيم: مش لون بس، الحواف والحدود والظل بيتغيروا معاه.
    final style = ThemeService.palette.cardStyle;
    switch (style) {
      case ShlaCardStyle.sharp:
        return BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(radius * 0.22),
          border: Border.all(color: FlatColors.border, width: 3),
        );
      case ShlaCardStyle.ticket:
        return BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(radius * 0.45),
          border: Border(
            top: BorderSide(color: FlatColors.border, width: 2),
            bottom: BorderSide(color: FlatColors.border, width: 2),
            left: BorderSide(color: FlatColors.border, width: 6),
            right: BorderSide(color: FlatColors.border, width: 6),
          ),
        );
      case ShlaCardStyle.pill:
        return BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(radius * 2.4),
          border: Border.all(color: FlatColors.border, width: 2),
        );
      case ShlaCardStyle.polaroid:
        return BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(radius * 0.25),
          border: Border(
            top: BorderSide(color: FlatColors.border, width: 2),
            left: BorderSide(color: FlatColors.border, width: 2),
            right: BorderSide(color: FlatColors.border, width: 2),
            bottom: BorderSide(color: FlatColors.border, width: 12),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.10),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        );
      case ShlaCardStyle.inset:
        return BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(radius * 0.75),
          border: Border.all(color: FlatColors.border, width: 2),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              FlatColors.tileWhite,
              Color.alphaBlend(
                FlatColors.ink.withValues(alpha: 0.06),
                FlatColors.tileWhite,
              ),
            ],
          ),
        );
      case ShlaCardStyle.funky:
        // حواف مش متماثلة + حد تخين + ظل ناشف ملوّن: الكارت شكله بيتغير،
        // مش لونه بس.
        return BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(30),
            bottomRight: Radius.circular(6),
            bottomLeft: Radius.circular(30),
          ),
          border: Border.all(color: FlatColors.ink, width: 3),
          boxShadow: [
            BoxShadow(
              color: FlatColors.heroA.withValues(alpha: 0.85),
              blurRadius: 0,
              offset: const Offset(4, 4),
            ),
          ],
        );
      case ShlaCardStyle.soft:
        return BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: FlatColors.border, width: 2),
        );
    }
  }

  /// Flat solid tile in a pastel role/game color.
  static BoxDecoration tile(Color color, {double radius = 24}) =>
      BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius));

  /// Cartoon-flat solid button: solid fill + darker bottom edge. الشكل
  /// بيتبع الثيم زي الزراير التانية، عشان الزرار مايبقاش لون بس.
  static BoxDecoration button(Color color, {double radius = 16}) {
    final hsl = HSLColor.fromColor(color);
    final dark = hsl
        .withLightness((hsl.lightness - 0.18).clamp(0.0, 1.0))
        .toColor();
    switch (ThemeService.palette.buttonStyle) {
      case ShlaButtonStyle.sharp:
        return BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius * 0.2),
          border: Border.all(color: dark, width: 3),
        );
      case ShlaButtonStyle.pill:
        return BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius * 2.6),
          border: Border(bottom: BorderSide(color: dark, width: 4)),
        );
      case ShlaButtonStyle.ticket:
        return BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius * 0.4),
          border: Border(
            left: BorderSide(color: dark, width: 6),
            right: BorderSide(color: dark, width: 6),
          ),
        );
      case ShlaButtonStyle.block:
        return BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius * 0.5),
          border: Border(bottom: BorderSide(color: dark, width: 7)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.26),
              blurRadius: 0,
              offset: const Offset(0, 4),
            ),
          ],
        );
      case ShlaButtonStyle.outline:
        return BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius * 0.75),
          border: Border.all(color: dark, width: 3),
        );
      case ShlaButtonStyle.funky:
        return BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(8),
            topRight: Radius.circular(26),
            bottomRight: Radius.circular(8),
            bottomLeft: Radius.circular(26),
          ),
          border: Border(
            bottom: BorderSide(color: dark, width: 8),
            left: BorderSide(color: dark, width: 3),
            right: BorderSide(color: dark, width: 3),
          ),
          boxShadow: [
            BoxShadow(
              color: FlatColors.ink.withValues(alpha: 0.35),
              blurRadius: 0,
              offset: const Offset(5, 5),
            ),
          ],
        );
      case ShlaButtonStyle.soft:
        return BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          border: Border(bottom: BorderSide(color: dark, width: 5)),
        );
    }
  }

  /// لون النص فوق تعبئة ملوّنة (زرار كارتون): بيتحسب من سطوع التعبئة نفسها،
  /// مش من نص الثيم. في الثيمات الغامقة ink فاتح، فلو استخدمنا ink على تعبئة
  /// فاتحة النص بيضيع.
  static Color onFill(Color fill) => fill.computeLuminance() > 0.45
      ? const Color(0xFF241C33)
      : Colors.white;

  /// Small flat tag ("جديد", progress): white fill, cream border.
  static BoxDecoration tag() => BoxDecoration(
    color: FlatColors.tileWhite,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: FlatColors.border, width: 2),
  );

  /// Readable text color on a solid fill: whichever of ink/white has the
  /// higher WCAG contrast against the fill. On every flat pastel ink wins
  /// (worst case 4.6:1 on violet), so small button labels always pass 4.5:1;
  /// white only appears on genuinely dark fills (e.g. ink itself).
  static Color textOn(Color bg) {
    double cr(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    final ink = FlatColors.onTile;
    return cr(ink, bg) >= cr(Colors.white, bg) ? ink : Colors.white;
  }

  /// عناوين الشاشات والأقسام: Tajawal ExtraBold.
  ///
  /// Cairo بيفضل للنص والجسم، لكن العناوين كانت بتبان زي أي تطبيق عربي تاني.
  /// Tajawal أنضف في الكتلة وأعرض في الوزن الثقيل، وده اللي بيدي الإحساس
  /// «مصمَّم» بدل «افتراضي». ملفين بس (٦٠ كيلو لكل واحد) وأوفلاين.
  static TextStyle title({double size = 22, Color? color}) => TextStyle(
    fontFamily: 'Tajawal',
    fontSize: size,
    fontWeight: FontWeight.w800,
    height: 1.28,
    color: color ?? FlatColors.ink,
    fontFamilyFallback: const ['Noto Color Emoji'],
  );

  static TextStyle body({double size = 14, Color? color}) =>
      GoogleFonts.cairo(
        fontSize: size,
        color: color ?? FlatColors.ink,
      ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']);
}

/// Emoji fallback for GoogleFonts.cairo text with inline emoji (matches
/// OfflineGameScaffold title; keeps harness goldens truthful).
const List<String> kEmojiFontFallback = ['Noto Color Emoji'];

/// Cairo text style with the emoji fallback baked in, so inline emoji render
/// in tests and on devices without per-call boilerplate.
TextStyle flatCairo({
  TextStyle? textStyle,
  Color? color,
  Color? backgroundColor,
  double? fontSize,
  FontWeight? fontWeight,
  FontStyle? fontStyle,
  double? letterSpacing,
  double? wordSpacing,
  TextBaseline? textBaseline,
  double? height,
  Locale? locale,
  PaintingStyle? paintStyle,
  List<Shadow>? shadows,
  List<FontFeature>? fontFeatures,
  TextDecoration? decoration,
  Color? decorationColor,
  TextDecorationStyle? decorationStyle,
  double? decorationThickness,
}) => GoogleFonts.cairo(
  textStyle: textStyle,
  color: color,
  backgroundColor: backgroundColor,
  fontSize: fontSize,
  fontWeight: fontWeight,
  fontStyle: fontStyle,
  letterSpacing: letterSpacing,
  wordSpacing: wordSpacing,
  textBaseline: textBaseline,
  height: height,
  locale: locale,
  shadows: shadows,
  fontFeatures: fontFeatures,
  decoration: decoration,
  decorationColor: decorationColor,
  decorationStyle: decorationStyle,
  decorationThickness: decorationThickness,
).copyWith(fontFamilyFallback: kEmojiFontFallback);
