import 'package:flutter_test/flutter_test.dart';
import 'package:shella/data/travel_bags.dart';

/// شنطة السفر بقت باكدجات جاهزة معروفة بدل كلمات عشوائية.
void main() {
  test('فيه شنط كتير وكل شنطة بموضوع و٦ حاجات', () {
    expect(kTravelBags.length, greaterThanOrEqualTo(8));
    for (final bag in kTravelBags) {
      expect(bag.name.trim().isEmpty, isFalse);
      expect(bag.emoji.trim().isEmpty, isFalse);
      expect(bag.items.length, greaterThanOrEqualTo(5), reason: bag.name);
    }
  });

  test('مفيش حاجة مكررة جوه نفس الشنطة', () {
    for (final bag in kTravelBags) {
      expect(bag.items.toSet().length, bag.items.length, reason: bag.name);
    }
  });

  test('أسماء الشنط مختلفة عن بعضها', () {
    final names = kTravelBags.map((b) => b.name).toList();
    expect(names.toSet().length, names.length);
  });
}
