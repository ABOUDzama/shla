import 'package:flutter/material.dart';

import '../services/streak_service.dart';
import '../theme/app_themes.dart';
import '../theme/flat_theme.dart';

/// كبسولة السلسلة اليومية: لهب + عدد الأيام، بلون الثيم الحالي.
/// بتقعد جنب العملات في الهوم، والدوسة بتفتح شاشة السلسلة.
/// لما السلسلة تكون واقفة اللهب بيبقى رمادي، ولما تتقطع بتبان «٠» رمادي.
class StreakChip extends StatelessWidget {
  const StreakChip({super.key, this.compact = false, this.onTap});

  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final double height = compact ? 34 : 40;
    return AnimatedBuilder(
      animation: StreakService.instance,
      builder: (context, _) {
        final s = StreakService.instance;
        final alive = s.alive;
        final p = ThemeService.palette;
        final accent = alive ? p.accent : p.ink.withValues(alpha: 0.35);
        final bg = alive
            ? Color.lerp(p.accent, p.surface, p.isDark ? 0.72 : 0.84)!
            : p.surface;
        final fg = alive
            ? (p.isDark ? p.onTile : Color.lerp(p.accent, p.ink, 0.45)!)
            : p.ink.withValues(alpha: 0.55);
        final pill = AnimatedScale(
          // نبضة قصيرة لما الرقم يتغيّر: اللاعب يحس إن السلسلة زادت.
          key: ValueKey<int>(s.streak),
          scale: 1,
          duration: const Duration(milliseconds: 220),
          child: Container(
            height: height,
            padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 12),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(height / 2),
              border: Border.all(color: accent, width: 1.6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.local_fire_department_rounded,
                  size: compact ? 17 : 19,
                  color: accent,
                ),
                const SizedBox(width: 4),
                Text(
                  '${s.streak}',
                  style: flatCairo(
                    fontSize: compact ? 13 : 15,
                    fontWeight: FontWeight.w900,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        );
        return GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Semantics(
            button: true,
            label: 'سلسلة ${s.streak} يوم',
            child: pill,
          ),
        );
      },
    );
  }
}
