import 'dart:async';

import 'package:flutter/material.dart';

import '../mascot/dressed_mascot.dart';
import '../mascot/mascot_touch.dart';
import '../mascot/mascot_skin.dart';
import '../mascot/outfit_registry.dart';
import '../services/audio_service.dart';
import '../services/mascot_name_service.dart';
import '../services/outfit_service.dart';
import '../theme/app_themes.dart';
import '../theme/flat_theme.dart';
import '../theme/theme_world.dart';

/// استوديو فرفوش: مسرح بيتفرج فيه على فرفوش بكل حاجة عنده.
///
/// مش شاشة اللبس: الخزانة بتختار لبس واحد للبروفايل، والاستوديو مكان للعب —
/// بدّل الشخصية، ركّب أكتر من قطعة مع بعض، قرّب وبعّد، وخلّيه يمثل حركاته
/// (واقف، طيران، حفر) على منصة وبخلفية الثيم المختار. الحفظ خطوة صريحة في
/// الآخر، فالاستوديو مايغيّرش شكل فرفوش في التطبيق من غير ما تقول.
class MascotStudioScreen extends StatefulWidget {
  const MascotStudioScreen({super.key});

  @override
  State<MascotStudioScreen> createState() => _MascotStudioScreenState();
}

enum _Act { idle, fly, dig }

class _MascotStudioScreenState extends State<MascotStudioScreen> {
  static const List<String> _idle = <String>[
    'fr_idle1',
    'fr_idle2',
    'fr_idle3',
    'fr_idle4',
  ];
  static const List<String> _fly = <String>[
    'fl_up',
    'fl_up45',
    'fl_mid',
    'fl_dn45',
    'fl_down',
    'fl_dnback',
    'fl_recback',
    'fl_reclow',
    'fl_rec45',
    'fl_rechi',
    'fl_bank',
    'fl_glide',
  ];

  String _skin = '';
  final TextEditingController _nameCtl = TextEditingController();

  /// اللي متلبس دلوقتي: قطعة واحدة بالكتير في كل خانة، فاختيار قطعة جديدة في
  /// نفس الخانة بيستبدل القديمة بدل ما يتراكموا فوق بعض.
  final Map<OutfitSlot, String> _worn = <OutfitSlot, String>{};

