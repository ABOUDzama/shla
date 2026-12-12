import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/data/pack_registry.dart';
import 'package:shella/data/user_packs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('one editor covers the single-line games', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await UserPacks.clear();

    for (final g in <List<String>>[
      ['codenames', 'كود نيمز', 'word'],
      ['just_one', 'كلمة واحدة', 'word'],
      ['most_likely', 'مين فينا؟', 'question'],
      ['psych', 'الملاحظة النفسية', 'question'],
      ['five_seconds', '٥ ثواني', 'question'],
    ]) {
      final before = contentPacksByGame()[g[0]]?.length ?? 0;
      final pack = await UserPacks.addLinePack(
        gameId: g[0],
        gameTitle: g[1],
        itemKey: g[2],
        name: 'باك ${g[1]}',
        rawLines: 'عنصر أول\n\n  عنصر تاني  \n',
      );
      final after = contentPacksByGame()[g[0]]!.length;
      // ignore: avoid_print
      print('${g[0]}: $before -> $after items=${pack.count} key=${pack.items.first.keys.first}');
      expect(after, before + 1);
      expect(pack.count, 2);
      expect(pack.items.first.keys.first, g[2]);
    }
    await UserPacks.clear();
  });
}
