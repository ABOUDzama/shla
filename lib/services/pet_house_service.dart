import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// احتياجات فرفوش في بيت الحيوان: أكل، طاقة، مزاج، نظافة.
///
/// نفس الأربع اللي بيقيسها Talking Tom، وكل واحدة بتقل بالوقت الحقيقي حتى لو
/// التطبيق مقفول، و«مستعجل» لما تنزل ٣٠٪ أو أقل — نفس حد المرجع. الأرقام
/// بتتخزن مع وقت آخر حساب، فاللي بيعدّي والتطبيق مقفول بيتحسب مرة واحدة عند
/// الفتح بدل ما يتنسي.
class PetNeeds {
  PetNeeds({
    this.hunger = 80,
    this.energy = 80,
    this.joy = 80,
    this.hygiene = 80,
  });

  /// ١٠٠ = شبعان/فايق/مبسوط/نضيف، ٠ = جعان/تعبان/زعلان/ملخبط.
  double hunger;
  double energy;
  double joy;
  double hygiene;

  double valueOf(PetNeed n) => switch (n) {
        PetNeed.hunger => hunger,
        PetNeed.energy => energy,
        PetNeed.joy => joy,
        PetNeed.hygiene => hygiene,
      };

  void add(PetNeed n, double v) {
    final next = (valueOf(n) + v).clamp(0.0, 100.0);
    switch (n) {
      case PetNeed.hunger:
        hunger = next;
      case PetNeed.energy:
        energy = next;
      case PetNeed.joy:
        joy = next;
      case PetNeed.hygiene:
        hygiene = next;
    }
  }

  /// أقل حاجة محتاجة اهتمام، أو null لو كله تمام.
  PetNeed? get urgent {
    PetNeed? worst;
    // الأرقام من ٠ لـ١٠٠، والمستعجل عند ٣٠ زي المرجع.
    var low = 30.0;
    for (final n in PetNeed.values) {
      final v = valueOf(n);
      if (v < low) {
        low = v;
        worst = n;
      }
    }
    return worst;
  }

  PetNeeds copy() => PetNeeds(
        hunger: hunger,
        energy: energy,
        joy: joy,
        hygiene: hygiene,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'hunger': hunger,
        'energy': energy,
        'joy': joy,
        'hygiene': hygiene,
      };

  static PetNeeds fromJson(Map<String, dynamic> m) => PetNeeds(
        hunger: (m['hunger'] as num?)?.toDouble() ?? 80,
        energy: (m['energy'] as num?)?.toDouble() ?? 80,
        joy: (m['joy'] as num?)?.toDouble() ?? 80,
        hygiene: (m['hygiene'] as num?)?.toDouble() ?? 80,
      );
}

enum PetNeed { hunger, energy, joy, hygiene }

/// أسماء الاحتياجات وأيقوناتها وألوانها، في مكان واحد عشان الشاشة والاختبار
/// يقروا نفس الحاجة.
extension PetNeedLook on PetNeed {
  String get label => switch (this) {
        PetNeed.hunger => 'جوع',
        PetNeed.energy => 'طاقة',
        PetNeed.joy => 'مزاج',
        PetNeed.hygiene => 'نظافة',
      };

  String get emoji => switch (this) {
        PetNeed.hunger => '🍓',
        PetNeed.energy => '⚡',
        PetNeed.joy => '💛',
        PetNeed.hygiene => '🫧',
      };

  /// الغرفة اللي بتشبع الحاجة دي — نفس تقسيم المرجع: أكل في المطبخ، نوم في
  /// الأوضة، دش في الحمام، لعب في الصالة.
  PetRoom get room => switch (this) {
        PetNeed.hunger => PetRoom.kitchen,
        PetNeed.energy => PetRoom.bedroom,
        PetNeed.joy => PetRoom.living,
        PetNeed.hygiene => PetRoom.bathroom,
      };
}

enum PetRoom { living, kitchen, bathroom, bedroom }

extension PetRoomLook on PetRoom {
  String get label => switch (this) {
        PetRoom.living => 'الصالة',
        PetRoom.kitchen => 'المطبخ',
        PetRoom.bathroom => 'الحمام',
        PetRoom.bedroom => 'أوضة النوم',
      };

