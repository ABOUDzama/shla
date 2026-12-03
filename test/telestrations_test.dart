import 'package:flutter_test/flutter_test.dart';

import 'package:shella/games/offline/telestrations_logic.dart';

void main() {
  group('normalising', () {
    test('spelling habits do not change the chain', () {
      expect(TelestrationsWords.normalize('قطة'), TelestrationsWords.normalize('قطه'));
      expect(TelestrationsWords.normalize('أحمد'), TelestrationsWords.normalize('احمد'));
      expect(TelestrationsWords.normalize('مصطفى'), TelestrationsWords.normalize('مصطفي'));
      expect(TelestrationsWords.normalize(' التلاجة '), TelestrationsWords.normalize('تلاجه'));
      expect(TelestrationsWords.normalize('سَاعَة'), TelestrationsWords.normalize('ساعه'));
    });

    test('only a real match counts', () {
      expect(TelestrationsWords.isCorrect('قمر', 'شمس'), isFalse);
      expect(TelestrationsWords.isCorrect('', 'شمس'), isFalse);
      expect(TelestrationsWords.isCorrect('شمس', 'شمس'), isTrue);
      expect(TelestrationsWords.isCorrect('الشمس', 'شمس'), isTrue);
      expect(TelestrationsWords.isCorrect(' شمس ', 'شمس'), isTrue);
    });
  });

  group('word choices', () {
    test('three different words, all from the bank', () {
      final picks = TelestrationsWords.choices(seed: 5);
      expect(picks.length, 3);
      expect(picks.toSet().length, 3);
      for (final p in picks) {
        expect(TelestrationsWords.words.contains(p), isTrue);
      }
    });

    test('the same seed offers the same words', () {
      expect(TelestrationsWords.choices(seed: 11), TelestrationsWords.choices(seed: 11));
    });

    test('the bank has enough words for a chain', () {
      expect(TelestrationsWords.words.length >= 30, isTrue);
      expect(TelestrationsWords.words.toSet().length, TelestrationsWords.words.length);
    });
  });
}
