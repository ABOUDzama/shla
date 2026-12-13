import 'package:flutter/material.dart';
import '../theme/flat_theme.dart';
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
    return HidesFloatingMascot(
      child: Scaffold(
      backgroundColor: backgroundColor,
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
                              color: titleColor ?? FlatColors.ink,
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
            Expanded(child: body),
          ],
        ),
      ),
      ),
    );
  }
}
