import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/ghost_word_game.dart';

/// قاعدة العدل: الكلمة القصيرة (٣ حروف) مكانتش بتخلص الجولة، وكانت بتخلي
/// اللاعب التالت في شلة تلاتة يخسر كل جولة. بقى الحد الأدنى ٤ حروف.
void main() {
  final words = <String>{'بيت', 'كتاب', 'مدرسة', 'شمس'};

  test('كلمة ٣ حروف مش بتخلص الجولة', () {
    expect(GhostWordGame.isCompleteWord('بيت', words), isFalse);
  });

  test('كلمة ٤ حروف بتخلص الجولة', () {
    expect(GhostWordGame.isCompleteWord('كتاب', words), isTrue);
  });

  test('التحدي بيطلب كلمة ٤ حروف على الأقل', () {
    expect(GhostWordGame.startsWithFragment('بيت', 'بي'), isFalse);
    expect(GhostWordGame.startsWithFragment('كتاب', 'كت'), isTrue);
    expect(GhostWordGame.startsWithFragment('كتاب', 'كتاب'), isFalse);
  });
}
