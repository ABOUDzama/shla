import 'package:flutter/material.dart';

import '../mascot/farfoush_rig.dart';
import '../mascot/mascot_controller.dart';
import '../services/audio_service.dart';
import '../services/pet_sfx.dart';
import '../services/streak_service.dart';
import '../theme/app_themes.dart';
import '../theme/flat_theme.dart';
import '../widgets/shla_coin.dart';

/// شاشة السلسلة: الرقم الحالي، أحسن رقم، آخر ٧ أيام، ومكافآت ٣/٧/١٤/٣٠.
class StreakScreen extends StatefulWidget {
  const StreakScreen({super.key});

  @override
  State<StreakScreen> createState() => _StreakScreenState();
}

class _StreakScreenState extends State<StreakScreen> {
  int? _celebrate;

  @override
  void initState() {
    super.initState();
    _celebrate = StreakService.instance.consumePendingMilestone();
    if (_celebrate != null) {
      MascotController.instance.pulse(
        MascotState.happy,
        trigger: 'streak_milestone',
      );
      PetSfx.gulp();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeService.palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: StreakService.instance,
          builder: (context, _) {
            final s = StreakService.instance;
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: <Widget>[
                Row(
                  children: <Widget>[
                    _roundButton(
                      icon: Icons.arrow_forward_rounded,
                      onTap: () => Navigator.maybePop(context),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'السلسلة',
                      style: FlatDecor.title(size: 26, color: p.ink),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_celebrate != null) _milestoneBanner(_celebrate!),
                _heroCard(s),
                const SizedBox(height: 12),
                _weekRow(s),
                const SizedBox(height: 16),
                Text(
                  'المكافآت',
                  style: flatCairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 8),
                for (final m in StreakService.milestones) _milestoneRow(m, s),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _roundButton({required IconData icon, required VoidCallback onTap}) {
    final p = ThemeService.palette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: p.surface,
          border: Border.all(color: p.border, width: 2),
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Icon(icon, size: 20, color: p.ink),
        ),
      ),
    );
  }

  Widget _milestoneBanner(int milestone) {
    final p = ThemeService.palette;
    final coins = StreakService.rewards[milestone] ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: p.accent.withValues(alpha: p.isDark ? 0.22 : 0.14),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.accent, width: 1.6),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.emoji_events_rounded, color: p.accent, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'وصلت $milestone أيام! خدت $coins عملة',
              style: flatCairo(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
            ),
          ),
          const ShlaCoin(size: 20),
        ],
      ),
    );
  }

  Widget _heroCard(StreakService s) {
    final p = ThemeService.palette;
    final alive = s.alive;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: p.border, width: 2),
      ),
      child: Row(
        children: <Widget>[
          FarfoushRig(
            size: 120,
            expression: alive ? 'party' : (s.justBroke ? 'sad' : 'idle'),
            popToken: 1,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.local_fire_department_rounded,
                      color: alive
                          ? p.accent
                          : p.ink.withValues(alpha: 0.3),
                      size: 34,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${s.streak}',
                      style: flatCairo(
                        fontSize: 42,
                        fontWeight: FontWeight.w900,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        'يوم',
                        style: flatCairo(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: p.ink.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  s.justBroke
                      ? 'السلسلة اتقطعت. ابدأ من جديد النهارده'
                      : alive
                      ? 'كمّل بكرة عشان السلسلة تكبر'
                      : 'العب النهارده وابدأ سلسلة',
                  textDirection: TextDirection.rtl,
                  style: flatCairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: p.ink.withValues(alpha: 0.65),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: p.bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border),
                  ),
                  child: Text(
                    'أحسن رقم: ${s.best}',
                    style: flatCairo(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: p.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _weekRow(StreakService s) {
    final p = ThemeService.palette;
    // ترتيب الأسبوع العربي: الأحد الأول. DateTime.weekday بيبدأ بالاثنين،
    // فالفهرس % 7 بيرجّع الأحد = 0.
    const names = <String>['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س'];
    final days = s.lastSevenDays;
    final now = DateTime.now();
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        for (var i = 0; i < 7; i++)
          Column(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: days[i]
                      ? p.accent.withValues(alpha: p.isDark ? 0.9 : 1)
                      : p.surface,
                  border: Border.all(
                    color: days[i] ? p.accent : p.border,
                    width: 2,
                  ),
                ),
                child: days[i]
                    ? Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: p.isDark ? p.bg : Colors.white,
                      )
                    : null,
              ),
              const SizedBox(height: 4),
              Text(
                names[now.subtract(Duration(days: 6 - i)).weekday % 7],
                style: flatCairo(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: p.ink.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _milestoneRow(int milestone, StreakService s) {
    final p = ThemeService.palette;
    final claimed = s.claimed(milestone);
    final open = s.streak >= milestone;
    final coins = StreakService.rewards[milestone] ?? 0;
    final Color accent = claimed
        ? const Color(0xFF1E9E52)
        : open
        ? p.accent
        : p.ink.withValues(alpha: 0.3);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: claimed || open ? accent : p.border,
          width: claimed || open ? 1.8 : 1.2,
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            claimed
                ? Icons.check_circle_rounded
                : open
                ? Icons.local_fire_department_rounded
                : Icons.lock_outline_rounded,
            size: 20,
            color: accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$milestone أيام',
              style: flatCairo(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
            ),
          ),
          Text(
            claimed ? 'اتلمت' : '+$coins',
            style: flatCairo(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: accent,
            ),
          ),
          if (!claimed) ...<Widget>[
            const SizedBox(width: 6),
            const ShlaCoin(size: 18),
          ],
        ],
      ),
    );
  }
}

/// زر «شارك» الصغير اللي بيفتح شاشة السلسلة من أي مكان.
class StreakOpenButton extends StatelessWidget {
  const StreakOpenButton({super.key, required this.onOpen});
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final p = ThemeService.palette;
    return GestureDetector(
      onTap: () {
        AudioService.playClick();
        onOpen();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.border, width: 1.6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.local_fire_department_rounded,
              size: 16,
              color: p.accent,
            ),
            const SizedBox(width: 4),
            Text(
              'السلسلة',
              style: flatCairo(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
