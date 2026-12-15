import 'package:flutter/material.dart';

import '../mascot/outfit_registry.dart';
import '../services/pet_shop_service.dart';
import '../services/pet_wallet_service.dart';
import '../theme/app_themes.dart';
import '../theme/design_system.dart';
import '../theme/flat_theme.dart';
import '../theme/theme_world.dart';
import '../widgets/pet_coin_pill.dart';
import '../widgets/shla_coin.dart';

/// محل الشلة: اللبس والثيمات، بالعملة اللي بتتجمع من الرعاية والألعاب.
class PetShopScreen extends StatefulWidget {
  const PetShopScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<PetShopScreen> createState() => _PetShopScreenState();
}

class _PetShopScreenState extends State<PetShopScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs =
      TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
  String? _toast;
  int _toastKey = 0;
  final Set<String> _popping = <String>{};

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _showToast(String text) {
    setState(() {
      _toast = text;
      _toastKey++;
    });
    Future<void>.delayed(const Duration(milliseconds: 1600), () {
      if (mounted && _toast == text) setState(() => _toast = null);
    });
  }

  Future<void> _tapOutfit(Outfit o) async {
    if (PetShopService.ownsOutfit(o.id)) {
      await PetShopService.toggleOutfit(o.id);
      setState(() => _popping.add(o.id));
      _showToast(PetShopService.isEquipped(o.id) ? 'فرفوش لبس ${o.label}' : 'قلعنا ${o.label}');
      return;
    }
    final price = PetShopService.outfitPrice(o.id);
    if (!PetWalletService.canAfford(price)) {
      final need = price - PetWalletService.coins.value;
      _showToast('محتاج $need عملة كمان');
      return;
    }
    final ok = await PetWalletService.spend(price);
    if (!ok) return;
    await PetShopService.grantOutfit(o.id);
    await PetShopService.toggleOutfit(o.id);
    setState(() => _popping.add(o.id));
    _showToast('${o.label} بقى على فرفوش');
  }

  Future<void> _tapTheme(ShlaTheme t) async {
    if (PetShopService.ownsTheme(t.id)) {
      await ThemeService.setTheme(t.id, unlocked: true);
      setState(() {});
      _showToast('الثيم بقى ${t.name}');
      return;
    }
    final price = PetShopService.themePrice(t);
    if (!PetWalletService.canAfford(price)) {
      final need = price - PetWalletService.coins.value;
      _showToast('محتاج $need عملة كمان');
      return;
    }
    final ok = await PetWalletService.spend(price);
    if (!ok) return;
    await PetShopService.grantTheme(t.id);
    await ThemeService.setTheme(t.id, unlocked: true);
    setState(() {});
    _showToast('فتحت ثيم ${t.name}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            Column(
              children: <Widget>[
                _header(),
                _tabBar(),
                Expanded(
                  child: TabBarView(
                    controller: _tabs,
                    children: <Widget>[
                      _outfitsGrid(),
                      _themesGrid(),
                    ],
                  ),
                ),
              ],
            ),
            if (_toast != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 28,
                child: Center(
                  key: ValueKey<int>(_toastKey),
                  child: _Toast(text: _toast!),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, Ds.gutter, 4),
      child: Row(
        children: <Widget>[
          Semantics(
            button: true,
            label: 'رجوع',
            child: GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 42,
                height: 42,
                decoration: FlatDecor.card(radius: 14),
                child: const Icon(Icons.arrow_back_rounded,
                    size: 22, color: Color(0xFF2A2A2A)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'محل الشلة',
                  style: flatCairo(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ),
                Text(
                  'اشتري بعملة الشلة اللي جمعتها من رعاية فرفوش',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: flatCairo(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: FlatColors.ink.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          const PetCoinPill(),
        ],
      ),
    );
  }

  Widget _tabBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Ds.gutter, 8, Ds.gutter, 10),
      child: Container(
        height: 44,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: FlatColors.border, width: 1.5),
        ),
        child: AnimatedBuilder(
          animation: _tabs,
          builder: (context, _) {
            return Row(
              children: <Widget>[
                _tab('اللبس', 0, Icons.dry_cleaning_rounded),
                _tab('الثيمات', 1, Icons.palette_rounded),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _tab(String label, int index, IconData icon) {
    final bool active = _tabs.index == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _tabs.animateTo(index);
          setState(() {});
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: active ? FlatColors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon,
                  size: 18,
                  color: active ? Colors.white : FlatColors.ink.withValues(alpha: 0.55)),
              const SizedBox(width: 6),
              Text(
                label,
                style: flatCairo(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: active ? Colors.white : FlatColors.ink.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _outfitsGrid() {
    final items = kOutfits;
    return ValueListenableBuilder<Set<String>>(
      valueListenable: PetShopService.ownedOutfits,
      builder: (context, owned, _) {
        return ValueListenableBuilder<List<String>>(
          valueListenable: PetShopService.equipped,
          builder: (context, worn, _) {
            return GridView.builder(
              padding: const EdgeInsets.fromLTRB(Ds.gutter, 2, Ds.gutter, 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.82,
              ),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final o = items[i];
                final bool isOwned = owned.contains(o.id);
                final bool isWorn = worn.contains(o.id);
                return _OutfitCard(
                  outfit: o,
                  price: PetShopService.outfitPrice(o.id),
                  owned: isOwned,
                  worn: isWorn,
                  pop: _popping.remove(o.id),
                  onTap: () => _tapOutfit(o),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _themesGrid() {
    return ValueListenableBuilder<Set<String>>(
      valueListenable: PetShopService.ownedThemes,
      builder: (context, owned, _) {
        return ValueListenableBuilder<ShlaTheme>(
          valueListenable: ThemeService.current,
          builder: (context, current, _) {
            return GridView.builder(
              padding: const EdgeInsets.fromLTRB(Ds.gutter, 2, Ds.gutter, 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.78,
              ),
              itemCount: kThemes.length,
              itemBuilder: (context, i) {
                final t = kThemes[i];
                return _ThemeCard(
                  theme: t,
                  price: PetShopService.themePrice(t),
                  owned: owned.contains(t.id),
                  active: current.id == t.id,
                  onTap: () => _tapTheme(t),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _OutfitCard extends StatelessWidget {
  const _OutfitCard({
    required this.outfit,
    required this.price,
    required this.owned,
    required this.worn,
    required this.onTap,
    this.pop = false,
  });

  final Outfit outfit;
  final int price;
  final bool owned;
  final bool worn;
  final bool pop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: pop ? 0.94 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: Container(
          decoration: BoxDecoration(
            color: FlatColors.tileWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: worn ? FlatColors.accent : FlatColors.border,
              width: worn ? 2.4 : 1.4,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: <Widget>[
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.all(6),
                      child: Image.asset(
                        outfit.icon,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.checkroom_rounded,
                          size: 40,
                          color: Color(0xFFCFCFCF),
                        ),
                      ),
                    ),
                    if (worn)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: const BoxDecoration(
                            color: Color(0xFF1E9E52),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.check_rounded,
                              size: 16, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      outfit.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: flatCairo(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: FlatColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _priceChip(owned: owned, price: price),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _priceChip({required bool owned, required int price}) {
    if (owned) {
      return Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFE9F7EF),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(
            worn ? 'متلبوس دلوقتي' : 'متباع — دوس تلبّسه',
            style: flatCairo(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF1E7B45),
            ),
          ),
        ),
      );
    }
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const ShlaCoin(size: 13),
          const SizedBox(width: 4),
          Text(
            '$price',
            style: flatCairo(
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
              color: const Color(0xFF7A5200),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.theme,
    required this.price,
    required this.owned,
    required this.active,
    required this.onTap,
  });

  final ShlaTheme theme;
  final int price;
  final bool owned;
  final bool active;
  final VoidCallback onTap;

  /// بار صغير جوه المعاينة: بيمثّل سطر كلام من غير حروف.
  Widget _bar(Color c, double w, double h) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(h),
        ),
      );

  Widget _pill(Color c, {Color? border, double w = 24}) => Container(
        width: w,
        height: 10,
        margin: const EdgeInsetsDirectional.only(end: 4),
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(6),
          border: border == null ? null : Border.all(color: border, width: 1.2),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = theme.p;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(
          color: p.bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? p.accent : p.border,
            width: active ? 2.4 : 1.4,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: <Widget>[
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                child: Column(
                  children: <Widget>[
                    // شريط علوي بلون الثيم الغامق، زي هيدر الشاشات جوه اللعبة.
                    Container(
                      height: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: <Color>[p.heroA, p.heroB],
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: <Widget>[
                          _bar(Colors.white.withValues(alpha: 0.92), 34, 5),
                          const Spacer(),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: p.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // كارت حقيقي بشكل الثيم: نفس الحدود والحواف والظل.
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(7),
                        decoration: ShlaSurfaces.cardFor(theme, radius: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            _bar(p.ink.withValues(alpha: 0.34), 52, 5),
                            const SizedBox(height: 4),
                            _bar(p.ink.withValues(alpha: 0.16), 34, 4),
                            const Spacer(),
                            Row(
                              children: <Widget>[
                                _pill(p.accent),
                                _pill(p.surface, border: p.border),
                                _pill(p.ink.withValues(alpha: 0.12), w: 14),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    // زراير الثيم بشكلها.
                    Container(
                      height: 16,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: <Color>[p.accent, p.heroA],
                        ),
                        borderRadius: BorderRadius.circular(
                          theme.p.buttonStyle == ShlaButtonStyle.sharp ? 3 : 9,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: _bar(Colors.white.withValues(alpha: 0.85), 30, 4),
                    ),
                    const SizedBox(height: 9),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          theme.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: flatCairo(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: p.ink,
                          ),
                        ),
                        Text(
                          theme.rarity,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: flatCairo(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: p.ink.withValues(alpha: 0.60),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!owned)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const ShlaCoin(size: 14),
                        const SizedBox(width: 3),
                        Text(
                          '$price',
                          style: flatCairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: p.ink.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Toast extends StatelessWidget {
  const _Toast({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.85, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      builder: (context, v, child) => Transform.scale(scale: v, child: child),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          text,
          style: flatCairo(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
