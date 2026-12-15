import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../services/audio_service.dart';
import '../services/daily_box_service.dart';
import '../services/pet_sfx.dart';
import '../services/streak_service.dart';
import '../theme/app_themes.dart';
import '../theme/flat_theme.dart';
import 'shla_coin.dart';

/// كارت الصندوق اليومي في الهوم. لما يبقى جاهز بيبان عليه نقطة حمرا،
/// ولما يتفتح بيقول للاعب يرجع بكرة.
class DailyBoxCard extends StatelessWidget {
  const DailyBoxCard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = ThemeService.palette;
    return AnimatedBuilder(
      animation: DailyBoxService.instance,
      builder: (context, _) {
        final box = DailyBoxService.instance;
        final ready = box.canClaim;
        return GestureDetector(
          onTap: () {
            AudioService.playClick();
            openDailyBox(context);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: ready ? p.accent : p.border,
                width: ready ? 2 : 1.4,
              ),
            ),
            child: Row(
              children: <Widget>[
                Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: p.accent.withValues(alpha: p.isDark ? 0.3 : 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.card_giftcard_rounded,
                        color: ready ? p.accent : p.ink.withValues(alpha: 0.4),
                        size: 24,
                      ),
                    ),
                    if (ready)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: p.playerRed,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.surface, width: 2),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'صندوق اليوم',
                        style: flatCairo(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: p.ink,
                        ),
                      ),
                      Text(
                        ready
                            ? 'افتحه وخد ${box.reward} عملة'
                            : 'اتفتح النهارده — ارجع بكرة',
                        style: flatCairo(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: p.ink.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
                if (ready)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const ShlaCoin(size: 18),
                      const SizedBox(width: 4),
                      Text(
                        '${box.reward}',
                        style: flatCairo(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: p.accent,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// شيت فتح الصندوق: الصندوق بيتحرك، وبعد الفتح بيطلع المبلغ.
Future<void> openDailyBox(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => const _DailyBoxSheet(),
  );
}

class _DailyBoxSheet extends StatefulWidget {
  const _DailyBoxSheet();

  @override
  State<_DailyBoxSheet> createState() => _DailyBoxSheetState();
}

class _DailyBoxSheetState extends State<_DailyBoxSheet> {
  int? _won;

  @override
  Widget build(BuildContext context) {
    final p = ThemeService.palette;
    final box = DailyBoxService.instance;
    final ready = _won == null && box.canClaim;
    final streak = StreakService.instance.streak;
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: p.border, width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
                  Icons.card_giftcard_rounded,
                  size: 74,
                  color: ready ? p.accent : p.ink.withValues(alpha: 0.35),
                )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(begin: 0, end: -6, duration: 900.ms),
            const SizedBox(height: 12),
            Text(
              _won != null
                  ? 'مبروك! +$_won عملة'
                  : ready
                  ? 'صندوق النهارده جاهز'
                  : 'الصندوق اتفتح النهارده',
              textDirection: TextDirection.rtl,
              style: flatCairo(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: p.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _won != null
                  ? 'العملات دخلت محفظتك'
                  : ready
                  ? 'المكافأة بتكبر مع السلسلة: ${box.reward} عملة النهارده'
                        '${streak > 0 ? ' (سلسلة $streak يوم)' : ''}'
                  : 'ارجع بكرة وخد مكافأة أكبر',
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: flatCairo(
                fontSize: 13,
                height: 1.4,
                color: p.ink.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 16),
            if (_won == null && ready)
              GestureDetector(
                onTap: () async {
                  AudioService.playClick();
                  final coins = await box.claim();
                  if (coins > 0) PetSfx.chirp();
                  if (!mounted) return;
                  setState(() => _won = coins);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 34,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.lock_open_rounded,
                        size: 18,
                        color: p.isDark ? p.bg : Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'افتح الصندوق',
                        style: flatCairo(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: p.isDark ? p.bg : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              GestureDetector(
                onTap: () => Navigator.maybePop(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 34,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: p.bg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border, width: 1.6),
                  ),
                  child: Text(
                    'تمام',
                    style: flatCairo(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: p.ink,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
