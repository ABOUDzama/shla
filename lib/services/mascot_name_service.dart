import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../mascot/mascot_controller.dart';

/// اسم فرفوش: اللاعب يقدر يسمّيه زي ما يحب، والاسم بيتخزن محليًا.
/// الافتراضي هو الاسم اللي التطبيق كله بيعرفه (فرفوش)، فأي شاشة بتقرأ
/// [kMascotName] تفضل شغالة زي ما هي.
class MascotNameService {
  MascotNameService._();

  static const String key = 'mascot_name_v1';
  static const int maxLength = 14;

  /// الاسم الحالي؛ أي شاشة بتسمع عليه بتتحدث لوحدها.
  static final ValueNotifier<String> name = ValueNotifier<String>(kMascotName);

  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = (prefs.getString(key) ?? '').trim();
      name.value = stored.isEmpty ? kMascotName : stored;
      _loaded = true;
    } catch (e) {
      debugPrint('MascotNameService.load failed: $e');
    }
  }

  /// بيرجّع false لو الاسم فاضي بعد التنضيف.
  static Future<bool> set(String value) async {
    final clean = value.trim();
    if (clean.isEmpty) return false;
    final clipped = clean.length > maxLength
        ? clean.substring(0, maxLength)
        : clean;
    name.value = clipped;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, clipped);
      _loaded = true;
    } catch (e) {
      debugPrint('MascotNameService.set failed: $e');
    }
    return true;
  }

  static Future<void> reset() async {
    name.value = kMascotName;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(key);
    } catch (_) {}
  }
}
