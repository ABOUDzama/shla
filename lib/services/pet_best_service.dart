import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// أفضل نتيجة في كل ميني جيم، محفوظة على الجهاز.
///
/// كل جيم ليه مفتاح باسمه، والقيمة أعلى نتيجة وصلها اللاعب. الفايدة إن اللاعب
/// يبقى عنده حاجة يحسنها، والشاشة تعرف تقول «نتيجة جديدة» بدل ما كل جولة
/// تبدأ من الصفر كأن اللي قبلها محصلش.
class PetBestService {
  static const String _prefix = 'pet_best_';

  /// نسخة في الذاكرة عشان الشاشة تقرا من غير await.
  static final Map<String, int> values = <String, int>{};

  /// عشان الشاشات تسمع التغيير لو حبيت.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static Future<void> ensureLoaded(String game) async {
    if (values.containsKey(game)) return;
    final prefs = await SharedPreferences.getInstance();
    values[game] = prefs.getInt('$_prefix$game') ?? 0;
  }

  static int best(String game) => values[game] ?? 0;

  /// بيسجّل نتيجة الجولة وبيرجّع أفضل نتيجة بعدها، وكمان هل دي رقم قياسي.
  static Future<(int best, bool record)> record(String game, int score) async {
    await ensureLoaded(game);
    final before = values[game] ?? 0;
    if (score > before) {
      values[game] = score;
      revision.value = revision.value + 1;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('$_prefix$game', score);
      return (score, true);
    }
    return (before, false);
  }
}
