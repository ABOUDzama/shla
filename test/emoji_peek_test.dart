import 'package:flutter_test/flutter_test.dart';
import 'package:shella/data/emoji_guess_data.dart';

/// إيموجي إيه؟: الإجابة بقت تبان قبل ما التصويت يخلص، والمحتوى اتوسّع
/// بمواقف مصرية حقيقية.
void main() {
  test('البنك اتوسّع ومفيش إجابة مكررة', () {
    expect(emojiGuessCards.length, greaterThanOrEqualTo(60));
    final answers = emojiGuessCards.map((c) => c.answer).toList();
    expect(answers.toSet().length, answers.length, reason: 'مفيش تكرار');
    for (final c in emojiGuessCards) {
      expect(c.answer.trim().isEmpty, isFalse);
      expect(c.emojis.trim().isEmpty, isFalse);
    }
  });

  test('فيه مواقف مصرية واقعية مش كلام عام', () {
    final answers = emojiGuessCards.map((c) => c.answer).toSet();
    expect(answers.contains('فاتورة الكهربا'), isTrue);
    expect(answers.contains('توك توك'), isTrue);
    expect(answers.contains('فانوس رمضان'), isTrue);
    expect(answers.contains('أسانسير واقف'), isTrue);
  });
}
