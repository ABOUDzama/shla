import 'package:flutter/material.dart';
import '../theme/flat_theme.dart';
import 'theme_fx.dart';
import '../services/settings_service.dart';
import 'package:google_fonts/google_fonts.dart';

import '../mascot/floating_mascot.dart';

/// Shared game scaffold in the approved flat home language (user-approved
/// X/O trial 2026-11-25): cream background, white round chrome buttons,
/// ink Cairo title. No neon strips, no gradients, no glow.
class OfflineGameScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final Color backgroundColor;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final VoidCallback? onAiRefresh;
  final bool showAi;

  /// لون عنوان الشريط العلوي؛ الافتراضي حبر على الخلفية الفاتحة. صفحة
  /// الإنترو بخلفية لقطة معموّل لها بلور بتحتاج عنوان فاتح.
  final Color? titleColor;

  const OfflineGameScaffold({
    super.key,
    required this.title,
    required this.body,
    required this.backgroundColor,
    this.actions,
    this.floatingActionButton,
    this.onAiRefresh,
    this.showAi = false,
    this.titleColor,
  });

  static Widget chromeButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: FlatColors.tileWhite,
          border: Border.all(color: FlatColors.border, width: 2),
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Icon(icon, size: 20, color: FlatColors.ink),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // خلفية اللعبة بقت من الثيم: لون اللعبة بيدخل كصبغة خفيفة فوق خلفية
    // الثيم، فشاشة كل لعبة بتاخد شخصيتها بس من غير ما تخرج عن الثيم.
    final themedBg = Color.alphaBlend(
      backgroundColor.withValues(alpha: 0.18),
      FlatColors.bg,
    );
    // عنوان غامق على خلفية غامقة بيضيع: لو الصبغة غامقة، العنوان يبقى أبيض.
    final autoTitle = themedBg.computeLuminance() < 0.35
        ? Colors.white
        : FlatColors.ink;
    return HidesFloatingMascot(
      child: Scaffold(
      backgroundColor: themedBg,
      floatingActionButton: floatingActionButton,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: [
                  if (SettingsService.isAiEnabled && showAi) ...[
                    const SizedBox(width: 8),
                    chromeButton(
                      icon: Icons.auto_awesome,
                      onTap: onAiRefresh ?? () {},
                    ),
                  ],
                  Expanded(
                    child: Center(
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style:
                            flatCairo(
                              fontWeight: FontWeight.w900,
                              fontSize: 20,
                              color: titleColor ?? autoTitle,
                            ).copyWith(
                              fontFamilyFallback: const ['Noto Color Emoji'],
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  ...?actions,
                  chromeButton(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // حركة الثيم جوه اللعبة كمان، ورا المحتوى ومش بتاخد لمس.
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: const ThemeFxLayer(count: 14, scale: 1.4),
                    ),
                  ),
                  Positioned.fill(child: body),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
