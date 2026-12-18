import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/telestrations_logic.dart';

/// تليفون الرسم: السلسلة بقت بعدد جولات محدد (٢/٣/٤ أو لحد ما تخرجوا)،
/// مش بعدد اللاعبين.
void main() {
  test('٣ لاعبين × جولتين = ٦ خطوات، مش ٣', () {
    expect(TelestrationsRounds.totalSteps(3, 2), 6);
    expect(TelestrationsRounds.endsChain(2, 3, 2), isFalse);
    expect(TelestrationsRounds.endsChain(5, 3, 2), isTrue);
  });

  test('اللاعبين بيلفّوا صح عبر الجولات', () {
    expect(TelestrationsRounds.playerIndex(0, 3), 0);
    expect(TelestrationsRounds.playerIndex(3, 3), 0);
    expect(TelestrationsRounds.playerIndex(4, 3), 1);
    expect(TelestrationsRounds.roundNumber(0, 3), 1);
    expect(TelestrationsRounds.roundNumber(2, 3), 1);
    expect(TelestrationsRounds.roundNumber(3, 3), 2);
  });

  test('«لحد ما تخرجوا» بتوقف بعد كل لفة كاملة ومبتخلصش لوحدها', () {
    expect(TelestrationsRounds.totalSteps(4, 0), isNull);
    expect(TelestrationsRounds.endsChain(40, 4, 0), isFalse);
    expect(TelestrationsRounds.breaksRound(3, 4, 0), isTrue);
    expect(TelestrationsRounds.breaksRound(2, 4, 0), isFalse);
    // في وضع الجولات المحددة مفيش وقفات في النص.
    expect(TelestrationsRounds.breaksRound(3, 4, 3), isFalse);
  });
}