  /// التاب المفتوح في الخزانة: null يعني تاب الشكل (شكل الطير نفسه).
  OutfitSlot? _slotTab;
  double _zoom = 1.0;
  _Act _act = _Act.idle;
  int _frameIndex = 0;
  Timer? _loop;
  bool _saving = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _worn.addAll(OutfitService.worn.value);
    _startLoop();
    _loadSkin();
    // الاسم بيتحمّل مع الشاشة، والتعديل بيحفظ نفسه على طول.
    MascotNameService.load().then((_) {
      if (!mounted) return;
      _nameCtl.text = MascotNameService.name.value;
      setState(() {});
    });
  }

  Future<void> _loadSkin() async {
    final id = await MascotSkin.load();
    if (mounted) setState(() => _skin = id);
  }

  @override
  void dispose() {
    _loop?.cancel();
    _nameCtl.dispose();
    super.dispose();
  }


  List<String> get _frames => switch (_act) {
    _Act.idle => _idle,
    _Act.fly || _Act.dig => _fly,
  };



  String get _currentFrame => _frames[_frameIndex % _frames.length];

  int get _holdMs => switch (_act) {
    _Act.idle => 420,
    // غير الطير بيعمل حركته أبطأ: ضربة الإيد محتاجة وقت تبان.
    _Act.fly => 150,
    _Act.dig => 200,
  };

  void _startLoop() {
    _loop?.cancel();
    _frameIndex = 0;
    _loop = Timer.periodic(Duration(milliseconds: _holdMs), (_) {
      if (!mounted) return;
      setState(() => _frameIndex = (_frameIndex + 1) % _frames.length);
    });
  }

  void _setAct(_Act a) {
    AudioService.playClick();
    setState(() => _act = a);
    _startLoop();
  }

  /// دوسة على قطعة: تلبسها في خانتها (وتقلع اللي كان فيها)، ودوسة تانية على
  /// نفس القطعة تقلعها. مستحيل تتراكم قطعتين في نفس الخانة.
  void _wearOutfit(Outfit o) {
    AudioService.playClick();
    setState(() {
      if (_worn[o.slot] == o.id) {
        _worn.remove(o.slot);
      } else {
        _worn[o.slot] = o.id;
      }
      _saved = false;
    });
  }

  static String _slotLabel(OutfitSlot slot) => switch (slot) {
        OutfitSlot.head => 'الراس',
        OutfitSlot.face => 'الوش',
        OutfitSlot.neck => 'الرقبة',
        OutfitSlot.body => 'الجسم',
        OutfitSlot.fun => 'إضافات',
      };

  static IconData _slotIcon(OutfitSlot slot) => switch (slot) {
        OutfitSlot.head => Icons.emoji_emotions_rounded,
        OutfitSlot.face => Icons.visibility_rounded,
        OutfitSlot.neck => Icons.diamond_rounded,
        OutfitSlot.body => Icons.checkroom_rounded,
        OutfitSlot.fun => Icons.auto_awesome_rounded,
      };

  Future<void> _saveName(String value) async {
    final ok = await MascotNameService.set(value);
    if (!mounted) return;
    if (ok) {
      _nameCtl.text = MascotNameService.name.value;
      AudioService.playSuccess();
      setState(() {});
    }
  }

  Future<void> _save() async {
    AudioService.playSuccess();
    setState(() => _saving = true);
    // الزرار الأساسي بيحفظ كل حاجة مع بعض: الاسم والشكل واللبس. مفيش زرار
    // اسم لوحده، عشان الطفل مايبقاش قصاده زرارين حفظ.
    await _saveName(_nameCtl.text);
    await MascotSkin.set(_skin);
    // الخدمة بتلبّس خانة واحدة في المرة، فبنمشي على الفرق بين اللي متلبس
    // واللي في الاستوديو: نقلع اللي مش مختار وألبس الجديد.
    final target = Map<OutfitSlot, String>.from(_worn);
    for (final entry in OutfitService.worn.value.entries.toList()) {
      if (target[entry.key] != entry.value) {
        final current = outfitById(entry.value);
        if (current != null) await OutfitService.wear(current);
      }
    }
    for (final id in target.values) {
      if (!OutfitService.wears(id)) {
        final o = outfitById(id);
        if (o != null) await OutfitService.wear(o);
      }
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeService.current.value;
    final p = theme.p;
    final frame = _currentFrame;
    final skins = MascotSkin.available.toList()..sort();

    return Scaffold(
      backgroundColor: p.bg,
      body: WorldBackground(
        theme: theme,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: [
                    _roundButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    Expanded(
                      child: Center(
                        child: ValueListenableBuilder<String>(
                          valueListenable: MascotNameService.name,
                          builder: (context, mascotName, _) => Text(
                            'استوديو $mascotName',
                            style: FlatDecor.title(size: 20),
                          ),
                        ),
                      ),
                    ),
                    _saveButton(),
                  ],
                ),
              ),
              // اسم فرفوش: أول حاجة في التخصيص، وبيمشي مع كل الشاشات.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Container(
                  decoration: FlatDecor.card(radius: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.badge_rounded,
                        size: 18,
                        color: p.ink.withValues(alpha: 0.6),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _nameCtl,
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          maxLength: MascotNameService.maxLength,
                          style: flatCairo(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: p.ink,
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            counterText: '',
                            hintText: 'اسميه زي ما تحب',
                            hintStyle: flatCairo(
                              fontSize: 13,
                              color: p.ink.withValues(alpha: 0.45),
                            ),
                          ),
                          onSubmitted: (v) => _saveName(v),
                          onChanged: (v) {
                            if (v.trim().isNotEmpty) _saved = false;
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // المسرح
              Expanded(
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: const Alignment(0, 0.1),
                              radius: 0.75,
                              colors: [
                                p.accent.withValues(alpha: 0.20),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Center(
                        child: AnimatedScale(
                          scale: _zoom,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                          // نفس لمسة الشاشة الرئيسية: ضرب، دوخة، مسك وسحب،
                          // وإفلات بيرجّعه لمكانه على المسرح.
                          child: MascotTouch(
                            size: 236,
                            onHoldChanged: (held) {
                              // النسخة اللي وافق عليها المستخدم: وهو ماسك
                              // الحركة بتقف بجناح مفتوح، ولما يسيب ترجع.
                              if (held) {
                                _loop?.cancel();
                              } else {
                                _startLoop();
                              }
                            },
                            child: DressedMascot(
                              size: 236,
                              frame: frame,
                              skin: _skin.isEmpty ? null : _skin,
                              outfits: _worn.values.toList(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // أرضية المسرح: ظل بيضاوي تحت رجلين فرفوش بدل صندوق فاضي
                    // كان بيبان كعنصر ناقص على الشاشة.
                    IgnorePointer(
                      child: Container(
                        height: 34,
                        margin: const EdgeInsets.symmetric(horizontal: 54),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(60),
                          gradient: RadialGradient(
                            colors: [
                              p.ink.withValues(alpha: 0.16),
                              p.ink.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _controls(skins),
            ],
          ),
        ),
      ),
    );
  }

  /// زرار الحفظ الأساسي في الشاشة: كبير، مكتوب عليه «حفظ»، بشكل زرار
  /// التطبيق الأساسي (تعبئة + لسان سفلي). التنزيل مش موجود في الاستوديو
  /// أصلاً — كان أيقونة الحفظ القديمة اللي شكلها سهم تنزيل.
  Widget _saveButton() {
    final p = ThemeService.current.value.p;
    final done = _saved;
    return GestureDetector(
      onTap: _saving || done ? () {} : _save,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: FlatDecor.button(
          done ? p.mintDark : p.accent,
          radius: 15,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              done ? Icons.check_rounded : Icons.save_rounded,
              size: 19,
              color: done ? Colors.white : p.onTile,
            ),
            const SizedBox(width: 6),
            Text(
              done ? 'اتحفظ' : 'حفظ',
              style: flatCairo(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: done ? Colors.white : p.onTile,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roundButton({required IconData icon, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: FlatColors.tileWhite,
          border: Border.all(color: FlatColors.border, width: 2),
        ),
        child: Icon(icon, size: 20, color: FlatColors.ink),
      ),
    );
  }

  /// الخزانة: تاب واحد مفتوح في المرة. تاب الشكل بيوري أشكال الطير، وباقي
  /// التابات كل واحد بيوري قطع خانته بس (راس/وش/رقبة/جسم/إضافات)، فمفيش
  /// شريط واحد فيه ٦٠ قطعة زي الأول.
  Widget _controls(List<String> skins) {
    final slot = _slotTab;
    final items = slot == null
        ? const <Outfit>[]
        : kOutfits.where((o) => o.slot == slot).toList();
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: FlatColors.border, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final entry in const [
                        (_Act.idle, 'واقف', Icons.accessibility_new_rounded),
                        (_Act.fly, 'طيران', Icons.flight_rounded),
                        (_Act.dig, 'حفر', Icons.landscape_rounded),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: _actChip(entry.$1, entry.$2, entry.$3),
                        ),
                    ],
                  ),
                ),
              ),
              _roundButton(
                icon: Icons.zoom_out_rounded,
                onTap: () => setState(
                  () => _zoom = (_zoom - 0.15).clamp(0.7, 1.6),
                ),
              ),
              const SizedBox(width: 6),
              _roundButton(
                icon: Icons.zoom_in_rounded,
                onTap: () => setState(
                  () => _zoom = (_zoom + 0.15).clamp(0.7, 1.6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // تابات الخزانة: ٦ تابات بأيقونة واسم، كلها باينة في صف واحد من غير
          // سحب — الطفل يشوف كل الأقسام قدامه على طول.
          Row(
            children: [
              Expanded(
                child: _tabChip(
                  label: 'الشكل',
                  icon: Icons.palette_rounded,
                  selected: slot == null,
                  onTap: () {
                    AudioService.playClick();
                    setState(() => _slotTab = null);
                  },
                ),
              ),
              for (final s in OutfitSlot.values) ...[
                const SizedBox(width: 5),
                Expanded(
                  child: _tabChip(
                    label: _slotLabel(s),
                    icon: _slotIcon(s),
                    selected: slot == s,
                    onTap: () {
                      AudioService.playClick();
                      setState(() => _slotTab = s);
                    },
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 86,
            child: slot == null
                ? _skinRail(skins)
                : _outfitRail(items),
          ),
          const SizedBox(height: 2),
          Text(
            slot == null
                ? 'شكل الطير · ${skins.length} شكل'
                : '${_slotLabel(slot)} · ${items.length} قطعة · قطعة واحدة في الخانة',
            style: FlatDecor.body(
              size: 12,
              color: FlatColors.ink.withValues(alpha: 0.65),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabChip({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          color: selected ? FlatColors.accent : FlatColors.bg,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected ? FlatColors.ink : FlatColors.border,
            width: selected ? 2 : 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: FlatColors.ink),
            const SizedBox(height: 1),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: FlatDecor.body(size: 10.5, color: FlatColors.ink).copyWith(
                  fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _skinRail(List<String> skins) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      itemCount: skins.length,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (context, i) {
        final id = skins[i];
        final selected = id == _skin;
        return GestureDetector(
          onTap: () {
            AudioService.playClick();
            setState(() {
              _skin = id;
              _saved = false;
            });
          },
          child: Container(
            width: 64,
            decoration: BoxDecoration(
              color: selected
                  ? FlatColors.accent.withValues(alpha: 0.22)
                  : FlatColors.bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? FlatColors.ink : FlatColors.border,
                width: selected ? 2 : 1.5,
              ),
            ),
            child: Center(
              child: DressedMascot(
                size: 52,
                frame: 'fr_idle1',
                skin: id,
                outfits: const <String>[],
              ),
            ),
          ),
        );
      },
    );
  }

  /// صف قطع الخانة المفتوحة. القطعة المتلبسة محاطة بلون الثيم وعليها علامة.
  Widget _outfitRail(List<Outfit> items) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (context, i) {
        final o = items[i];
        final on = _worn[o.slot] == o.id;
        return GestureDetector(
          onTap: () => _wearOutfit(o),
          child: Column(
            children: [
              Stack(
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: on
                          ? FlatColors.accent.withValues(alpha: 0.24)
                          : FlatColors.bg,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: on ? FlatColors.ink : FlatColors.border,
                        width: on ? 2.4 : 1.5,
                      ),
                    ),
                    padding: const EdgeInsets.all(6),
                    child: Image.asset(
                      o.icon,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.checkroom_rounded, size: 18),
                    ),
                  ),
                  if (on)
                    Positioned(
                      top: 3,
                      left: 3,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: FlatColors.ink,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 11,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              SizedBox(
                width: 64,
                child: Text(
                  o.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: FlatDecor.body(size: 10.5).copyWith(
                    fontWeight: on ? FontWeight.w800 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _actChip(_Act act, String label, IconData icon) {
    final on = _act == act;
    return GestureDetector(
      onTap: () => _setAct(act),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: on ? FlatColors.accent : FlatColors.bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: on ? FlatColors.ink : FlatColors.border,
            width: on ? 2 : 1.5,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: FlatColors.ink),
            const SizedBox(width: 5),
            Text(
              label,
              style: FlatDecor.body(
                size: 12.5,
                color: FlatColors.ink,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
