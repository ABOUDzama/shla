import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/services/daily_box_service.dart';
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
    PetWalletService.coins.value = PetWalletService.starterCoins;
  });

  test('first open of the day pays and locks until tomorrow', () async {
    SharedPreferences.setMockInitialValues({});
    await StreakService.instance.reset();
    await DailyBoxService.instance.reset();

    final box = DailyBoxService.instance;
    expect(box.canClaim, isTrue);
    expect(box.reward, DailyBoxService.baseReward);

    final before = PetWalletService.coins.value;
    final got = await box.claim();
    expect(got, DailyBoxService.baseReward);
    expect(PetWalletService.coins.value, before + DailyBoxService.baseReward);
    expect(box.canClaim, isFalse);

    // A second tap the same day pays nothing.
    expect(await box.claim(), 0);
    expect(PetWalletService.coins.value, before + DailyBoxService.baseReward);
  });

  test('the reward grows with the streak', () async {
    SharedPreferences.setMockInitialValues({
      'streak_days_v1': <String>[day(4), day(3), day(2), day(1)],
    });
    await StreakService.instance.reset();
    await DailyBoxService.instance.reset();

    expect(StreakService.instance.streak, 4);
    expect(
      DailyBoxService.instance.reward,
      DailyBoxService.baseReward + 4 * DailyBoxService.perStreakDay,
    );
  });

  test('the streak bonus stops at the cap', () async {
    SharedPreferences.setMockInitialValues({
      'streak_days_v1': <String>[
        day(12),
        day(11),
        day(10),
        day(9),
        day(8),
        day(7),
        day(6),
        day(5),
        day(4),
        day(3),
        day(2),
        day(1),
      ],
    });
    await StreakService.instance.reset();
    await DailyBoxService.instance.reset();

    expect(StreakService.instance.streak, 12);
    expect(
      DailyBoxService.instance.reward,
      DailyBoxService.baseReward + DailyBoxService.maxStreakBonus,
    );
  });

  test('yesterday\'s open does not block today', () async {
    SharedPreferences.setMockInitialValues({'daily_box_last_v1': day(1)});
    await StreakService.instance.reset();
    await DailyBoxService.instance.reset();
    expect(DailyBoxService.instance.canClaim, isTrue);
  });
}
