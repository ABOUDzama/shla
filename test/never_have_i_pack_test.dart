import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/never_have_i_game.dart';

void main() {
  test('built-in statements are the fallback', () {
    // من غير باك مختار، اللعبة لازم ترجع القايمة الأصلية.
    final list = NeverHaveIGame.statementsForGame;
    expect(list.length, NeverHaveIGame.statements.length);
  });
}
