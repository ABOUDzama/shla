import 'package:flutter_test/flutter_test.dart';

import 'package:shella/games/offline/telestrations_logic.dart';

void main() {
  group('normalising', () {
    test('spelling habits do not cost a point', () {
      expect(TelestrationsEngine.normalizeSafe('قطة'), TelestrationsEngine.normalizeSafe('قطه'));
      expect(TelestrationsEngine.normalizeSafe('أحمد'), TelestrationsEngine.normalizeSafe('احمد'));
      expect(TelestrationsEngine.normalizeSafe('مصطفى'), TelestrationsEngine.normalizeSafe('مصطفي'));
      expect(TelestrationsEngine.normalizeSafe(' التلاجة '), TelestrationsEngine.normalizeSafe('تلاجه'));
      expect(TelestrationsEngine.normalizeSafe('سَاعَة'), TelestrationsEngine.normalizeSafe('ساعه'));
    });

    test('a different word is not a match', () {
      expect(TelestrationsEngine.isCorrect('قمر', 'شمس'), isFalse);
      expect(TelestrationsEngine.isCorrect('', 'شمس'), isFalse);
      expect(TelestrationsEngine.isCorrect('شمس', 'شمس'), isTrue);
      expect(TelestrationsEngine.isCorrect('الشمس', 'شمس'), isTrue);
    });
  });

  group('rounds and scoring', () {
    test('the opening round offers three words and picks one', () {
      final e = TelestrationsEngine();
      expect(e.currentChoices.length, 3);
      expect(e.currentChoices.toSet().length, 3);
      expect(e.currentChoices.contains(e.currentWord), isTrue);
      expect(e.round, 1);
      expect(e.turn, 1);
    });

    test('a correct guess scores for the guesser', () {
      final e = TelestrationsEngine();
      final answer = e.currentWord;
      expect(e.submitGuess(answer), isTrue);
      expect(e.score2, 1);
      expect(e.score1, 0);
    });

    test('a wrong guess scores nothing', () {
      final e = TelestrationsEngine();
      expect(e.submitGuess('كلمة غلط خالص'), isFalse);
      expect(e.score1, 0);
      expect(e.score2, 0);
    });

    test('the turn swaps each half round and the game ends after four', () {
      final e = TelestrationsEngine(rounds: 4);
      expect(e.turn, 1);
      e.nextRound();
      expect(e.turn, 2);
      expect(e.round, 1);
      e.nextRound();
      expect(e.turn, 1);
      expect(e.round, 2);
      // Four rounds is eight half rounds: each player draws four times.
      for (var i = 0; i < 6; i++) {
        e.nextRound();
      }
      expect(e.over, isTrue);
    });

    test('the higher score wins', () {
      final e = TelestrationsEngine(rounds: 1);
      e.submitGuess(e.currentWord); // player two scores
      e.nextRound();
      e.nextRound();
      expect(e.over, isTrue);
      expect(e.winner, 2);
    });

    test('a tie has no winner', () {
      final e = TelestrationsEngine(rounds: 1);
      e.submitGuess('غلط');
      e.nextRound();
      e.nextRound();
      expect(e.over, isTrue);
      expect(e.winner, isNull);
    });

    test('a fresh word comes every half round', () {
      final e = TelestrationsEngine();
      final first = e.currentWord;
      e.nextRound();
      expect(e.currentChoices.length, 3);
      expect(e.currentChoices.contains(e.currentWord), isTrue);
      expect(e.currentWord.isNotEmpty, isTrue);
      expect(e.currentWord == first && e.currentChoices.length != 3, isFalse);
    });
  });
}