  String get emoji => switch (this) {
        PetRoom.living => '🛋️',
        PetRoom.kitchen => '🍳',
        PetRoom.bathroom => '🛁',
        PetRoom.bedroom => '🛏️',
      };
}

/// الأكل اللي في التلاجة: كل نوع بيملا الجوع بمقدار، وبعضه بيفرح أكتر.
class PetFood {
  const PetFood(this.id, this.name, this.emoji, this.fill, {this.joy = 2});

  final String id;
  final String name;
  final String emoji;

  /// أرت الأكل اللي في البيت — نفس ستايل غرف البيت، بخلفية شفافة.
  String get image => 'assets/pet_house/food_$id.webp';

  /// قد إيه بيملا الجوع (٠–١٠٠).
  final double fill;

  /// قد إيه بيفرح.
  final double joy;

  static const List<PetFood> all = <PetFood>[
    PetFood('strawberry', 'فراولة', '🍓', 14, joy: 3),
    PetFood('apple', 'تفاحة', '🍎', 18, joy: 2),
    PetFood('carrot', 'جزر', '🥕', 16, joy: 1),
    PetFood('cake', 'تورتة', '🍰', 22, joy: 8),
    PetFood('banana', 'موزة', '🍌', 20, joy: 3),
    PetFood('milk', 'لبن', '🥛', 12, joy: 4),
  ];

  static PetFood? byId(String id) {
    for (final f in all) {
      if (f.id == id) return f;
    }
    return null;
  }
}

/// حالة البيت: الأرقام، والنوم، والاستمرارية بين الجلسات.
class PetHouseService {
  static const String _key = 'pet_house_v1';

  /// الاحتياجات الحالية. الشاشة بتسمع عليها، فأي حركة بتتحدّث فورًا.
  static final ValueNotifier<PetNeeds> needs =
      ValueNotifier<PetNeeds>(PetNeeds());

  /// آخر حساب للوقت، عشان الانخفاض اللي حصل والتطبيق مقفول يتحسب.
  static DateTime _stamp = DateTime.now();

  static SharedPreferences? _prefs;
  static bool _loaded = false;

  /// نايم دلوقتي (النور مطفّي في أوضة النوم).
  static final ValueNotifier<bool> sleeping = ValueNotifier<bool>(false);

  /// تعبان: حاجة فضلت على الصفر مدة. ساعتها النقص بيزيد وهو محتاج يتصلّح.
  static final ValueNotifier<bool> sick = ValueNotifier<bool>(false);

  /// دقايق كل حاجة وهي على الصفر، عشان نعرف امتى نتعب.
  static final Map<PetNeed, double> _zeroMin = <PetNeed, double>{
    for (final n in PetNeed.values) n: 0,
  };

  /// بعد كام دقيقة على الصفر بیتعب.
  static const double _sickAfter = 6;

  /// كم مرة اتدلّع، وكم مرة اتدغدغ — الشاشة بتستخدمها في الكلام اللي يقوله.
  static final ValueNotifier<int> pets = ValueNotifier<int>(0);

  /// معدل النقص في الدقيقة. المرجع بيخلي الحاجة تبقى مستعجلة عند ٣٠٪، فالمعدل
  /// ده بياخد حوالي ساعة ونص من ١٠٠ لـ٣٠ لأسرع حاجة — سريع كفاية إن اللاعب
  /// يحس، وبطيء كفاية إنه مايرجعش يلاقيه ميت.
  static const Map<PetNeed, double> _perMinute = <PetNeed, double>{
    PetNeed.hunger: 0.78,
    PetNeed.energy: 0.62,
    PetNeed.joy: 0.70,
    PetNeed.hygiene: 0.52,
  };

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs?.getString(_key);
    if (raw == null || raw.isEmpty) {
      _stamp = DateTime.now();
      return;
    }
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final saved = PetNeeds.fromJson(
          (m['needs'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{});
      final at = DateTime.tryParse(m['at']?.toString() ?? '');
      _stamp = at ?? DateTime.now();
      needs.value = saved;
      pets.value = (m['pets'] as num?)?.toInt() ?? 0;
      sleeping.value = m['sleeping'] == true;
      // الوقت اللي عدّى والتطبيق مقفول بيتحسب هنا مرة واحدة.
      _decayTo(DateTime.now());
    } catch (_) {
      _stamp = DateTime.now();
    }
  }

