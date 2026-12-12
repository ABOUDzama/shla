import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../mascot/outfit_registry.dart';

/// إيه اللي فرفوش لابسه دلوقتي: لبسة واحدة في كل خانة.
///
/// الخانات هي نفس مجموعات الخزانة اللي اللاعب شايفها (راس، وش، رقبة، جسم،
/// بهلواني)، فدوس على تايل بيغيّر لبس خانته بس: تقدر تلبّس قبعة ونضارة مع
/// بعض، ودوس تاني على نفس التايل بيقلعه.
class OutfitService {
  static const String _key = 'worn_outfits_v2';

  /// المفتاح القديم: كان لبسة واحدة بس. بيتقرا مرة واحدة ويتحوّل للخانات.
  static const String _keyOld = 'worn_outfit';

  /// فاضية معناها من غير لبس في الخانة دي.
  static final ValueNotifier<Map<OutfitSlot, String>> worn =
      ValueNotifier<Map<OutfitSlot, String>>(<OutfitSlot, String>{});

  static SharedPreferences? _prefs;
  static bool _loaded = false;

  /// اللي متلبس دلوقتي بالترتيب اللي بيتحط بيه على الطير.
  static List<String> get ids => worn.value.values.toList();

  static bool wears(String id) => worn.value.containsValue(id);

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    _prefs = await SharedPreferences.getInstance();
    // مايتكتبش فوق حاجة اتحددت قبل التحميل (الهارنس بيفرض لبس للتصوير).
    if (worn.value.isNotEmpty) return;
    final raw = _prefs?.getString(_key);
    if (raw != null && raw.isNotEmpty) {
      final next = <OutfitSlot, String>{};
      final map = jsonDecode(raw);
      if (map is Map) {
        map.forEach((k, v) {
          final slot = _slotByName(k.toString());
          if (slot != null && v is String && outfitById(v) != null) {
            next[slot] = v;
          }
        });
      }
      worn.value = next;
      return;
    }
    final old = _prefs?.getString(_keyOld) ?? '';
    final outfit = old.isEmpty ? null : outfitById(old);
    if (outfit != null) worn.value = <OutfitSlot, String>{outfit.slot: outfit.id};
  }

  /// بيلبّس اللبس في خانته، ولو هو متلبس خلاص بيقلعه.
  static Future<void> wear(Outfit o) async {
    final next = Map<OutfitSlot, String>.from(worn.value);
    if (next[o.slot] == o.id) {
      next.remove(o.slot);
    } else {
      next[o.slot] = o.id;
    }
    await _set(next);
  }

  /// بيتشال أي لبس الجسم الجديد مايقدرش يلبسه، بدل ما يفضل معلّق عليه غلط.
  static Future<void> dropUnsupported(String form) async {
    final next = Map<OutfitSlot, String>.from(worn.value);
    next.removeWhere((slot, id) {
      final o = outfitById(id);
      return o == null || !o.supportedOn(form);
    });
    if (next.length != worn.value.length) await _set(next);
  }

  static Future<void> _set(Map<OutfitSlot, String> next) async {
    worn.value = next;
    await _prefs?.setString(
      _key,
      jsonEncode(<String, String>{
        for (final e in next.entries) e.key.name: e.value,
      }),
    );
  }

  static OutfitSlot? _slotByName(String name) {
    for (final s in OutfitSlot.values) {
      if (s.name == name) return s;
    }
    return null;
  }
}
