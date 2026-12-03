import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ستريك الشلة: daily play streak behind the home-screen widgets.
///
/// Every finished round (ResultsService.recordWin) calls [recordRound].
/// Days the user played at least one round persist as a set of yyyy-mm-dd
/// keys; the streak is the run of consecutive days ending today (or
/// yesterday, while today is still unplayed). Pure SharedPreferences: no
/// network. History in ResultsService is capped, so streak days are stored
/// separately and never trimmed by it.
class StreakService extends ChangeNotifier {
  static final StreakService instance = StreakService._();
  StreakService._();

  static const _daysKey = 'streak_days_v1';
  static const _todayDateKey = 'streak_today_date_v1';
  static const _todayCountKey = 'streak_today_count_v1';

  /// Rounds per day that "finish" the day on the widget.
  static const dailyGoal = 3;

  Set<String> _days = {};
  String _todayDate = '';
  int _todayCount = 0;
  bool _loaded = false;

  static String dayKey(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _days = (prefs.getStringList(_daysKey) ?? const []).toSet();
      _todayDate = prefs.getString(_todayDateKey) ?? '';
      _todayCount = prefs.getInt(_todayCountKey) ?? 0;
      // A new day resets the "today" counter.
      if (_todayDate != dayKey(DateTime.now())) {
        _todayDate = '';
        _todayCount = 0;
      }
      _loaded = true;
    } catch (e) {
      debugPrint('StreakService.load failed: $e');
    }
  }

  /// Records one finished round. Called by ResultsService after a win is
  /// saved (already deduped by round id there).
  Future<void> recordRound(DateTime at) async {
    if (!_loaded) await load();
    final key = dayKey(at);
    _days.add(key);
    if (_todayDate == key) {
      _todayCount += 1;
    } else {
      _todayDate = key;
      _todayCount = 1;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final days = _days.toList()..sort();
      // Keep the last 400 active days; streaks older than that are done.
      final trimmed = days.length > 400
          ? days.sublist(days.length - 400)
          : days;
      await prefs.setStringList(_daysKey, trimmed);
      await prefs.setString(_todayDateKey, _todayDate);
      await prefs.setInt(_todayCountKey, _todayCount);
    } catch (e) {
      debugPrint('StreakService.recordRound failed: $e');
    }
    notifyListeners();
  }

  /// Clears in-memory state so each test starts from its seeded prefs.
  @visibleForTesting
  Future<void> reset() async {
    _days = {};
    _todayDate = '';
    _todayCount = 0;
    _loaded = false;
    await load();
  }

  /// Rounds played today (0 when the stored day is not today).
  int get todayCount => _todayDate == dayKey(DateTime.now()) ? _todayCount : 0;

  bool get todayDone => todayCount >= dailyGoal;

  /// Consecutive played days ending today, or ending yesterday while today
  /// is still unplayed (the streak is alive until the day ends).
  int get streak {
    final now = DateTime.now();
    var cursor = DateTime(now.year, now.month, now.day);
    if (!_days.contains(dayKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!_days.contains(dayKey(cursor))) return 0;
    }
    var n = 0;
    while (_days.contains(dayKey(cursor))) {
      n += 1;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return n;
  }
}
