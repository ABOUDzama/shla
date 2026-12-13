import 'dart:convert';

import 'package:flutter/material.dart';
import '../theme/design_system.dart';

import '../data/cosmetics.dart';
import '../data/pack_registry.dart';
import '../data/premium_packs.dart';
import '../mascot/farfoush_rig.dart';
import '../mascot/mascot_skin.dart';
import '../mascot/dressed_mascot.dart';
import '../mascot/outfit_registry.dart';
import '../services/settings_service.dart';
import '../services/avatar_service.dart';
import '../services/outfit_service.dart';
import '../services/unlock_service.dart';
import '../theme/app_themes.dart';
import '../theme/theme_world.dart';
import '../theme/flat_theme.dart';

/// المتجر: بروفايله هو البطل. الإطار واللقب بيتلبسوا قدامه على طول، عشان
/// الحاجة اللي بتتباع تبقى باينة بحجمها ومادتها مش مكتوبة في سطر.
class StoreScreen extends StatefulWidget {
  /// بيبدأ على أنهي حالة في المقارنة (دلوقتي / بالفتحة). بيتغيّر من هارنس
  /// الشوتات بس.
  final bool initialAfter;

  /// هارنس الشوتات بس: بيفتح الصفحة وهي متزحزحة لكذا بكسل، عشان الشوت يمسك
  /// قسم زي الخزانة وهو في نص الشاشة من غير ما يحتاج تحريك.
  final double debugScroll;

  const StoreScreen({super.key, this.initialAfter = true, this.debugScroll = 0});

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  late final ScrollController _scroll;

