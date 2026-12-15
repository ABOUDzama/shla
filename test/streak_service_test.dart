import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/services/pet_wallet_service.dart';
import 'package:shella/services/streak_service.dart';

String day(int minus) {
  final now = DateTime.now();
  return StreakService.dayKey(
    DateTime(now.year, now.month, now.day).subtract(Duration(days: minus)),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PetWalletService.coins.value = PetWalletService.starterCoins;
  });

  test('three days in a row: streak 3, best 3, milestone reward paid once',
      () async {
    SharedPreferences.setMockInitialValues({
      'streak_days_v1': <String>[day(2), day(1)],
      'streak_last_seen_v1': 2,
    });
    final s = StreakService.instance;
    await s.reset();
    expect(s.streak, 2);
    expect(s.alive, isTrue);

    final before = PetWalletService.coins.value;
    await s.recordRound(DateTime.now());

    expect(s.streak, 3);
    expect(s.best, 3);
    expect(s.claimed(3), isTrue);
    expect(
      PetWalletService.coins.value,
      before + StreakService.rewards[3]!,
      reason: 'the 3-day milestone pays its coins the first time it is hit',
    );

    // Playing another round the same day must not pay the same milestone again.
    await s.recordRound(DateTime.now());
    expect(PetWalletService.coins.value, before + StreakService.rewards[3]!);
    expect(s.streak, 3);
  });

  test('a missed day breaks the streak and keeps the best', () async {
    SharedPreferences.setMockInitialValues({
      'streak_days_v1': <String>[day(4), day(3), day(2)],
      'streak_last_seen_v1': 3,
      'streak_best_v1': 3,
    });
    final s = StreakService.instance;
    await s.reset();

    expect(s.streak, 0, reason: 'yesterday and today are both unplayed');
    expect(s.alive, isFalse);
    expect(s.justBroke, isTrue);
    expect(s.best, 3, reason: 'the record survives the break');
  });

  test('streak stays alive while today is still unplayed', () async {
    SharedPreferences.setMockInitialValues({
      'streak_days_v1': <String>[day(3), day(2), day(1)],
      'streak_last_seen_v1': 3,
    });
    final s = StreakService.instance;
    await s.reset();

    expect(s.streak, 3);
    expect(s.alive, isTrue);
    expect(s.justBroke, isFalse);
  });

  test('a new run can earn the milestones again', () async {
    SharedPreferences.setMockInitialValues({
      'streak_days_v1': <String>[day(5), day(4), day(3)],
      'streak_last_seen_v1': 3,
      'streak_best_v1': 3,
      'streak_claimed_v1': <String>['3'],
      'streak_claimed_run_v1': day(5),
    });
    final s = StreakService.instance;
    await s.reset();
    expect(s.streak, 0);
    expect(s.claimed(3), isFalse, reason: 'the old run claims do not carry over');

    final before = PetWalletService.coins.value;
    await s.recordRound(DateTime.now());
    expect(s.streak, 1);
    expect(s.best, 3);

    await s.recordRound(DateTime.now());
    await s.recordRound(DateTime.now());
    // Two more days cannot be faked here, so check the ladder state instead:
    expect(s.nextMilestone, 3);
    expect(PetWalletService.coins.value, before);
  });

  test('next milestone is the first unclaimed one', () async {
    SharedPreferences.setMockInitialValues({
      'streak_days_v1': <String>[day(4), day(3), day(2), day(1)],
      'streak_last_seen_v1': 4,
    });
    final s = StreakService.instance;
    await s.reset();
    await s.recordRound(DateTime.now());
    expect(s.streak, 5);
    expect(s.nextMilestone, 7);
  });

  test('last seven days map matches the stored days', () async {
    SharedPreferences.setMockInitialValues({
      'streak_days_v1': <String>[day(6), day(3), day(0)],
    });
    final s = StreakService.instance;
    await s.reset();
    expect(s.lastSevenDays, <bool>[
      true, false, false, true, false, false, true,
    ]);
  });
}
