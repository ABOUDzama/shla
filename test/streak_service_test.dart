import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/services/streak_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Seeds the prefs mock and resets the singleton so each test is isolated.
  Future<StreakService> fresh(
      {List<String> days = const [],
      String todayDate = '',
      int todayCount = 0}) async {
    SharedPreferences.setMockInitialValues({
      'streak_days_v1': days,
      'streak_today_date_v1': todayDate,
      'streak_today_count_v1': todayCount,
    });
    final s = StreakService.instance;
    await s.reset();
    return s;
  }

  String key(DateTime t) => StreakService.dayKey(t);

  test('empty history: streak 0, today 0', () async {
    final s = await fresh();
    expect(s.streak, 0);
    expect(s.todayCount, 0);
    expect(s.todayDone, false);
  });

  test('one round today: streak 1, today 1', () async {
    final s = await fresh();
    await s.recordRound(DateTime.now());
    expect(s.todayCount, 1);
    expect(s.streak, 1);
    expect(s.todayDone, false);
  });

  test('goal reached: todayDone true', () async {
    final s = await fresh();
    for (var i = 0; i < StreakService.dailyGoal; i++) {
      await s.recordRound(DateTime.now());
    }
    expect(s.todayCount, StreakService.dailyGoal);
    expect(s.todayDone, true);
  });

  test('consecutive days ending today', () async {
    final now = DateTime.now();
    final days = [
      for (var i = 0; i < 5; i++) key(now.subtract(Duration(days: i))),
      // gap, then an older day that must NOT count
      key(now.subtract(const Duration(days: 7))),
    ];
    final s = await fresh(days: days, todayDate: key(now), todayCount: 1);
    expect(s.streak, 5);
  });

  test('today unplayed: streak alive from yesterday', () async {
    final now = DateTime.now();
    final days = [
      for (var i = 1; i <= 3; i++) key(now.subtract(Duration(days: i))),
    ];
    final s = await fresh(days: days);
    expect(s.streak, 3);
    expect(s.todayCount, 0);
  });

  test('today counter resets when stored date is yesterday', () async {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    final s = await fresh(
        days: [key(yesterday)], todayDate: key(yesterday), todayCount: 2);
    expect(s.todayCount, 0, reason: 'stored count belongs to yesterday');
    expect(s.streak, 1, reason: 'yesterday still keeps the streak alive');
  });

  test('gap longer than a day: streak broken', () async {
    final now = DateTime.now();
    final days = [
      key(now.subtract(const Duration(days: 2))),
      key(now.subtract(const Duration(days: 3))),
    ];
    final s = await fresh(days: days);
    expect(s.streak, 0);
  });
}