  @override
  void initState() {
    super.initState();
    _scroll = ScrollController(initialScrollOffset: widget.debugScroll);
    OutfitService.ensureLoaded();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  int _previewFrame = 0;
  int _previewTitle = 0;
  late bool _after = widget.initialAfter;

  static const Color _ink = Color(0xFF241C3A);
  static const Color _ink2 = Color(0xFF3B2B63);

  int get _premiumPackCount {
    var n = 0;
    for (final list in contentPacksByGame().values) {
      for (final p in list) {
        if (isPremiumPack(p.id)) n++;
      }
    }
    return n;
  }

  int get _premiumGameCount {
    var g = 0;
    for (final list in contentPacksByGame().values) {
      if (list.any((p) => isPremiumPack(p.id))) g++;
    }
    return g;
  }

  static String _ar(int n) => n.toString().split('').map((c) {
        final d = int.tryParse(c);
        return d == null ? c : '٠١٢٣٤٥٦٧٨٩'[d];
      }).join();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ValueListenableBuilder<bool>(
            valueListenable: UnlockService.unlocked,
            builder: (context, unlocked, _) {
              return ListView(
                controller: _scroll,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 26),
                children: [
                  _topBar(context),
                  const SizedBox(height: 4),
                  _hero(unlocked),
                  const SizedBox(height: 36),
                  _beforeAfterSwitch(),
                  const SizedBox(height: 18),
                  _sectionTitle('الإطارات'),
                  const SizedBox(height: 8),
                  _frameGallery(),
                  const SizedBox(height: 18),
                  _sectionTitle('شكل $_formName'),
                  const SizedBox(height: 8),
                  _skinCase(unlocked),
                  const SizedBox(height: 18),
                  _sectionTitle('خزانة $_formName'),
                  const SizedBox(height: 8),
                  _outfitWardrobe(),
                  const SizedBox(height: 18),
                  _sectionTitle('ثيمات التطبيق'),
                  const SizedBox(height: 8),
                  _themeCase(unlocked),
                  const SizedBox(height: 16),
                  _sectionTitle('الألقاب'),
                  const SizedBox(height: 8),
                  _titleGallery(),
                  const SizedBox(height: 18),
                  _cta(unlocked),
                  const SizedBox(height: 12),
                  _extrasRow(),
                  const SizedBox(height: 12),
                  _freeNote(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    return Row(
      children: [
        IconButton(
          icon: Icon(Icons.arrow_back, color: FlatColors.ink),
          onPressed: () => Navigator.pop(context),
        ),
        Expanded(
          child: Text(
            'المتجر',
            textAlign: TextAlign.center,
            style: Ds.display(),
          ),
        ),
        const SizedBox(width: 48),
      ],
    );
  }

  /// البطل: بروفايله بحجم حقيقي على خلفية غامقة، والإطار بيبان كإطار.
  /// فرفوش واقف على الحد نفسه وبيكسره من تحت، فهو اللي مستضيف الصفحة، مش
  /// ستيكر صغير في ركن فاضي.
  Widget _hero(bool unlocked) {
    final frame = kAvatarFrames[_previewFrame];
    final title = kTitles[_previewTitle];
    final name =
        SettingsService.userName.isEmpty ? 'أبود' : SettingsService.userName;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [_ink2, _ink],
            ),
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: _ink.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  _heroChip(
                    unlocked ? 'مفتوحة' : 'مقفولة',
                    Colors.white,
                    unlocked
                        ? const Color(0xFF35C99E).withValues(alpha: 0.25)
                        : Colors.white.withValues(alpha: 0.12),
                    ring: unlocked
                        ? const Color(0xFF5BE8B0).withValues(alpha: 0.6)
                        : Colors.white.withValues(alpha: 0.18),
                    icon: unlocked
                        ? Icons.check_circle_rounded
                        : Icons.lock_outline_rounded,
                  ),
                  const Spacer(),
                  _heroChip(
                    'معاينة',
                    Colors.white.withValues(alpha: 0.8),
                    Colors.white.withValues(alpha: 0.12),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _after
                  ? FrameRing(frame: frame, size: 200, child: _avatarPhoto(152))
                  : _avatarPhoto(148),
              const SizedBox(height: 12),
              Text(
                name,
                style: FlatDecor.title(size: 24, color: Colors.white),
              ),
              const SizedBox(height: 8),
              if (_after)
                TitleBadge(title: title, scale: 1.35)
              else
                Text(
                  'من غير إطار ولا لقب',
                  style: flatCairo(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
            ],
          ),
        ),
        Positioned(
          left: -14,
          bottom: -36,
          child: IgnorePointer(
            child: FarfoushRig(
              size: 168,
              expression: unlocked ? 'party' : 'laugh',
            ),
          ),
        ),
      ],
    );
  }

  Widget _avatarPhoto(double d) {
    // A profile can hold `asset:<path>` (a built-in portrait) or a base64
    // photo. Decoding it as base64 here threw on every built-in avatar and took
    // the whole store down with a grey screen, so the resolver decides and the
    // default portrait covers anything that does not load.
    final provider = AvatarService.providerFor(SettingsService.userAvatar);
    return ClipOval(
      child: SizedBox(
        width: d,
        height: d,
        child: Image(
          image: provider ?? const AssetImage('assets/avatars/card_blue.webp'),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) =>
              Image.asset('assets/avatars/card_blue.webp', fit: BoxFit.cover),
        ),
      ),
    );
  }

