import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/design_system.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/avatar_service.dart';
import '../widgets/avatar_picker_sheet.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../services/settings_service.dart';
import '../services/haptic_service.dart';
import '../services/unlock_service.dart';
import '../data/cosmetics.dart';
import 'store_screen.dart';
import '../services/socket_service.dart' as ss;
import '../theme/app_themes.dart';
import '../theme/theme_world.dart';
import '../theme/flat_theme.dart';
import '../services/pack_progress_service.dart';
import '../services/pet_wallet_service.dart';
import '../services/stats_service.dart';
import '../services/streak_service.dart';
import '../data/user_packs.dart';
import '../widgets/shla_coin.dart';
import 'stats_screen.dart';
import 'mascot_studio_screen.dart';
import 'challenge_screen.dart';
import 'invite_screen.dart';
import '../services/mascot_name_service.dart';
import '../mascot/farfoush_rig.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  String? _avatarBase64;
  bool _isPickingImage = false;

  @override
  void initState() {
    super.initState();
    _nameController.text = SettingsService.userName;
    _avatarBase64 = SettingsService.userAvatar;
    // الأرقام في الملخص بتتقري من الخدمات المحلية، فبنحمّلها قبل العرض.
    PetWalletService.init();
    if (!UserPacks.isLoaded) UserPacks.load().then((_) => _refresh());
    if (PackProgressService.opened.value.isEmpty) {
      PackProgressService.init().then((_) => _refresh());
    }
    // الأرقام بتتحمّل بعد أول فريم، فبنعيد الرسم لما توصل.
    StreakService.instance.load().then((_) => _refresh());
    MascotNameService.load().then((_) => _refresh());
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _openStore() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StoreScreen()),
    );
    if (mounted) setState(() {});
  }

  Future<void> _pickFrame(AvatarFrame f) async {
    if (!UnlockService.unlocked.value) {
      await _openStore();
      return;
    }
    final same = UnlockService.frame.value == f.id;
    await UnlockService.setFrame(same ? null : f.id);
    if (mounted) setState(() {});
    HapticService.lightImpact();
  }

  Future<void> _pickTitle(String t) async {
    if (!UnlockService.unlocked.value) {
      await _openStore();
      return;
    }
    final same = UnlockService.title.value == t;
    await UnlockService.setTitle(same ? null : t);
    if (mounted) setState(() {});
    HapticService.lightImpact();
  }

  Future<void> _pickAvatar() async {
    if (_isPickingImage) return;
    final value = await showAvatarPickerSheet(context);
    if (value != null && mounted) {
      setState(() => _avatarBase64 = value);
      HapticService.lightImpact();
    }
  }

  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('برجاء إدخال اسمك')));
      return;
    }

    await SettingsService.setUserName(name);
    await SettingsService.setUserAvatar(_avatarBase64);

    // Sync with SocketService if active
    final socket = ss.SocketService();
    if (socket.currentRoomCode != null) {
      await socket.setRoomContext(
        socket.currentRoomCode!,
        name,
        avatar: _avatarBase64,
      );
      // Re-join to announce the update to other players
      socket.forceRoomSync();
    }

    HapticService.success();
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ الملف الشخصي')),
      );
    }
  }

  /// كارت تحدي صاحبين: من غير سيرفر، كود بيتلزق.
  Widget _challengeCard() {
    return GestureDetector(
      onTap: () {
        HapticService.lightImpact();
        Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const ChallengeScreen()),
        );
      },
      child: Container(
        decoration: FlatDecor.card(radius: 22),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: FlatColors.tilePastels[2].withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.sports_kabaddi_rounded,
                size: 20,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'تحدي صاحبين',
                    textDirection: TextDirection.rtl,
                    style: flatCairo(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ),
                  ),
                  Text(
                    'ابعت كود، وهو يلزقه ويقارن نتايجكم',
                    textDirection: TextDirection.rtl,
                    style: flatCairo(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: FlatColors.ink.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_left_rounded,
              color: FlatColors.ink.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }

  /// كارت مكافأة الدعوة: كود دعوة بيتشارك، ومكافأة للطرفين.
  Widget _inviteCard() {
    return GestureDetector(
      onTap: () {
        HapticService.lightImpact();
        Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const InviteScreen()),
        );
      },
      child: Container(
        decoration: FlatDecor.card(radius: 22),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: FlatColors.tilePastels[3].withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.card_giftcard_rounded,
                size: 20,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'مكافأة الدعوة',
                    textDirection: TextDirection.rtl,
                    style: flatCairo(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ),
                  ),
                  Text(
                    'ابعت كود، وهو ياخد عملات وانت كمان',
                    textDirection: TextDirection.rtl,
                    style: flatCairo(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: FlatColors.ink.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_left_rounded,
              color: FlatColors.ink.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }

  /// كارت فرفوش: شكله الحالي واسمه، ودوسة تفتح الاستوديو للتخصيص.
  Widget _mascotCard() {
    return Container(
      decoration: FlatDecor.card(radius: 22),
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      child: Row(
        children: <Widget>[
          const FarfoushRig(size: 62, expression: 'hi'),
          const SizedBox(width: 6),
          Expanded(
            child: ValueListenableBuilder<String>(
              valueListenable: MascotNameService.name,
              builder: (context, mascotName, _) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    mascotName,
                    textDirection: TextDirection.rtl,
                    style: flatCairo(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ),
                  ),
                  Text(
                    'غيّر شكله ولبسه واسمه',
                    textDirection: TextDirection.rtl,
                    style: flatCairo(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: FlatColors.ink.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
          ),
          PressScale(
            onTap: () async {
              HapticService.lightImpact();
              await Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const MascotStudioScreen(),
                ),
              );
              if (mounted) setState(() {});
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: FlatColors.ink,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'تخصيص',
                    style: flatCairo(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.tune_rounded,
                    size: 15,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// ملخص اللاعب: العملات، الباكات، أطول سلسلة، وزرار للإحصائيات.
  /// الأرقام بتتقري من نفس الخدمات المحلية اللي بتغذّي شاشة الإحصائيات.
  Widget _summaryCard() {
    final stats = <Widget>[
      _statPill(
        icon: Icons.style_rounded,
        value: '${UserPacks.packs.length + PackProgressService.opened.value.length}',
        label: 'باكات',
      ),
      _statPill(
        icon: Icons.local_fire_department_rounded,
        value: '${StreakService.instance.best}',
        label: 'أطول سلسلة',
      ),
      _statPill(
        icon: Icons.calendar_month_rounded,
        value: '${StreakService.instance.streak}',
        label: 'السلسلة',
      ),
    ];
    return Container(
      decoration: FlatDecor.card(radius: 22),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              const ShlaCoin(size: 26),
              const SizedBox(width: 8),
              ValueListenableBuilder<int>(
                valueListenable: PetWalletService.coins,
                builder: (context, coins, _) => Text(
                  '$coins',
                  style: flatCairo(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'عملة',
                textDirection: TextDirection.rtl,
                style: flatCairo(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: FlatColors.ink.withValues(alpha: 0.55),
                ),
              ),
              const Spacer(),
              PressScale(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const StatsScreen(),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'إحصائياتي',
                      style: flatCairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: FlatColors.ink,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.insights_rounded,
                      size: 16,
                      color: FlatColors.ink,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(children: stats),
        ],
      ),
    );
  }

  Widget _statPill({
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Icon(icon, size: 18, color: FlatColors.ink.withValues(alpha: 0.7)),
          const SizedBox(height: 4),
          Text(
            value,
            style: flatCairo(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink,
            ),
          ),
          Text(
            label,
            textDirection: TextDirection.rtl,
            style: flatCairo(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: FlatColors.ink.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }

  /// الشكليات: الإطار واللقب. الاتنين بيتفتحوا مع الفتحة الواحدة، ولو
  /// مقفولين بيتفتح المتجر بدل ما نختار.
  Widget _cosmeticsCard() {
    final unlocked = UnlockService.unlocked.value;
    final selectedFrame = UnlockService.frame.value;
    final selectedTitle = UnlockService.title.value;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: FlatDecor.card(radius: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('الشكليات', style: Ds.sectionTitle()),
              const Spacer(),
              if (!unlocked)
                PressScale(
                    onTap: _openStore,
                  child: Row(
                    children: [
                      Icon(Icons.lock_outline_rounded,
                          size: 14, color: FlatColors.ink),
                      const SizedBox(width: 4),
                      Text(
                        'في المتجر',
                        style: flatCairo(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: FlatColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'الإطار',
            style: flatCairo(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 58,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: kAvatarFrames.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final f = kAvatarFrames[i];
                final selected = selectedFrame == f.id;
                return PressScale(
                    onTap: () => _pickFrame(f),
                  child: Opacity(
                    opacity: unlocked ? 1 : 0.55,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected ? FlatColors.ink : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: FrameRing(
                        frame: f,
                        size: 48,
                        child: Container(color: FlatColors.bg),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'اللقب',
            style: flatCairo(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: FlatColors.ink.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in kProfileTitles)
                PressScale(
                    onTap: () => _pickTitle(t),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: selectedTitle == t
                          ? FlatColors.tilePastels[4].withValues(alpha: 0.35)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selectedTitle == t
                            ? FlatColors.ink
                            : FlatColors.ink.withValues(alpha: 0.12),
                        width: 2,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!unlocked) ...[
                          Icon(Icons.lock,
                              size: 10, color: FlatColors.ink),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          t,
                          style: flatCairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: FlatColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: WorldBackground(
        theme: ThemeService.current.value,
        child: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const SizedBox(height: 14),
              // Header: back chip + title
              Row(
                children: [
                  PressScale(
                      onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: FlatColors.tileWhite,
                        border: Border.all(color: FlatColors.border, width: 2),
                      ),
                      child: Directionality(
                        textDirection: TextDirection.rtl,
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: FlatColors.ink,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'الملف الشخصي',
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: Ds.display(),
                    ),
                  ),
                  const SizedBox(width: 42),
                ],
              ),
              const SizedBox(height: 32),

              // Avatar with ink ring + camera badge
              Center(
                child: PressScale(
                    onTap: _pickAvatar,
                  child:
                      Stack(
                        alignment: Alignment.bottomLeft,
                        children: [
                          Container(
                            width: 140,
                            height: 140,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: FlatColors.tileWhite,
                              border: Border.all(
                                color: frameById(UnlockService.frame.value)
                                        ?.stops[2] ??
                                    FlatColors.ink,
                                width: 3,
                              ),
                            ),
                            padding: const EdgeInsets.all(4),
                            child: ClipOval(
                              child:
                                  AvatarService.providerFor(_avatarBase64) !=
                                      null
                                  ? Image(
                                      image: AvatarService.providerFor(
                                        _avatarBase64,
                                      )!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        color: FlatColors.border,
                                        child: Icon(
                                          Icons.person_rounded,
                                          size: 80,
                                          color: FlatColors.ink,
                                        ),
                                      ),
                                    )
                                  : Container(
                                      color: FlatColors.border,
                                      child: Icon(
                                        Icons.person_rounded,
                                        size: 80,
                                        color: FlatColors.ink,
                                      ),
                                    ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: FlatColors.ink,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: FlatColors.bg,
                                width: 3,
                              ),
                            ),
                            child: const Icon(
                              Icons.camera_alt_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ],
                      ).animate().scale(
                        duration: 600.ms,
                        curve: Curves.easeOutBack,
                      ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'تغيير الصورة',
                textDirection: TextDirection.rtl,
                style: FlatDecor.body(
                  size: 14,
                ).copyWith(fontWeight: FontWeight.w800),
              ),

              const SizedBox(height: 14),
              Text(
                'أو اختار شخصية من الشلة',
                textDirection: TextDirection.rtl,
                style: FlatDecor.body(size: 13).copyWith(
                  fontWeight: FontWeight.w700,
                  color: FlatColors.ink.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: AvatarService.skinAvatars.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final path = AvatarService.skinAvatars[i];
                    final value = '${AvatarService.assetPrefix}$path';
                    final selected = _avatarBase64 == value;
                    return PressScale(
                        onTap: () {
                        HapticService.lightImpact();
                        setState(() => _avatarBase64 = value);
                      },
                      child: Container(
                        width: 64,
                        height: 64,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: FlatColors.tileWhite,
                          border: Border.all(
                            color: selected
                                ? FlatColors.ink
                                : FlatColors.border,
                            width: selected ? 2.5 : 1.5,
                          ),
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            path,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.person_rounded,
                              color: FlatColors.ink,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 40),

              // Name input card
              Container(
                decoration: FlatDecor.card(radius: 22),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _nameController,
                  style: FlatDecor.body(size: 17),
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'أدخل اسمك هنا',
                    hintStyle: FlatDecor.body(
                      size: 15,
                    ).copyWith(color: FlatColors.ink.withValues(alpha: 0.4)),
                    icon: Icon(
                      Icons.badge_rounded,
                      color: FlatColors.ink,
                    ),
                  ),
                ),
              ).animate().fadeIn(delay: 200.ms).slideX(begin: 0.1, end: 0),

              const SizedBox(height: 20),
              _summaryCard(),
              const SizedBox(height: 12),
              _mascotCard(),
              const SizedBox(height: 12),
              _challengeCard(),
              const SizedBox(height: 12),
              _inviteCard(),
              const SizedBox(height: 24),
              _cosmeticsCard(),
              const SizedBox(height: 32),

              // Save button
              SizedBox(
                width: double.infinity,
                child: PressScale(
                    onTap: _saveProfile,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: FlatDecor.button(FlatColors.ink, radius: 18),
                    child: Center(
                      child: Text(
                        'حفظ التغييرات',
                        textDirection: TextDirection.rtl,
                        style: FlatDecor.title(size: 19, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.5, end: 0),
              const SizedBox(height: 24),
            ],
          ),
        ),
        ),
      ),
    );
  }
}
