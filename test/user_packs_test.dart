import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/data/pack_registry.dart';
import 'package:shella/data/user_packs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a pack the user writes shows up in the quiz game', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await UserPacks.clear();
    final before = contentPacksByGame()['quiz_game']?.length ?? 0;

    final pack = await UserPacks.addQuizPack(
      name: 'باك الشلة',
      rawLines: 'أول سؤال؟ | أول إجابة\nسؤال تاني؟ | إجابة تانية\nسطر بايظ',
    );
    // ignore: avoid_print
    print('ADDED ${pack.id} items=${pack.count}');

    final grouped = contentPacksByGame();
    final quiz = grouped['quiz_game']!;
    // ignore: avoid_print
    print('QUIZ PACKS before=$before after=${quiz.length}');
    expect(quiz.length, before + 1);
    expect(quiz.first.id, pack.id, reason: 'user packs come first');
    expect(quiz.first.items.length, 2, reason: 'the broken line is dropped');

    // and it survives a reload from storage
    await UserPacks.load();
    final again = contentPacksByGame()['quiz_game']!;
    expect(again.first.id, pack.id);
    expect(again.first.items.first['question'], 'أول سؤال؟');
    expect(again.first.items.first['answer'], 'أول إجابة');

    await UserPacks.clear();
    final after = contentPacksByGame()['quiz_game']!.length;
    expect(after, before);
    // ignore: avoid_print
    print('AFTER CLEAR $after');
  });
}
