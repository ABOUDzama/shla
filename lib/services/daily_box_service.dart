import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pet_wallet_service.dart';
import 'streak_service.dart';

/// الصندوق اليومي: مكافأة واحدة كل يوم، وبتكبر مع سلسلة الأيام.
/// ١٠ عملات في اليوم الأول، و+٥ لكل يوم سلسلة لحد ٥٠ في اليوم الثامن.
/// SharedPreferences بس: اليوم اللي اتفتح فيه بيتخزن، فمفيش فتح مرتين.
class DailyBoxService extends ChangeNotifier {
  static final DailyBoxService instance = DailyBoxService._();
  DailyBoxService._();

  static const _lastKey = 'daily_box_last_v1';
  static const baseReward = 10;
  static const perStreakDay = 5;
  static const maxStreakBonus = 40; // 8 أيام سلسلة = 50 عملة

  String _lastDay = '';
  bool _loaded = false;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _lastDay = prefs.getString(_lastKey) ?? '';
      _loaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('DailyBoxService.load failed: $e');
    }
  }

  @visibleForTesting
  Future<void> reset() async {
    _lastDay = '';
    _loaded = false;
    await load();
  }

  String get _today => StreakService.dayKey(DateTime.now());

  bool get canClaim => _lastDay != _today;

  /// المكافأة النهارده، حسب السلسلة الحالية.
  int get reward {
    final bonus = (StreakService.instance.streak * perStreakDay)
        .clamp(0, maxStreakBonus)
        .toInt();
    return baseReward + bonus;
  }

  /// يفتح الصندوق. بترجّع عدد العملات اللي اتضافت، أو ٠ لو اتفتح قبل كده.
  Future<int> claim() async {
    if (!_loaded) await load();
    if (!canClaim) return 0;
    final coins = reward;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastKey, _today);
      _lastDay = _today;
    } catch (e) {
      debugPrint('DailyBoxService.claim failed: $e');
      return 0;
    }
    if (coins > 0) await PetWalletService.add(coins);
    notifyListeners();
    return coins;
  }
}
