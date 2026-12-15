import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pet_wallet_service.dart';

/// ستريك الشلة: سلسلة الأيام اللي اللاعب لعب فيها ورا بعضها.
///
/// كل جولة تخلص (ResultsService.recordWin) بتنادي [recordRound]. الأيام اللي
/// اتلعبت بتتخزن كـ yyyy-mm-dd، والسلسلة هي الأيام المتتالية اللي بتنتهي
/// النهارده (أو إمبارح لو النهارده لسه ما اتلعبش، عشان السلسلة تفضل حيّة
/// لحد آخر اليوم). SharedPreferences بس: مفيش شبكة. تاريخ الماتشات في
/// ResultsService محدود الطول، فالأيام بتتخزن هنا لوحدها.
///
/// المكافآت: عند ٣ و٧ و١٤ و٣٠ يوم بتتحوّل عملات مرة واحدة في كل «دورة»
/// سلسلة. دورة السلسلة بتتغيّر لما السلسلة تتقطع وتتبني من جديد، فالمكافأة
/// بترجع تتاح في الدورة الجديدة.
class StreakService extends ChangeNotifier {
  static final StreakService instance = StreakService._();
  StreakService._();

  static const _daysKey = 'streak_days_v1';
  static const _todayDateKey = 'streak_today_date_v1';
  static const _todayCountKey = 'streak_today_count_v1';
  static const _bestKey = 'streak_best_v1';
  static const _claimedKey = 'streak_claimed_v1';
  static const _claimedRunKey = 'streak_claimed_run_v1';
  static const _lastStreakKey = 'streak_last_seen_v1';

  /// Rounds per day that "finish" the day on the widget.
  static const dailyGoal = 3;

  /// أيام السلسلة اللي عليها مكافأة، والقيمة بالعملات.
  static const List<int> milestones = <int>[3, 7, 14, 30];
  static const Map<int, int> rewards = <int, int>{3: 30, 7: 80, 14: 200, 30: 500};

  Set<String> _days = {};
  String _todayDate = '';
  int _todayCount = 0;
  int _best = 0;
  int _lastStreak = 0;
  Set<int> _claimed = {};
  String _claimedRun = '';
  int? _pendingMilestone;
  bool _loaded = false;

  static String dayKey(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _days = (prefs.getStringList(_daysKey) ?? const []).toSet();
      _todayDate = prefs.getString(_todayDateKey) ?? '';
      _todayCount = prefs.getInt(_todayCountKey) ?? 0;
      _best = prefs.getInt(_bestKey) ?? 0;
      _lastStreak = prefs.getInt(_lastStreakKey) ?? 0;
      _claimed = (prefs.getStringList(_claimedKey) ?? const [])
          .map(int.tryParse)
          .whereType<int>()
          .toSet();
      _claimedRun = prefs.getString(_claimedRunKey) ?? '';
      // A new day resets the "today" counter.
      if (_todayDate != dayKey(DateTime.now())) {
        _todayDate = '';
        _todayCount = 0;
      }
      // رقم جديد لسلسلة جديدة = مكافآت الدورة دي لسه ما اتلمتش.
      if (_claimedRun != runStartKey) {
        _claimed = <int>{};
        _claimedRun = runStartKey;
      }
      await _persist(prefs);
      _loaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('StreakService.load failed: $e');
    }
  }

  Future<void> _persist(SharedPreferences prefs) async {
    final days = _days.toList()..sort();
    // Keep the last 400 active days; streaks older than that are done.
    final trimmed = days.length > 400 ? days.sublist(days.length - 400) : days;
    await prefs.setStringList(_daysKey, trimmed);
    await prefs.setString(_todayDateKey, _todayDate);
    await prefs.setInt(_todayCountKey, _todayCount);
    await prefs.setInt(_bestKey, _best);
    await prefs.setInt(_lastStreakKey, streak);
    await prefs.setStringList(
      _claimedKey,
      _claimed.map((e) => '$e').toList(),
    );
    await prefs.setString(_claimedRunKey, _claimedRun);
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
    final s = streak;
    if (s > _best) _best = s;
    // المكافأة بتتصرف أول ما السلسلة توصل الرقم، مرة واحدة في الدورة.
    final start = runStartKey;
    if (start != _claimedRun) {
      _claimed = <int>{};
      _claimedRun = start;
    }
    for (final m in milestones) {
      if (s >= m && !_claimed.contains(m)) {
        _claimed.add(m);
        _pendingMilestone = m;
        final coins = rewards[m] ?? 0;
        if (coins > 0) {
          try {
            await PetWalletService.add(coins);
          } catch (e) {
            debugPrint('StreakService reward failed: $e');
          }
        }
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await _persist(prefs);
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
    _best = 0;
    _lastStreak = 0;
    _claimed = {};
    _claimedRun = '';
    _pendingMilestone = null;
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

  /// أعلى سلسلة وصلها اللاعب.
  int get best => _best > streak ? _best : streak;

  /// السلسلة شغالة؟ (النهارده أو إمبارح اتلعب)
  bool get alive => streak > 0;

  /// السلسلة كانت شغالة واتقطعت: فرفوش بيزعل.
  bool get justBroke => _lastStreak > 0 && streak == 0;

  /// أول يوم في الدورة الحالية، زي yyyy-mm-dd.
  String get runStartKey {
    final now = DateTime.now();
    final s = streak;
    final d = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: s > 0 ? s - 1 : 0));
    return dayKey(d);
  }

  bool playedOn(DateTime day) => _days.contains(dayKey(day));

  /// هل اتصرفت مكافأة اليوم ده؟
  bool claimed(int milestone) => _claimed.contains(milestone);

  /// أول مكافأة لسه ما اتلمتش، أو null لو خد كل حاجة.
  int? get nextMilestone {
    for (final m in milestones) {
      if (!_claimed.contains(m) && streak < m) return m;
    }
    return null;
  }

  /// المكافأة اللي لسه اتفتحت ولسه ما اتحتفلش بيها في الشاشة.
  int? get pendingMilestone => _pendingMilestone;

  int? consumePendingMilestone() {
    final m = _pendingMilestone;
    _pendingMilestone = null;
    return m;
  }

  /// الأيام السبعة الأخيرة من الأقدم للأحدث، عشان شاشة السلسلة ترسمها.
  List<bool> get lastSevenDays {
    final now = DateTime.now();
    return List<bool>.generate(7, (i) {
      final d = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: 6 - i));
      return _days.contains(dayKey(d));
    });
  }
}
