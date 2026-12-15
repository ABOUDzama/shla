import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

import 'pet_notify_service.dart';
import 'results_service.dart';
import 'streak_service.dart';

/// التذكير الذكي: إشعار محلي واحد في اليوم، في الوقت اللي اللاعب عادةً
/// بيلعب فيه، وبس لو لسه ما لعبش. الرسالة بتتغير حسب حالته: لو سلسلته
/// شغالة بيفكّره بيها، ولو غايب كام يوم بيقوله بقاله قد إيه.
class ReminderService {
  ReminderService._();

  static const String _enabledKey = 'smart_reminder_v1';
  static const int notificationId = 7301;

  /// الساعة الافتراضية لو مفيش تاريخ لعب (٨ مساءً).
  static const int defaultHour = 20;

  /// أقل مدة بين الوقت الحالي والموعد، عشان مايتجدولش إشعار في الماضي.
  static const Duration minLead = Duration(minutes: 10);

  static bool _enabled = true;
  static bool _loaded = false;

  static bool get enabled => _enabled;

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_enabledKey) ?? true;
      _loaded = true;
    } catch (e) {
      debugPrint('ReminderService.load: $e');
    }
  }

  static Future<void> setEnabled(bool value) async {
    _enabled = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_enabledKey, value);
    } catch (e) {
      debugPrint('ReminderService.setEnabled: $e');
    }
    if (value) {
      await sync();
    } else {
      await PetNotifyService.cancel(notificationId);
    }
  }

  /// الساعة اللي اللاعب بيلعب فيها عادةً: أكتر ساعة اتكررت في آخر ٢٠ ماتش.
  static int usualHourOf(List<MatchResult> results) {
    if (results.isEmpty) return defaultHour;
    final counts = <int, int>{};
    for (final r in results.reversed.take(20)) {
      final h = DateTime.fromMillisecondsSinceEpoch(r.at).hour;
      counts[h] = (counts[h] ?? 0) + 1;
    }
    var bestHour = defaultHour;
    var bestCount = 0;
    counts.forEach((hour, count) {
      if (count > bestCount) {
        bestCount = count;
        bestHour = hour;
      }
    });
    return bestHour;
  }

  /// نص التذكير حسب غياب اللاعب وحال سلسلته.
  static ({String title, String body}) textFor({
    required int daysSincePlay,
    required int streak,
  }) {
    if (daysSincePlay <= 0) {
      return (
        title: 'فرفوش مستنيك',
        body: streak > 0
            ? 'سلسلتك $streak يوم — العب النهارده وخلّيها تكمل'
            : 'تعالى نلعب جولة سريعة قبل ما اليوم يخلص',
      );
    }
    if (daysSincePlay == 1) {
      return (
        title: 'يوم فات من غير لعب',
        body: 'فرفوش زعلان شوية. جولة واحدة ترجّع كل حاجة',
      );
    }
    return (
      title: 'بقالك $daysSincePlay أيام ما لعبتش',
      body: 'الشلة وحشتك؟ افتح واختار لعبة، فرفوش مستنيك',
    );
  }

  /// يعيد جدولة التذكير من الأول. بيتنده مع فتح التطبيق وبعد كل ماتش.
  static Future<void> sync({DateTime? now}) async {
    if (!_loaded) await load();
    if (!_enabled) {
      await PetNotifyService.cancel(notificationId);
      return;
    }
    tzdata.initializeTimeZones();
    final current = now ?? DateTime.now();
    final results = await ResultsService.instance.load();
    await StreakService.instance.load();

    DateTime? lastPlay;
    if (results.isNotEmpty) {
      lastPlay = DateTime.fromMillisecondsSinceEpoch(
        results.map((r) => r.at).reduce((a, b) => a > b ? a : b),
      );
    }
    final today = DateTime(current.year, current.month, current.day);
    final lastDay = lastPlay == null
        ? null
        : DateTime(lastPlay.year, lastPlay.month, lastPlay.day);
    final daysSince = lastDay == null
        ? 3
        : today.difference(lastDay).inDays;

    final hour = usualHourOf(results);
    var when = DateTime(current.year, current.month, current.day, hour);
    if (!when.isAfter(current.add(minLead))) {
      when = when.add(const Duration(days: 1));
    }
    final text = textFor(
      daysSincePlay: daysSince,
      streak: StreakService.instance.streak,
    );
    await PetNotifyService.schedule(
      id: notificationId,
      title: text.title,
      body: text.body,
      at: when,
      payload: 'reminder',
    );
  }
}
