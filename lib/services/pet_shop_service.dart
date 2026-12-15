import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../mascot/outfit_registry.dart';
import '../theme/app_themes.dart';
import 'outfit_service.dart';

/// محل فرفوش: بيع الثيمات واللبس بعملة الشلة، وبيعرف إيه اللي متباع وإيه
/// اللي متلبوس دلوقتي. كل حاجة محفوظة على الجهاز.
///
/// القاعدة اللي ماشية في كل حاجة هنا: اللبس بيتلبس فورًا من غير ما تخرج من
/// المحل، والثيم بيتطبق على طول لأن الاتنين بيقروا من ValueNotifier واحد.
class PetShopService {
  static const String _ownedThemesKey = 'pet_owned_themes_v1';
  static const String _ownedOutfitsKey = 'pet_owned_outfits_v1';
  static const String _equippedKey = 'pet_equipped_v1';

  /// الثيم الأساسي مجاني ومالوش سعر، وبيبقى متباع من الأول.
  static const String freeThemeId = 'cream';

  static final ValueNotifier<Set<String>> ownedThemes =
      ValueNotifier<Set<String>>(<String>{freeThemeId});
  static final ValueNotifier<Set<String>> ownedOutfits =
      ValueNotifier<Set<String>>(<String>{});
  static final ValueNotifier<List<String>> equipped =
      ValueNotifier<List<String>>(<String>[]);

  static bool _loaded = false;

  static Future<void> init() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final t = prefs.getStringList(_ownedThemesKey) ?? <String>[];
    ownedThemes.value = <String>{freeThemeId, ...t};
    ownedOutfits.value = (prefs.getStringList(_ownedOutfitsKey) ?? <String>[]).toSet();
    equipped.value = prefs.getStringList(_equippedKey) ?? <String>[];
    _syncOutfits();
    _loaded = true;
  }

  // ---- الأسعار ----
  /// سعر اللبس بيتبع خانته: القبعة أرخص من البدلة الكاملة.
  static int outfitPrice(String id) {
    final o = outfitById(id);
    if (o == null) return 60;
    switch (o.slot) {
      case OutfitSlot.head:
        return 45;
      case OutfitSlot.face:
        return 35;
      case OutfitSlot.neck:
        return 40;
      case OutfitSlot.body:
        return 70;
      case OutfitSlot.fun:
        return 90;
    }
  }

  /// سعر الثيم حسب ندرته المكتوبة في الكتالوج.
  static int themePrice(ShlaTheme t) {
    switch (t.rarity) {
      case 'أسطوري':
        return 220;
      case 'نادر':
        return 140;
      default:
        return 0;
    }
  }

  /// اللبس اللي المحل لبّسه هو نفسه اللي بيتلبس على الطير في كل التطبيق:
  /// [OutfitService.worn] هو الخريطة الوحيدة اللي الرسم بيقرا منها، فلو
  /// سيبنا المحل بيكتب في مكان تاني الطير بيطلع بلا لبس أو بلبس قديم.
  static void _syncOutfits() {
    final next = <OutfitSlot, String>{};
    for (final id in equipped.value) {
      final o = outfitById(id);
      if (o != null) next[o.slot] = id;
    }
    OutfitService.worn.value = next;
  }

  static bool ownsOutfit(String id) => ownedOutfits.value.contains(id);
  static bool ownsTheme(String id) => ownedThemes.value.contains(id);
  static bool isEquipped(String id) => equipped.value.contains(id);

  /// بيشتري اللبس ويحفظه. الرصيد بيتخصم في [PetWalletService] قبل النداء.
  static Future<void> grantOutfit(String id) async {
    ownedOutfits.value = <String>{...ownedOutfits.value, id};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_ownedOutfitsKey, ownedOutfits.value.toList());
  }

  static Future<void> grantTheme(String id) async {
    ownedThemes.value = <String>{...ownedThemes.value, id};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_ownedThemesKey, ownedThemes.value.toList());
  }

  /// بيلبّس/بيقلع. كل خانة بتاخد لبسة واحدة: لبس جديد في نفس الخانة بيشيل
  /// القديم، فاللاعب يقدر يلبّس قبعة ونضارة وسلسلة مع بعض.
  static Future<bool> toggleOutfit(String id) async {
    if (!ownsOutfit(id)) return false;
    final o = outfitById(id);
    if (o == null) return false;
    final list = <String>[...equipped.value];
    if (list.contains(id)) {
      list.remove(id);
    } else {
      list.removeWhere((e) {
        final other = outfitById(e);
        return other != null && other.slot == o.slot;
      });
      list.add(id);
    }
    equipped.value = list;
    _syncOutfits();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_equippedKey, list);
    return true;
  }

  static Future<void> unequipAll() async {
    equipped.value = <String>[];
    _syncOutfits();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_equippedKey, <String>[]);
  }
}
