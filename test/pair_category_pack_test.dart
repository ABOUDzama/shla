import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/data/pack_registry.dart';
import 'package:shella/data/user_packs.dart';
import 'package:shella/services/raw_data_manager.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pairs and category packs land in their games', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    await UserPacks.clear();

    final pair = await UserPacks.addPairPack(
      name: 'مزاج الشلة',
      rawLines: 'هادي | صاخب\n\nرخيص | غالي | أوي',
    );
    // ignore: avoid_print
    print('PAIR items=${pair.count} first=${pair.items.first}');
    expect(pair.count, 2);
    expect(pair.items.first['left'], 'هادي');

    final cat = await UserPacks.addCategoryPack(
      gameId: 'heads_up',
      gameTitle: 'خمّنها',
      name: 'تصنيفاتنا',
      rawLines: 'أكل | كشري، فول، طعمية\nبلا فاصلة | عنصر واحد',
    );
    // ignore: avoid_print
    print('CAT items=${cat.count} words=${(cat.items.first['words'] as List).length}');
    expect(cat.count, 2);
    expect((cat.items.first['words'] as List).length, 3);

    await SettingsService.setSelectedPackFor('wavelength', pair.id);
    final w = await RawDataManager.getGameData('wavelength_game', <String, dynamic>{});
    // ignore: avoid_print
    print('WAVELENGTH sees ${(w['items'] as List).length} pairs');
    expect((w['items'] as List).length, 2);

    final before = contentPacksByGame()['heads_up']!.length;
    // ignore: avoid_print
    print('HEADSUP packs while a user pack exists: $before');
    expect(before, greaterThanOrEqualTo(2));
    await UserPacks.clear();
  });
}
