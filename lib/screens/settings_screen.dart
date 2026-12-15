import 'package:flutter/material.dart';
import '../services/settings_service.dart';
import '../services/audio_service.dart';
import '../services/reminder_service.dart';
import '../theme/app_themes.dart';
import '../theme/design_system.dart';
import '../widgets/theme_live_preview.dart';
import '../mascot/dressed_mascot.dart';
import '../mascot/mascot_skin.dart';
import '../services/outfit_service.dart';
import 'mascot_studio_screen.dart';
import '../services/unlock_service.dart';
import '../theme/flat_theme.dart';

/// Settings screen in the approved flat language (XO trial direction,
/// user-approved 2026-11-25): cream bg, white cards, ink text, pastel
/// icon tiles, no gradients or glows.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _soundEnabled = SettingsService.isSoundEnabled;
  bool _vibrationEnabled = SettingsService.isVibrationEnabled;
  bool _unlocked = UnlockService.unlocked.value;
  bool _reminderEnabled = ReminderService.enabled;

  /// الثيم اللي المعاينة الكبيرة بتعرضه. بيساوي الثيم المختار، وبيتغيّر لحظة ما
  /// تدوس على شريحة، فالمعاينة بتتقلب قبل ما تسيب الشاشة.
  late ShlaTheme _preview = ThemeService.current.value;

  /// الشخصية المحفوظة، عشان معاينة الاستوديو تبان بنفس الطير اللي في التطبيق.
  String _studioSkin = '';

  @override
  void initState() {
    super.initState();
    _loadStudioSkin();
  }

  Future<void> _loadStudioSkin() async {
    await ThemeArt.preload();
    final id = await MascotSkin.load();
    if (mounted) setState(() => _studioSkin = id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: FlatColors.tileWhite,
                        border: Border.all(color: FlatColors.border, width: 2),
                      ),
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: FlatColors.ink,
                        size: 18,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'الإعدادات',
                      textAlign: TextAlign.center,
                      style: FlatDecor.title(size: 22),
                    ),
                  ),
                  const SizedBox(width: 42),
                ],
              ),
            ),
            const SizedBox(height: Ds.s5),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: Ds.gutter),
                children: [
                  _buildSettingTile(
                    title: 'المؤثرات الصوتية',
                    subtitle: 'تشغيل أو إيقاف أصوات الألعاب',
                    icon: Icons.volume_up_rounded,
                    accent: FlatColors.tilePastels[1],
                    value: _soundEnabled,
                    onChanged: (value) async {
                      await SettingsService.setSoundEnabled(value);
                      setState(() => _soundEnabled = value);
                    },
                  ),
                  const SizedBox(height: Ds.s3),
                  _buildSettingTile(
                    title: 'الاهتزاز',
                    subtitle: 'تشغيل أو إيقاف الاهتزاز عند اللمس أو الخسارة',
                    icon: Icons.vibration_rounded,
                    accent: FlatColors.tilePastels[5],
                    value: _vibrationEnabled,
                    onChanged: (value) async {
                      await SettingsService.setVibrationEnabled(value);
                      setState(() => _vibrationEnabled = value);
                    },
                  ),
                  const SizedBox(height: Ds.s3),
                  _buildSettingTile(
                    title: 'التذكير الذكي',
                    subtitle: 'فرفوش يفتكرك في وقتك لو ما لعبتش',
                    icon: Icons.notifications_active_rounded,
                    accent: FlatColors.tilePastels[3],
                    value: _reminderEnabled,
                    onChanged: (value) async {
                      AudioService.playClick();
                      setState(() => _reminderEnabled = value);
                      await ReminderService.setEnabled(value);
                    },
                  ),
                  const SizedBox(height: 14),
                  _buildSettingTile(
                    title: 'النسخة الكاملة',
                    subtitle: 'فتح الباكات الإضافية والشكليات (تفعيل يدوي لحد ما الدفع يتفتح)',
                    icon: Icons.lock_open_rounded,
                    accent: FlatColors.tilePastels[2],
                    value: _unlocked,
                    onChanged: (value) async {
                      await UnlockService.setUnlocked(value);
                      setState(() => _unlocked = value);
                    },
                  ),
                  const SizedBox(height: Ds.section),
                  _buildStudioEntry(),
                  const SizedBox(height: Ds.s3),
                  _buildThemesSection(),
                  const SizedBox(height: Ds.section),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: FlatDecor.card(radius: 20),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: FlatColors.tilePastels[0],
                          ),
                          child: const Icon(
                            Icons.info_outline_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'عن التطبيق',
                                style: FlatDecor.title(size: 16),
                              ),
                              Text(
                                'ألعاب الأصدقاء - شِلَّة',
                                style: FlatDecor.body(
                                  size: 12.5,
                                  color: FlatColors.ink.withValues(alpha: 0.75),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: FlatDecor.tag(),
                          child: Text(
                            'v1.2.2',
                            style: FlatDecor.body(
                              size: 12,
                              color: FlatColors.ink.withValues(alpha: 0.75),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// عرض تاني للثيمات (غير صف الموبايلات الصغيرة في المتجر): معاينة واحدة
  /// كبيرة بالعرض الكامل للثيم المختار، وتحتها شريط شرائح مضغوط بيتنقّل بين
  /// الـ٢٤ ثيم من غير سكرول طويل. الضغط بيغيّر المعاينة والثيم مع بعض.
  /// باب استوديو فرفوش: معاينة صغيرة للطير بلبسه الحالي، والضغط بيفتح المسرح.
  Widget _buildStudioEntry() {
    return GestureDetector(
      onTap: () {
        AudioService.playClick();
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const MascotStudioScreen()),
        );
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: FlatDecor.card(radius: 22),
        child: Row(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: FlatColors.bg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: FlatColors.border, width: 2),
              ),
              child: Center(
                child: DressedMascot(
                  size: 50,
                  frame: 'fr_idle1',
                  skin: _studioSkin,
                  outfits: OutfitService.ids,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('استوديو فرفوش', style: FlatDecor.title(size: 16)),
                  Text(
                    'كل الشخصيات وكل القطع، مع حركات وتكبير',
                    style: FlatDecor.body(
                      size: 12.5,
                      color: FlatColors.ink.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_left_rounded, color: FlatColors.ink),
          ],
        ),
      ),
    );
  }

  Widget _buildThemesSection() {
    final selectedId = ThemeService.current.value.id;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: FlatDecor.card(radius: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: FlatColors.tilePastels[3],
                ),
                child: const Icon(
                  Icons.palette_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ثيمات التطبيق', style: FlatDecor.title(size: 16)),
                    Text(
                      'معاينة حية: الثيم بيتغيّر في مكانه',
                      style: FlatDecor.body(
                        size: 12.5,
                        color: FlatColors.ink.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: FlatDecor.tag(),
                child: Text(
                  _preview.name,
                  style: FlatDecor.body(
                    size: 12,
                    color: FlatColors.ink.withValues(alpha: 0.75),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ThemeLivePreview(theme: _preview),
          const SizedBox(height: 12),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: kThemes.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, i) {
                final t = kThemes[i];
                final locked = t.id != kThemeCream.id && !_unlocked;
                return ThemeSwatchChip(
                  theme: t,
                  selected: t.id == selectedId,
                  locked: locked,
                  onTap: () async {
                    if (locked) return;
                    AudioService.playClick();
                    final ok = await ThemeService.setTheme(
                      t.id,
                      unlocked: _unlocked,
                    );
                    if (!mounted) return;
                    setState(() {
                      if (ok) _preview = ThemeService.current.value;
                    });
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: Ds.card(),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(shape: BoxShape.circle, color: accent),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Ds.cardTitle()),
                Text(subtitle, style: Ds.caption()),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: accent,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: FlatColors.border,
          ),
        ],
      ),
    );
  }
}
