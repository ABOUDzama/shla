import 'package:flutter_test/flutter_test.dart';
import 'package:shella/data/three_rounds_words.dart';

void main() {
  test('بنك ثلاث جولات فيه أسماء كتير ومتنوعة', () {
    expect(kThreeRoundsWords.length, greaterThanOrEqualTo(150));
    final dupes = <String>{};
    for (final w in kThreeRoundsWords) {
      expect(w.trim().isEmpty, isFalse);
      expect(dupes.add(w), isTrue, reason: 'مكرر: $w');
    }
  });

  test('فيه أكل وأماكن وحيوانات ولبس — مش نوع واحد', () {
    bool has(String w) => kThreeRoundsWords.contains(w);
    expect(has('كشري'), isTrue);
    expect(has('الهرم'), isTrue);
    expect(has('قط'), isTrue);
    expect(has('جلابية'), isTrue);
    expect(has('نجار'), isTrue);
  });
}
