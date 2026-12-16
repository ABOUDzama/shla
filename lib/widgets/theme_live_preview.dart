import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_themes.dart';
import '../theme/flat_theme.dart';
import '../theme/theme_world.dart';

/// صور الثيمات المتولّدة: كل ثيم ليه مشهد بيعبّر عنه، والصور بتيجي من
/// assets/theme_art/<id>.webp. الفهرس بيتقري مرة واحدة؛ أي ثيم مالوش صورة
/// بيرجع للمعاينة المرسومة، فالصور الناقصة مش بتكسر الشاشة.
class ThemeArt {
  static Set<String>? _have;

  static Future<void> preload() async {
    if (_have != null) return;
    try {
      final raw = jsonDecode(
        await rootBundle.loadString('assets/theme_art/index.json'),
      );
      _have = (raw as List).map((e) => e.toString()).toSet();
    } catch (_) {
      _have = <String>{};
    }
  }

  static bool has(String id) => _have?.contains(id) ?? false;

  static String path(String id) => 'assets/theme_art/$id.webp';
}

/// معاينة حية لثيم: شاشة كاملة العرض مبنية بنفس ألوان القشرة (خلفية العالم،
/// هيرو، شبكة ألعاب، شريط تنقّل). مش سواتش لون، ومش موبايل صغير: العرض هنا
/// بالعرض الكامل عشان الواحد يشوف الثيم وهو بيملأ الشاشة.
///
/// الفرق عن عرض المتجر: المتجر صف موبايلات صغيرة جنب بعض للمقارنة، وده معاينة
/// واحدة كبيرة بتتغير في مكانها لحظة ما تختار ثيم تاني.
class ThemeLivePreview extends StatelessWidget {
  final ShlaTheme theme;

  const ThemeLivePreview({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    final p = theme.p;
    final tiles = p.tilePastels;

    Widget bar(double w, double h, Color c, {double r = 3}) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(r),
          ),
        );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
      height: 218,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          WorldBackground(theme: theme, child: const SizedBox.expand()),
          if (ThemeArt.has(theme.id))
            Image.asset(
              ThemeArt.path(theme.id),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // شريط الحالة
              Row(
                children: [
                  bar(22, 4, p.ink.withValues(alpha: 0.55)),
                  const Spacer(),
                  bar(10, 4, p.ink.withValues(alpha: 0.32)),
                  const SizedBox(width: 4),
                  bar(6, 4, p.ink.withValues(alpha: 0.32)),
                ],
              ),
              const SizedBox(height: 10),
              // الهيرو
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [p.heroA, p.heroB],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: p.accent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.sports_esports_rounded,
                        size: 19,
                        color: p.onTile,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          bar(96, 8, Colors.white.withValues(alpha: 0.86), r: 4),
                          const SizedBox(height: 6),
                          bar(64, 6, Colors.white.withValues(alpha: 0.45)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        theme.name,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.white.withValues(alpha: 0.92),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // شبكة ألعاب
              Expanded(
                child: GridView.count(
                  crossAxisCount: 4,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 7,
                  crossAxisSpacing: 7,
                  children: [
                    for (var i = 0; i < 8; i++)
                      Container(
                        decoration: BoxDecoration(
                          color: tiles[i % tiles.length],
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Center(
                          child: Container(
                            width: 13,
                            height: 13,
                            decoration: BoxDecoration(
                              color: p.onTile.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // شريط التنقّل: نفس منطق الشريط الحقيقي في التطبيق — تايلز
              // بلسان سفلي غامق، والتاب المتحدد مليان بلون الثيم. الكبسولة
              // نفسها بحد من لون النص عشان تبان في كل الثيمات، مش حد باهت
              // بيختفي في الفاتح ولا نقط رمادية سايبة.
              Container(
                padding: const EdgeInsets.fromLTRB(5, 5, 5, 5),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: p.ink.withValues(alpha: 0.9),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: p.ink.withValues(alpha: 0.18),
                      offset: const Offset(0, 3),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < 4; i++) ...[
                      if (i > 0) const SizedBox(width: 5),
                      Expanded(child: _navTile(p, active: i == 0)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          ),
        ],
      ),
    );
  }
  /// تايل واحد من شريط التنقّل: مربع بحواف، ولسان سفلي أغمق بيدي إحساس الزرار
  /// المضغوط، ونقطة جواه بدل مربع فاضي.
  Widget _navTile(ShlaPalette p, {required bool active}) {
    final fill = active ? p.accent : p.bg;
    final lip = active
        ? _darken(p.accent, 0.16)
        : p.ink.withValues(alpha: 0.22);
    final dot = active
        ? p.onTile.withValues(alpha: 0.82)
        : p.ink.withValues(alpha: 0.42);
    return Container(
      height: 24,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(9),
        border: Border(bottom: BorderSide(color: lip, width: active ? 2 : 3)),
      ),
      child: Center(
        child: Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: dot,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }

  static Color _darken(Color c, double amount) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness - amount).clamp(0.0, 1.0)).toColor();
  }
}

/// شريحة ثيم مضغوطة: دايرة بلون الثيم واسمه تحتها. الشريط ده هو اللي بيغيّر
/// المعاينة الكبيرة لحظة الاختيار.
class ThemeSwatchChip extends StatelessWidget {
  final ShlaTheme theme;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  const ThemeSwatchChip({
    super.key,
    required this.theme,
    required this.selected,
    required this.locked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = theme.p;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 62,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: selected ? 46 : 40,
              height: selected ? 46 : 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [p.heroA, p.heroB],
                ),
                border: Border.all(
                  color: selected ? FlatColors.ink : p.border,
                  width: selected ? 3 : 2,
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: p.accent.withValues(alpha: 0.45),
                          blurRadius: 10,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: ClipOval(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (ThemeArt.has(theme.id))
                      Image.asset(
                        ThemeArt.path(theme.id),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    Center(
                      child: Container(
                        width: 13,
                        height: 13,
                        decoration: BoxDecoration(
                          color: p.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 5),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (locked)
                  Icon(
                    Icons.lock_rounded,
                    size: 11,
                    color: FlatColors.ink.withValues(alpha: 0.75),
                  ),
                Flexible(
                  child: Text(
                    theme.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: flatCairo(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                      color: FlatColors.ink.withValues(
                        alpha: selected ? 1 : 0.7,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
