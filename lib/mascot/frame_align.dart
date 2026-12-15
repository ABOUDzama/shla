import 'dart:convert';

import 'package:flutter/services.dart';

/// محاذاة الفريمات: كل فريم في الريج مرسوم على حدة، فبعضهم طالع أكبر أو
/// أوطى شوية من التاني. النتيجة على الشاشة إن الطير بيقفز وبيكبر ويصغر بين
/// فريم وفريم (فلاش). الأرقام هنا محسوبة من `tool/anim_audit.py` وبتتطبّق
/// على الفريم واللبس مع بعض، لأن اللبس بيتحسب من لاند مارك الفريم: لو
/// حرّكنا الصورة لوحدها الهدوم هتزح.
///
/// الشكل في `assets/mascot_rig/frames/align.json`:
///   { "<skin>": { "<frame>": [scale, dyFractionOfCanvas] } }
///
/// - الوقوف (fr_idle*): تصحيح المقاس + محاذاة خط القدم، لأن الوقوف لازم
///   يكون ثابت تمامًا.
/// - الطيران (base / fl_*): تصحيح المقاس بس. الحركة الرأسية في الطيران
///   مقصودة، فمش بنلمسها.
class FrameAlign {
  static Map<String, Map<String, List<double>>>? _data;
  static bool _loaded = false;

  /// سويتش للهارنس بس: بيقفل التصحيح عشان نقدر نصور "قبل" و"بعد" من نفس
  /// البيلد. التطبيق نفسه مابيلمسوش أبدًا.
  static bool enabled = true;

  static Future<void> preload() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final raw =
          await rootBundle.loadString('assets/mascot_rig/frames/align.json');
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final out = <String, Map<String, List<double>>>{};
      decoded.forEach((skin, frames) {
        final m = <String, List<double>>{};
        (frames as Map<String, dynamic>).forEach((frame, pair) {
          m[frame] = (pair as List<dynamic>)
              .map((e) => (e as num).toDouble())
              .toList();
        });
        out[skin] = m;
      });
      _data = out;
    } catch (_) {
      // من غير الملف، كل حاجة بترجع زي ما كانت: مفيش تصحيح ومفيش كسر.
      _data = null;
    }
  }

  /// (معامل التكبير، إزاحة رأسية كنسبة من الكانفس)
  static (double, double) forFrame(String skin, String frame) {
    if (!enabled) return (1.0, 0.0);
    final d = _data;
    if (d == null) return (1.0, 0.0);
    final entry = d[skin]?[frame];
    if (entry == null || entry.length < 2) return (1.0, 0.0);
    return (entry[0], entry[1]);
  }

  static bool get hasData => _data != null;
}
