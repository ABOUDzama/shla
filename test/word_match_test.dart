import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/data/word_match_topics.dart';
import 'package:shella/games/offline/word_match_game.dart';

void main() {
  group('تنظيف الكلمة', () {
    test('«ال» في الأول مش بتفرق، والتشكيل بيتشال', () {
      expect(normalizeWordMatch('الكشري'), normalizeWordMatch('كشري'));
      expect(normalizeWordMatch(' كَشْرِي '), normalizeWordMatch('كشري'));
    });

    test('الألف والياء والتاء المربوطة بيتوحدوا', () {
      expect(normalizeWordMatch('أحمد'), normalizeWordMatch('احمد'));
      expect(normalizeWordMatch('مصطفى'), normalizeWordMatch('مصطفي'));
      expect(normalizeWordMatch('عشة'), normalizeWordMatch('عشه'));
    });

    test('المسافات الزيادة بتتشال', () {
      expect(normalizeWordMatch('ام  كلثوم'), normalizeWordMatch('ام كلثوم'));
    });
  });

  group('نقط الجولة', () {
    test('اللي كتبوا نفس الكلمة بياخدوا نقط بعددهم', () {
      final pts = wordMatchPoints(['كشري', 'الكشري', 'ملوخية']);
      expect(pts, [
        2,
        2,
        1,
      ], reason: 'الاتنين الأولانيين اتفقوا، والتالت لوحده');
    });

    test('محدش بياخد صفر بالعافية لو كتب كلمة مع حد', () {
      final pts = wordMatchPoints(['فيلم', 'فيلم', 'فيلم']);
      expect(pts, [3, 3, 3]);
    });

    test('الجولة الأخيرة بنقط مضاعفة', () {
      final pts = wordMatchPoints(['قمر', 'قمر'], multiplier: 2);
      expect(pts, [4, 4]);
    });

    test('الكلمة الفاضية مالهاش نقط', () {
      expect(wordMatchPoints(['', 'بحر']), [0, 1]);
    });
  });

  test('بنك المواضيع فيه محتوى كتير ومفيش تكرار', () {
    expect(kWordMatchTopics.length, greaterThanOrEqualTo(60));
    final labels = kWordMatchTopics.map((t) => t.label).toList();
    expect(labels.toSet().length, labels.length);
  });
}