  Widget _heroChip(String label, Color textColor, Color fill,
      {Color? ring, IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(14),
        border: ring == null ? null : Border.all(color: ring),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: Colors.white),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: flatCairo(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  /// المقارنة تحت البطل على طول: دلوقتي / بالفتحة.
  Widget _beforeAfterSwitch() {
    Widget seg(String label, bool on, VoidCallback tap) => Expanded(
          child: PressScale(
              onTap: tap,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                gradient: on
                    ? const LinearGradient(colors: [_ink, _ink2])
                    : null,
                borderRadius: BorderRadius.circular(15),
                boxShadow: on
                    ? [
                        BoxShadow(
                          color: _ink.withValues(alpha: 0.28),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: on
                      ? Colors.white
                      : FlatColors.ink.withValues(alpha: 0.55),
                ),
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: FlatColors.border, width: 2),
      ),
      child: Row(
        children: [
          seg('دلوقتي', !_after, () => setState(() => _after = false)),
          seg('بالفتحة', _after, () => setState(() => _after = true)),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 20,
              decoration: BoxDecoration(
                color: FlatColors.accent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Text(text, style: Ds.sectionTitle()),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                height: 2,
                color: FlatColors.ink.withValues(alpha: 0.08),
              ),
            ),
          ],
        ),
      );

  /// رف العرض: كل إطار وفيه صورته هو، على خلفية غامقة، فالمقارنة بينه
  /// وبين نفسه. الستة كلهم على الشاشة من غير سحب.
  /// خزانة اللبس: معاينة كبيرة فوق، وتايلات بتتزحلق تحتها.
  ///
  /// اللبس مجاني كله، فمفيش سعر ولا قفل ولا كلمة "افتح" على أي تايل. الحالة
  /// الوحيدة اللي التايل بيقولها هي "ملبوس".
  /// خزانة فرفوش: القسم الكبير في المتجر. كل تايل صورة منتج كاملة للبس لوحده،
  /// وشبكة عمودين بتاخد عرض الصفحة بدل الشريط الرفيع اللي كان تحت الهيرو.
  /// مفيش هنا أي سعر ولا قفل: اللبس كله مجاني، القفل على الشخصيات.
  /// شكل فرفوش: الشكل الكامل، مش اللبس. ده أكبر قرار في المتجر لأنه بيغيّر
  /// الطير نفسه، فبييجي فوق الخزانة. الشكل الأصلي مجاني والباقي على نفس
  /// الفلاج الواحد اللي بيفتح الباكات والإطارات.
  Widget _skinCase(bool unlocked) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FlatColors.border, width: 2),
      ),
      child: LayoutBuilder(builder: (context, c) {
        const gap = 8.0;
        final w = (c.maxWidth - gap * 2) / 3;
        final rows = <Widget>[];
        for (var r = 0; r * 3 < kMascotForms.length; r++) {
          final end = (r * 3 + 3) > kMascotForms.length
              ? kMascotForms.length
              : r * 3 + 3;
          final slice = kMascotForms.sublist(r * 3, end);
          if (r > 0) rows.add(const SizedBox(height: gap));
          rows.add(Row(
            mainAxisAlignment: slice.length == 3
                ? MainAxisAlignment.start
                : MainAxisAlignment.center,
            children: [
              for (var i = 0; i < slice.length; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                SizedBox(
                  width: w,
                  height: 138,
                  child: _formTile(slice[i], unlocked),
                ),
              ],
            ],
          ));
        }
        return Column(children: rows);
      }),
    );
  }

  Widget _formTile(MascotForm f, bool unlocked) {
    final on = FarfoushRig.skin == f.id;
    final locked = f.id.isNotEmpty && !unlocked;
    return PressScale(
        onTap: () async {
        if (locked) return;
        await MascotSkin.set(f.id);
        FarfoushRig.skin = f.id;
        await OutfitService.dropUnsupported(f.id);
        if (mounted) setState(() {});
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
        decoration: BoxDecoration(
          color: on ? FlatColors.accent.withValues(alpha: 0.10) : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: on ? FlatColors.accent : FlatColors.border,
            width: on ? 2.5 : 1.5,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // التايل ده بيقارن الأشكال جنب بعض، فالشكل الفاتح لازم يبان.
                  // بطن شتا أبيض على كارت كريمي: نفس القيمة تقريباً، فالحرف
                  // بيختفي. البلاطة المتدرجة + ظل التلامس بيدّوا حد للشكل مهما
                  // كان لونه، من غير ما نلمس لون الطير نفسه.
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(13),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Colors.white.withValues(alpha: 0.65),
                            FlatColors.ink.withValues(alpha: 0.07),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 10,
                    child: Container(
                      width: 56,
                      height: 10,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: FlatColors.ink.withValues(alpha: 0.20),
                            blurRadius: 9,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Image.asset(f.idle, fit: BoxFit.contain),
                  if (locked)
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: FlatColors.ink.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.lock_outline_rounded,
                          size: 13, color: Colors.white),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 18,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  f.label,
                  maxLines: 1,
                  style: flatCairo(
                    fontSize: 12,
                    color: FlatColors.ink,
                    fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _outfitWardrobe() {
    return ValueListenableBuilder<Map<OutfitSlot, String>>(
      valueListenable: OutfitService.worn,
      builder: (context, slots, _) {
        final worn = slots.values.toList();
        final labels = <String>[
          for (final slot in OutfitSlot.values)
            if (slots[slot] != null) outfitById(slots[slot]!)?.label ?? '',
        ]..removeWhere((l) => l.isEmpty);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
              decoration: BoxDecoration(
                color: FlatColors.tileWhite,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: FlatColors.border, width: 2),
              ),
              child: Row(
                children: [
                  DressedMascot(size: 152, frame: 'fr_idle1', outfits: worn),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          labels.isEmpty ? 'من غير لبس' : labels.join(' + '),
                          style: FlatDecor.title(size: 22, color: FlatColors.ink),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'دوس على أي لبس وهو يلبسه على طول',
                          style: flatCairo(
                            fontSize: 13,
                            color: FlatColors.ink.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final g in _outfitGroups) ...[
              _outfitGroupHeader(g.key, _shownCount(g.value),
                  worn: g.value.any(OutfitService.wears)),
              const SizedBox(height: 6),
              _outfitGroupGrid(g.value),
              const SizedBox(height: 14),
            ],
          ],
        );
      },
    );
  }

  /// الخزانة مقسومة خمس مجموعات، وتلات تايلات في الصف جوه كل مجموعة.
  /// الترتيب هو اللي بيتشال منه اللبس، فالمجموعة بتقول للاعب يدور فين.
  /// اسم الشكل المختار. العنوان كان مكتوب فيه "فرفوش" على طول، فكان بيقول
  /// إنك في خزانة فرفوش وإنت واقف على شتا.
  String get _formName => kMascotForms
      .firstWhere((f) => f.id == FarfoushRig.skin,
          orElse: () => kMascotForms.first)
      .label;

  static const List<MascotForm> kMascotForms = <MascotForm>[
    MascotForm('', 'فرفوش'),
    MascotForm('ember', 'جمر'),
    MascotForm('ramadan', 'رمضان'),
    MascotForm('winter', 'شتا'),
    MascotForm('violet', 'ليل'),
    MascotForm('honey', 'عسلي'),
    MascotForm('rose', 'ورد'),
    MascotForm('owl', 'بومة'),
    MascotForm('rooster', 'ديك'),
    MascotForm('peacock', 'طاووس'),
    MascotForm('penguin', 'بطريق'),
    MascotForm('duck', 'بطة'),
    MascotForm('parrot', 'ببغاء'),
    MascotForm('flamingo', 'فلامنجو'),
    MascotForm('hoopoe', 'هدهد'),
    MascotForm('toucan', 'توكان'),
    MascotForm('hummingbird', 'طنان'),
    MascotForm('fennec', 'فنك'),
    MascotForm('jerboa', 'جربوع'),
    MascotForm('donkey', 'حمار'),
    MascotForm('pelican', 'بجع'),
    MascotForm('hedgehog', 'قنفذ'),
    MascotForm('crocodile', 'تمساح'),
    MascotForm('chameleon', 'حرباء'),
    MascotForm('goat', 'عنزة'),
  ];

  static const List<MapEntry<String, List<String>>> _outfitGroups =
      <MapEntry<String, List<String>>>[
    MapEntry('حاجات الراس', <String>[
      'cap', 'earmuffs', 'partyhat', 'halo', 'bandana', 'crown',
      'tophat', 'gradcap', 'wizard', 'headphones', 'propbeanie', 'pharaoh',
    ]),
    MapEntry('وش', <String>[
      'glasses', 'sunglasses', 'sunglasses2', 'goggles', 'vr', 'eyepatch',
      'moustache',
    ]),
    MapEntry('الرقبة والصدر', <String>[
      'scarf', 'trailscarf', 'wingscarf', 'bowtie', 'bowtie2', 'medal',
      'goldchain', 'necktie', 'shawl',
    ]),
    MapEntry('الجسم', <String>[
      'apron', 'cape', 'sash', 'hoodie', 'tuxedo', 'jersey', 'labcoat', 'longcoat', 'poncho', 'bomber', 'trench', 'parka', 'raincoat', 'puffer', 'duffel', 'abaya', 'overalls', 'bathrobe', 'gown', 'galabeya', 'wizardrobe', 'kimono', 'haori', 'lonetunic', 'cardigan', 'quilt', 'belt',
    ]),
    MapEntry('حاجات بهلوانية', <String>[
      'duckring', 'backpack', 'angelwings',
    ]),
  ];

  /// عدد التايلات اللي هتتعرض فعلاً في المجموعة للجسم الحالي.
  static int _shownCount(List<String> ids) => ids
      .where((id) => outfitById(id)?.supportedOn(FarfoushRig.skin) ?? false)
      .length;

  /// تلات تايلات في الصف، وآخر صف ناقص بيتوسط بدل ما يتلزق في الحرف.
  /// اللبس اللي الجسم الحالي مايقدرش يلبسه بيتشال من الشبكة خالص: تايل
  /// بيتداس عليه ومايتلبسش أسوأ من تايل مش موجود.
  Widget _outfitGroupGrid(List<String> ids) {
    final shown = ids
        .where((id) => outfitById(id)?.supportedOn(FarfoushRig.skin) ?? false)
        .toList();
    return LayoutBuilder(builder: (context, c) {
      const gap = 10.0;
      final w = (c.maxWidth - gap * 2) / 3;
      final rows = <Widget>[];
      for (var r = 0; r * 3 < shown.length; r++) {
        final end = (r * 3 + 3) > shown.length ? shown.length : r * 3 + 3;
        final slice = shown.sublist(r * 3, end);
        final full = slice.length == 3;
        if (r > 0) rows.add(const SizedBox(height: gap));
        rows.add(Row(
          mainAxisAlignment:
              full ? MainAxisAlignment.start : MainAxisAlignment.center,
          children: [
            for (var i = 0; i < slice.length; i++) ...[
              if (i > 0) const SizedBox(width: gap),
              SizedBox(
                width: w,
                height: 150,
                child: _outfitTile(outfitById(slice[i])!, OutfitService.wears(slice[i])),
              ),
            ],
          ],
        ));
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      );
    });
  }

  Widget _outfitGroupHeader(String title, int count, {bool worn = false}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 16,
            decoration: BoxDecoration(
              color: worn ? FlatColors.accent : FlatColors.border,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: FlatDecor.title(size: 17, color: FlatColors.ink),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: flatCairo(
              fontSize: 12,
              color: FlatColors.ink.withValues(alpha: 0.45),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _outfitTile(Outfit o, bool on) {
    return PressScale(
        onTap: () => OutfitService.wear(o),
      child: Container(
        padding: const EdgeInsets.fromLTRB(7, 7, 7, 8),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: on ? FlatColors.accent : FlatColors.border,
            width: on ? 2.5 : 1.5,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Image.asset(
                  o.icon,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Container(
                    color: const Color(0xFFFF1744),
                    alignment: Alignment.center,
                    child: const Text('icon',
                        style: TextStyle(color: Colors.white, fontSize: 10)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            // مفيش ellipsis هنا: في RTL كان بيسيب جزء من الاسم مرسوم بره
            // التايل على الحرف. الاسم الطويل بيتصغّر بدل ما يتقص.
            SizedBox(
              height: 18,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  o.label,
                  maxLines: 1,
                  style: flatCairo(
                    fontSize: 11.5,
                    color: FlatColors.ink,
                    fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _frameGallery() {
    final rows = <Widget>[];
    for (var r = 0; r < 2; r++) {
      if (r > 0) rows.add(const SizedBox(height: 8));
      rows.add(
        Row(
          children: [
            for (var c = 0; c < 3; c++) ...[
              if (c > 0) const SizedBox(width: 8),
              Expanded(child: _frameTile(r * 3 + c)),
            ],
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [_ink2, _ink],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: _ink.withValues(alpha: 0.30),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(children: rows),
    );
  }

  Widget _frameTile(int i) {
    final f = kAvatarFrames[i];
    final selected = _after && _previewFrame == i;
    return PressScale(
        onTap: () => setState(() {
        _previewFrame = i;
        _after = true;
      }),
      child: Transform.scale(
        scale: selected ? 1.04 : 1.0,
        child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: selected ? 0.12 : 0.045),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? f.glow : Colors.white.withValues(alpha: 0.09),
            width: selected ? 2 : 1.2,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: f.glow.withValues(alpha: 0.40),
                    blurRadius: 18,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            FrameRing(frame: f, size: 72, child: _avatarPhoto(54)),
            const SizedBox(height: 7),
            Text(
              f.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: flatCairo(
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              f.rarity,
              style: flatCairo(
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                color: f.glow,
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _titleGallery() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < kTitles.length; i++)
          PressScale(
              onTap: () => setState(() {
              _previewTitle = i;
              _after = true;
            }),
            child: Opacity(
              opacity: _after && _previewTitle == i ? 1 : 0.78,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: _after && _previewTitle == i
                        ? FlatColors.ink
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: TitleBadge(title: kTitles[i]),
              ),
            ),
          ),
      ],
    );
  }

  /// ثيمات التطبيق: كل واحد معروض كموبايل صغير بيلبس الثيم نفسه، مش
  /// سواتش لون. المختار بيتكبّر شوية وبياخد إطار.
  /// ثيمات التطبيق: صف بيتزحلق زي الخزانة.
  ///
  /// كان عمود طويل بأربع شاشات ونص، وده كان بيدفن كل حاجة تحته. التايل نفسه
  /// مااتغيرش: القفل والرريتي والاختيار زي ما هما، لأنه القسم المدفوع.
  Widget _themeCase(bool unlocked) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [_ink2, _ink],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: _ink.withValues(alpha: 0.30),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: SizedBox(
        height: 272,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          itemCount: kThemes.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, i) => SizedBox(
            width: 118,
            child: _themeTile(i, unlocked),
          ),
        ),
      ),
    );
  }

  Widget _themeTile(int i, bool unlocked) {
    final t = kThemes[i];
    final selected = ThemeService.current.value.id == t.id;
    return PressScale(
        onTap: () async {
        if (t.id != kThemeCream.id && !unlocked) return;
        await ThemeService.setTheme(t.id, unlocked: unlocked);
        if (mounted) setState(() {});
      },
      child: Transform.scale(
        scale: selected ? 1.08 : 1.0,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: selected ? 0.12 : 0.045),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? t.p.accent : Colors.white.withValues(alpha: 0.09),
              width: selected ? 2 : 1.2,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: t.p.accent.withValues(alpha: 0.38),
                      blurRadius: 18,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Column(
            children: [
              _MiniPhone(theme: t),
              const SizedBox(height: 7),
              Text(
                t.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: flatCairo(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (t.id != kThemeCream.id && !unlocked) ...[
                    Icon(Icons.lock_outline_rounded,
                        size: 9, color: t.p.accent),
                    const SizedBox(width: 3),
                  ],
                  Flexible(
                    child: Text(
                      t.rarity,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: flatCairo(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        color: t.p.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cta(bool unlocked) {
    if (!unlocked) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: FlatColors.border, width: 2),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline_rounded,
                size: 15, color: FlatColors.ink),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'جرّب الشكل، والتفعيل هيتفتح قريب',
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: FlatColors.ink.withValues(alpha: 0.75),
                ),
              ),
            ),
          ],
        ),
      );
    }
    final frame = kAvatarFrames[_previewFrame];
    final title = kTitles[_previewTitle];
    final already = UnlockService.frame.value == frame.id &&
        UnlockService.title.value == title.label;
    return PressScale(
      onTap: () async {
        if (already) return;
        await UnlockService.setFrame(frame.id);
        await UnlockService.setTitle(title.label);
        if (mounted) setState(() {});
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: already
            ? BoxDecoration(
                color: FlatColors.tilePastels[2].withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: FlatColors.mintDark.withValues(alpha: 0.3),
                    width: 2),
              )
            : BoxDecoration(
                gradient: const LinearGradient(colors: [_ink, _ink2]),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: _ink.withValues(alpha: 0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              already ? Icons.check_rounded : Icons.brush_rounded,
              size: 16,
              color: already ? FlatColors.mintDark : Colors.white,
            ),
            const SizedBox(width: 6),
            Text(
              already ? 'ده شكلك في البروفايل' : 'طبّقه على بروفايلي',
              style: FlatDecor.title(
                size: 14.5,
                color: already ? FlatColors.mintDark : Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _extrasRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: FlatDecor.card(radius: 20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: FlatColors.tilePastels[1].withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.inventory_2_rounded,
                size: 18, color: FlatColors.ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'و${_ar(_premiumPackCount)} باك إضافي في ${_ar(_premiumGameCount)} لعبة',
              style: FlatDecor.title(size: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _freeNote() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'وفضل مجاني زي ما هو: ١٠٠ لعبة، وكل الباكات الأصلية، واللعب مع الشلة.',
            style: flatCairo(
              fontSize: 11.5,
              height: 1.5,
              color: FlatColors.ink.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'دفعة واحدة. مفيش اشتراك، ومفيش ولا إعلان في شلة.',
            style: flatCairo(
              fontSize: 11.5,
              height: 1.5,
              color: FlatColors.ink.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// موبايل صغير بيلبس الثيم: شريط حالة، عنوان، هيرو، شبكة ألعاب، وشريط
/// تنقّل. الغرض إنه يبان كشاشة تطبيق، مش سواتش ألوان.
class _MiniPhone extends StatelessWidget {
  final ShlaTheme theme;

  const _MiniPhone({required this.theme});

  @override
  Widget build(BuildContext context) {
    final p = theme.p;
    final tiles = p.tilePastels;
    Widget line(double w, double h, Color c, {double r = 2}) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(r),
          ),
        );

    return AspectRatio(
      aspectRatio: 0.58,
      child: Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          color: p.isDark ? const Color(0xFF05060A) : const Color(0xFF2A2233),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: WorldBackground(
            theme: theme,
            child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 3, 4, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // شريط الحالة
              Row(
                children: [
                  line(7, 2, p.ink.withValues(alpha: 0.55)),
                  const Spacer(),
                  line(3, 2, p.ink.withValues(alpha: 0.35)),
                ],
              ),
              const SizedBox(height: 3),
              // شريط العنوان
              Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: p.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.border, width: 0.8),
                    ),
                  ),
                  const SizedBox(width: 3),
                  line(18, 3.5, p.ink.withValues(alpha: 0.75)),
                  const Spacer(),
                  line(8, 8, p.accent, r: 4),
                ],
              ),
              const SizedBox(height: 4),
              // الهيرو
              Container(
                height: 26,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      p.heroA.withValues(alpha: 0.82),
                      p.heroB.withValues(alpha: 0.82),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Center(
                  child: Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      color: p.accent.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.7),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              // صفّين ألعاب
              for (var r = 0; r < 2; r++) ...[
                if (r > 0) const SizedBox(height: 3),
                Expanded(
                  child: Row(
                    children: [
                      for (var c = 0; c < 3; c++) ...[
                        if (c > 0) const SizedBox(width: 3),
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              // شفّاف عمدًا: العالم بتاع الثيم يبان من ورا
                              // شبكة الألعاب، وإلا الميني-فون يبقى لون سادة.
                              color: tiles[(r * 3 + c) % tiles.length]
                                  .withValues(alpha: 0.52),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                                width: 0.8,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 3),
              // شريط التنقّل
              Container(
                height: 9,
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: p.border, width: 0.8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var i = 0; i < 4; i++)
                      Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          color: i == 0
                              ? p.accent
                              : p.ink.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(1.5),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
            ),
          ),
        ),
      ),
    );
  }
}

/// شكل كامل للطير: فولدر الريج بتاعه، والأصل بيقرا من الريج الافتراضي.
class MascotForm {
  final String id;
  final String label;
  const MascotForm(this.id, this.label);
  String get idle => id.isEmpty
      ? 'assets/mascot_rig/frames/fr_idle1.webp'
      : 'assets/mascot_skins/$id/rig/frames/fr_idle1.webp';
}
