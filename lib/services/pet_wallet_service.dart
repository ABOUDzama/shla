import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// عملة الشلة: رصيد واحد بيتجمع من الرعاية والألعاب، وبيتصرف في محل فرفوش.
///
/// الرصيد محفوظ على الجهاز (SharedPreferences) وبيتنشر لكل الشاشات عن طريق
/// ValueNotifier، فأي زيادة بتظهر في الهيدر على طول من غير ما الشاشة تعيد بناء
/// نفسها من الأول.
class PetWalletService {
  static const String _key = 'pet_coins_v1';

  /// البداية ٤٠ عملة: كفاية إن اللاعب يشتري أول حاجة من غير ما يحس إنه واقف
  /// على الصفر، ومش كفاية إنه يفتح المحل كله في أول دقيقة.
  static const int starterCoins = 40;

  static final ValueNotifier<int> coins = ValueNotifier<int>(starterCoins);

  /// كل زيادة بتطلع هنا عشان الهيدر يعمل أنيميشن «+٢» طايرة فوق الرصيد.
  static final StreamController<int> _gains = StreamController<int>.broadcast();
  static Stream<int> get gains => _gains.stream;

  static bool _loaded = false;

  static Future<void> init() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    coins.value = prefs.getInt(_key) ?? starterCoins;
    _loaded = true;
  }

  /// [silent] للزيادات اللي مش من اللاعب (تصحيح رصيد) من غير أنيميشن.
  static Future<void> add(int amount, {bool silent = false}) async {
    if (amount <= 0) return;
    coins.value = coins.value + amount;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, coins.value);
    if (!silent) _gains.add(amount);
  }

  static bool canAfford(int price) => coins.value >= price;

  /// بيخصم ويحفظ، وبيرجّع false لو الرصيد مش كفاية.
  static Future<bool> spend(int amount) async {
    if (amount <= 0) return true;
    if (coins.value < amount) return false;
    coins.value = coins.value - amount;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, coins.value);
    return true;
  }

  @visibleForTesting
  static void seed(int value) {
    coins.value = value;
    _loaded = true;
  }
}
