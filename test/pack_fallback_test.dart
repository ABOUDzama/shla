import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/bus_complete_game.dart';
import 'package:shella/games/offline/would_rather_game.dart';

void main() {
  test('no chosen pack -> built-in content', () {
    // من غير باك مختار: نفس عدد الأسئلة/التصنيفات الأصلية بالظبط.
    expect(WouldRatherGame.questionsForGame.length,
        WouldRatherGame.questions.length);
    expect(BusCompleteGame.categoriesForGame.length,
        BusCompleteGame.allCategories.length);
  });
}
