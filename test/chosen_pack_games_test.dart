import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/data/user_packs.dart';
import 'package:shella/services/raw_data_manager.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('chosen packs reach the string-list games', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    await UserPacks.clear();
    final pack = await UserPacks.addQuizPack(
      name: 'كلمات الشلة',
      rawLines: 'قهوة | بن\nشاي | تمر',
    );
    await SettingsService.setSelectedPackFor('codenames', pack.id);
    final words = RawDataManager.chosenPackItems('codenames')!
        .map((e) => (e['question'] ?? e['word'] ?? '').toString())
        .toList();
    // ignore: avoid_print
    print('CODENAMES words=$words');
    expect(words, ['قهوة', 'شاي']);
    await UserPacks.clear();
  });
}
