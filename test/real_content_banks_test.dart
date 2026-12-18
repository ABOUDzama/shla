import 'package:flutter_test/flutter_test.dart';
import 'package:shella/data/most_likely_data.dart';
import 'package:shella/data/psych_data.dart';
import 'package:shella/data/wavelength_data.dart';

/// البنوك الضعيفة اتزوّدت بمحتوى مصري حقيقي، ومفيش تكرار.
void main() {
  test('المؤشر: ١٥٠ زوج على الأقل ومفيش زوج مكرر', () {
    expect(wavelengthPairs.length, greaterThanOrEqualTo(150));
    final seen = wavelengthPairs
        .map((p) => '${p['left']}|${p['right']}')
        .toList();
    expect(seen.toSet().length, seen.length);
    final lefts = wavelengthPairs.map((p) => p['left']).toList();
    expect(lefts.toSet().length, lefts.length, reason: 'مفيش طرف مكرر');
  });

  test('مين فينا: ١٥٠ سؤال على الأقل ومفيش تكرار', () {
    expect(mostLikelyPrompts.length, greaterThanOrEqualTo(150));
    expect(mostLikelyPrompts.toSet().length, mostLikelyPrompts.length);
  });

  test('أقنعهم: ١٥٠ سؤال على الأقل وكل سؤال له إجابة', () {
    expect(psychQuestions.length, greaterThanOrEqualTo(150));
    for (final q in psychQuestions) {
      expect((q['q'] ?? '').trim().isEmpty, isFalse);
      expect((q['a'] ?? '').trim().isEmpty, isFalse);
    }
    final questions = psychQuestions.map((q) => q['q']).toList();
    expect(questions.toSet().length, questions.length);
  });

  test('فيه محتوى مصري فعلي مش ترجمة', () {
    final ml = mostLikelyPrompts.join(' ');
    expect(ml.contains('المحاضرة'), isTrue);
    expect(ml.contains('الميكروباص'), isTrue);
    final wl = wavelengthPairs
        .map((p) => '${p['left']} ${p['right']}')
        .join(' ');
    expect(wl.contains('ميكروباص'), isTrue);
    expect(wl.contains('كشري'), isTrue);
  });
}
