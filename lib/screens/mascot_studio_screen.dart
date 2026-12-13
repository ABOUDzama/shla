import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../mascot/dressed_mascot.dart';
import '../mascot/farfoush_rig.dart';
import '../mascot/mascot_touch.dart';
import '../mascot/mascot_skin.dart';
import '../mascot/outfit_registry.dart';
import '../services/audio_service.dart';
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
  final Set<String> _outfits = <String>{};
  double _zoom = 1.0;
  _Act _act = _Act.idle;
  int _frameIndex = 0;
  final math.Random _rnd = math.Random();
  Timer? _loop;
  bool _saving = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _outfits.addAll(OutfitService.ids);
    _startLoop();
    _loadSkin();
  }

  Future<void> _loadSkin() async {
    final id = await MascotSkin.load();
    if (mounted) setState(() => _skin = id);
  }

  @override
  void dispose() {
    _loop?.cancel();
    super.dispose();
  }

  /// فريمات الخوف: رفرفة غير منتظمة، لوي، رفس، تجمّد، وانطلاق.
  static const List<String> _fear = <String>[
    'fe_flapL', 'fe_flapR', 'fe_tuck', 'fe_kick', 'fe_flapR', 'fe_freeze',
    'fe_flapL', 'fe_kick', 'fe_burst',
  ];

  List<String> get _frames =>
      _heldInHand && kFearSkins.contains(_skin)
          ? _fear
          : switch (_act) {
              _Act.idle => _idle,
              _Act.fly || _Act.dig => _fly,
            };

  bool _heldInHand = false;


  String get _currentFrame => _frames[_frameIndex % _frames.length];

  int get _holdMs => _heldInHand
      ? (_currentFrame == 'fe_freeze' ? 240 : 55 + _rnd.nextInt(45))
      : switch (_act) {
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

  void _toggleOutfit(String id) {
    AudioService.playClick();
    setState(() {
      if (!_outfits.remove(id)) _outfits.add(id);
      _saved = false;
    });
  }

  Future<void> _save() async {
    AudioService.playSuccess();
    setState(() => _saving = true);
    await MascotSkin.set(_skin);
    // الخدمة بتلبّس خانة واحدة في المرة، فبنمشي على الفرق بين اللي متلبس
    // واللي في الاستوديو: نقلع اللي مش مختار وألبس الجديد.
    final target = <OutfitSlot, String>{};
    for (final id in _outfits) {
      final o = outfitById(id);
      if (o != null) target[o.slot] = o.id;
    }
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
                        child: Text(
                          'استوديو فرفوش',
                          style: FlatDecor.title(size: 20),
                        ),
                      ),
                    ),
                    _roundButton(
                      icon: _saved
                          ? Icons.check_rounded
                          : Icons.save_alt_rounded,
                      onTap: _saving || _saved ? () {} : _save,
                    ),
                  ],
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
                            size: 210,
                            onHoldChanged: (held) {
                              // ماسك: مايتجمّدش، يرفرف بسرعة على فريمات
                              // الطيران كأنه بيعافر. سايب: يرجع لدورته.
                              _heldInHand = held;
                              if (held) {
                                _startLoop();
                              } else {
                                _startLoop();
                              }
                            },
                            child: DressedMascot(
                              size: 210,
                              frame: frame,
                              skin: _skin.isEmpty ? null : _skin,
                              outfits: _outfits.toList(),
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

  Widget _controls(List<String> skins) {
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
          const SizedBox(height: 4),
          SizedBox(
            height: 62,
            child: ListView.separated(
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
                    width: 56,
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
                        size: 44,
                        frame: 'fr_idle1',
                        skin: id,
                        outfits: const <String>[],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'القطع (${kOutfits.length})',
            style: FlatDecor.body(
              size: 12.5,
              color: FlatColors.ink.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 78,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: kOutfits.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final o = kOutfits[i];
                final on = _outfits.contains(o.id);
                return GestureDetector(
                  onTap: () => _toggleOutfit(o.id),
                  child: Column(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: on
                              ? FlatColors.accent.withValues(alpha: 0.22)
                              : FlatColors.bg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: on ? FlatColors.ink : FlatColors.border,
                            width: on ? 2 : 1.5,
                          ),
                        ),
                        padding: const EdgeInsets.all(5),
                        child: Image.asset(
                          o.icon,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.checkroom_rounded, size: 18),
                        ),
                      ),
                      const SizedBox(height: 2),
                      SizedBox(
                        width: 56,
                        child: Text(
                          o.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: FlatDecor.body(size: 10.5),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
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
