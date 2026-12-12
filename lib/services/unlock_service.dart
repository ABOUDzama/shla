import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// الفتحة الواحدة: بوليان واحد بيقفل ويفتح الباكات الإضافية والشكليات.
/// مفيش اشتراك، مفيش إعلانات، ومفيش أي شراء هنا — الفلاج بيتقري من التخزين
/// المحلي وبيتغير من الإعدادات لحد ما الدفع نفسه يتفعّل.
class UnlockService {
  static const String _kUnlock = 'shla_unlock_v1';
  static const String _kFrame = 'shla_frame_v1';
  static const String _kTitle = 'shla_title_v1';

  /// المفتاح الوحيد اللي كل حاجة مقفولة عليه.
  static final ValueNotifier<bool> unlocked = ValueNotifier<bool>(false);

  static final ValueNotifier<String?> frame = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> title = ValueNotifier<String?>(null);

  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    unlocked.value = _prefs!.getBool(_kUnlock) ?? false;
    frame.value = _prefs!.getString(_kFrame);
    title.value = _prefs!.getString(_kTitle);
  }

  static Future<void> setUnlocked(bool value) async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setBool(_kUnlock, value);
    unlocked.value = value;
    // لو القفل رجع، الشكليات المختارة بترجع للعادي كمان.
    if (!value) {
      await setFrame(null);
      await setTitle(null);
    }
  }

  static Future<void> setFrame(String? id) async {
    _prefs ??= await SharedPreferences.getInstance();
    if (id == null) {
      await _prefs!.remove(_kFrame);
    } else {
      await _prefs!.setString(_kFrame, id);
    }
    frame.value = id;
  }

  static Future<void> setTitle(String? value) async {
    _prefs ??= await SharedPreferences.getInstance();
    if (value == null) {
      await _prefs!.remove(_kTitle);
    } else {
      await _prefs!.setString(_kTitle, value);
    }
    title.value = value;
  }

  @visibleForTesting
  static void resetForTest({bool? isUnlocked}) {
    unlocked.value = isUnlocked ?? false;
    frame.value = null;
    title.value = null;
  }
}
