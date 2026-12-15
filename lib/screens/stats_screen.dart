import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import '../services/stats_service.dart';
import '../theme/app_themes.dart';
import '../theme/flat_theme.dart';
import '../widgets/shla_coin.dart';

/// شاشة الإحصائيات: أرقام اللاعب من سجل الماتشات المحلي.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late Future<PlayerStats> _future;

  @override
  void initState() {
    super.initState();
    _future = StatsService.current(userName: SettingsService.userName);
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeService.palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: FutureBuilder<PlayerStats>(
          future: _future,
          builder: (context, snap) {
            final s = snap.data ?? PlayerStats.empty;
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
                      'إحصائياتي',
                      style: FlatDecor.title(size: 26, color: p.ink),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    _tile('ماتشات', '${s.matches}', Icons.sports_esports_rounded),
                    const SizedBox(width: 10),
                    _tile('انتصارات', '${s.wins}', Icons.emoji_events_rounded),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    _tile('أيام لعبت', '${s.daysPlayed}', Icons.calendar_month_rounded),
                    const SizedBox(width: 10),
                    _tile(
                      'أطول سلسلة',
                      '${s.bestStreak}',
                      Icons.local_fire_department_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _winRate(s),
                const SizedBox(height: 16),
                if (s.topGame != null) ...<Widget>[
                  _line(
                    icon: Icons.favorite_rounded,
                    label: 'أكتر لعبة بتلعبها',
                    value: s.topGame!,
                    trailing: '${s.topGameCount} مرة',
                  ),
                  const SizedBox(height: 8),
                ],
                if (s.topWonGame != null) ...<Widget>[
                  _line(
                    icon: Icons.military_tech_rounded,
                    label: 'أكتر لعبة بتكسب فيها',
                    value: s.topWonGame!,
                    trailing: '${s.topWonCount} فوز',
                  ),
                  const SizedBox(height: 8),
                ],
                _line(
                  icon: Icons.style_rounded,
                  label: 'ألعاب مختلفة جربتها',
                  value: '${s.gamesPlayed}',
                  trailing: '',
                ),
                const SizedBox(height: 8),
                _line(
                  icon: Icons.workspace_premium_rounded,
                  label: 'السلسلة الحالية',
                  value: '${s.streak} يوم',
                  trailing: '',
                ),
                const SizedBox(height: 16),
                if (s.matches == 0)
                  Text(
                    'لسه مفيش ماتشات مسجلة — العب أول لعبة والأرقام هتظهر هنا',
                    textDirection: TextDirection.rtl,
                    style: flatCairo(
                      fontSize: 13,
                      color: p.ink.withValues(alpha: 0.6),
                      height: 1.5,
                    ),
                  ),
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

  Widget _tile(String label, String value, IconData icon) {
    final p = ThemeService.palette;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.border, width: 1.6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, size: 20, color: p.accent),
            const SizedBox(height: 8),
            Text(
              value,
              style: flatCairo(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: p.ink,
              ),
            ),
            Text(
              label,
              style: flatCairo(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.ink.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _winRate(PlayerStats s) {
    final p = ThemeService.palette;
    final pct = (s.winRate * 100).round();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border, width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'نسبة الفوز',
                style: flatCairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              const Spacer(),
              Text(
                '$pct%',
                style: flatCairo(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: p.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: s.winRate.clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: p.bg,
              valueColor: AlwaysStoppedAnimation<Color>(p.accent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _line({
    required IconData icon,
    required String label,
    required String value,
    required String trailing,
  }) {
    final p = ThemeService.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border, width: 1.4),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: p.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: flatCairo(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.ink.withValues(alpha: 0.55),
                  ),
                ),
                Text(
                  value,
                  textDirection: TextDirection.rtl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: flatCairo(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: p.ink,
                  ),
                ),
              ],
            ),
          ),
          if (trailing.isNotEmpty)
            Text(
              trailing,
              style: flatCairo(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: p.accent,
              ),
            ),
        ],
      ),
    );
  }
}

/// كبسولة صغيرة للعملات في شاشات البروفايل/الإحصائيات.
class StatsCoinPill extends StatelessWidget {
  const StatsCoinPill({super.key, required this.coins});
  final int coins;

  @override
  Widget build(BuildContext context) {
    final p = ThemeService.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border, width: 1.4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const ShlaCoin(size: 16),
          const SizedBox(width: 5),
          Text(
            '$coins',
            style: flatCairo(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: p.ink,
            ),
          ),
        ],
      ),
    );
  }
}
