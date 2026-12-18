import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/heads_up_game.dart';

/// الميل بقى محسوب بالنسبة لوضع الموبايل على الجبهة وقت العد التنازلي،
/// مش بأرقام ثابتة كانت بتطلع معكوسة على موبايلات كتير.
void main() {
  test('من غير معايرة: الميل لتحت = صح، لفوق = عدّي', () {
    expect(HeadsUpGame.tiltAnswer(-7, null), isTrue);
    expect(HeadsUpGame.tiltAnswer(7, null), isFalse);
    expect(HeadsUpGame.tiltAnswer(-1, null), isNull);
  });

  test('لو نقطة الصفر مش صفر، الحساب بيتظبط عليها', () {
    // الموبايل متثبت على جبهة اللاعب وهو مايل بالفعل -4
    expect(HeadsUpGame.tiltAnswer(-10, -4), isTrue); // مال أكتر لتحت
    expect(HeadsUpGame.tiltAnswer(2, -4), isFalse); // رجع لفوق
    expect(HeadsUpGame.tiltAnswer(-5, -4), isNull); // ثابت مكانه
  });

  test('رعشة الإيد مش بتسجل إجابة', () {
    for (final z in [-1.0, 0.0, 1.5, -2.0, 2.4]) {
      expect(HeadsUpGame.tiltAnswer(z, 0), isNull);
    }
  });
}