  static void _decayTo(DateTime now) {
    final minutes = now.difference(_stamp).inSeconds / 60.0;
    if (minutes <= 0) {
      _stamp = now;
      return;
    }
    final next = needs.value.copy();
    // وهو تعبان الاحتياج بينقص أسرع: العواقب بتبان بدل ما تكون أرقام بس.
    final mult = sick.value ? 1.5 : 1.0;
    for (final n in PetNeed.values) {
      final rate = (_perMinute[n] ?? 0.5) * mult;
      // وهو نايم الطاقة بتزيد بدل ما تنقص، والباقي بيكمل زي ما هو.
      if (n == PetNeed.energy && sleeping.value) {
        next.add(n, rate * 0.9 * minutes);
        continue;
      }
      next.add(n, -rate * minutes);
    }
    needs.value = next;
    // الحاجة اللي فضلت على الصفر بتبدأ تتعبه.
    for (final n in PetNeed.values) {
      final v = next.valueOf(n);
      _zeroMin[n] = v <= 0.5 ? (_zeroMin[n] ?? 0) + minutes : 0;
    }
    sick.value = _zeroMin.values.any((m) => m >= _sickAfter);
    _stamp = now;
  }

  /// الشاشة بتناديها كل شوية وهي مفتوحة.
  static void tick() => _decayTo(DateTime.now());

  static Future<void> _save() async {
    final p = _prefs;
    if (p == null) return;
    await p.setString(
      _key,
      jsonEncode(<String, dynamic>{
        'needs': needs.value.toJson(),
        'at': _stamp.toIso8601String(),
        'pets': pets.value,
        'sleeping': sleeping.value,
      }),
    );
  }

  static void _bump(PetNeed n, double v) {
    final next = needs.value.copy()..add(n, v);
    needs.value = next;
    if (v > 0 && next.valueOf(n) > 12) _zeroMin[n] = 0;
    sick.value = _zeroMin.values.any((m) => m >= _sickAfter);
  }

  static Future<void> feed(PetFood food) async {
    _bump(PetNeed.hunger, food.fill);
    _bump(PetNeed.joy, food.joy);
    _bump(PetNeed.hygiene, -2);
    await _save();
  }

  static Future<void> wash() async {
    _bump(PetNeed.hygiene, 42);
    _bump(PetNeed.joy, 4);
    await _save();
  }

  /// النور اتطفي: بينام. الطاقة بتتملا على طول شوية، والباقي بيكمل بالوقت
  /// (النقص بيتوقف وهو نايم).
  static Future<void> setSleeping(bool v) async {
    sleeping.value = v;
    if (v) {
      _bump(PetNeed.energy, 26);
      _bump(PetNeed.hunger, -2);
    }
    await _save();
  }

  static Future<void> pet() async {
    pets.value = pets.value + 1;
    _bump(PetNeed.joy, 6);
    await _save();
  }

  static Future<void> poke() async {
    // المرجع: النقر بيغيظه، والتنغيز (دغدغة) بيفرّحه.
    _bump(PetNeed.joy, 1);
    await _save();
  }

  static Future<void> tickle() async {
    _bump(PetNeed.joy, 8);
    await _save();
  }

  static Future<void> toilet() async {
    _bump(PetNeed.hygiene, 12);
    _bump(PetNeed.joy, 2);
    await _save();
  }

  /// الحاجة الأكتر إلحاحاً دلوقتي، أو null لو كله تمام.
  static PetNeed? get urgent => needs.value.urgent;

  /// للتصوير/الاختبار: نبدأ من أرقام معروفة.
  @visibleForTesting
  static void seed(PetNeeds n) {
    needs.value = n;
    _stamp = DateTime.now();
  }
}
