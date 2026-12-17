import 'package:flutter_test/flutter_test.dart';
import 'package:shella/data/film_charades_data.dart';

void main() {
  test('بنك الأفلام فيه محتوى كتير ومتنوع', () {
    final all = kFilmCharadesCategories.values.expand((e) => e).toList();
    expect(
      all.length,
      greaterThanOrEqualTo(120),
      reason: 'عناوين كتير مش شوية',
    );
    expect(kFilmCharadesCategories.keys.length, greaterThanOrEqualTo(4));
    expect(
      kFilmCharadesCategories.keys.any((k) => k.contains('مصرية')),
      isTrue,
    );
    expect(
      kFilmCharadesCategories.keys.any((k) => k.contains('أجنبية')),
      isTrue,
    );
  });

  test('مفيش عنوان متكرر ولا عنوان فاضي', () {
    final all = kFilmCharadesCategories.values.expand((e) => e).toList();
    expect(all.where((e) => e.trim().isEmpty), isEmpty);
    final dupes = <String>{};
    for (final t in all) {
      expect(dupes.add(t), isTrue, reason: 'مكرر: $t');
    }
  });

  test('كل فئة فيها عناوين كفاية لجولة كاملة', () {
    kFilmCharadesCategories.forEach((name, items) {
      expect(items.length, greaterThanOrEqualTo(20), reason: name);
    });
  });
}
