import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/data/user_packs.dart';
import 'package:shella/services/raw_data_manager.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('who_am_i pack carries name and hints', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    await UserPacks.clear();
    final pack = await UserPacks.addFieldsPack(
      gameId: 'who_am_i',
      gameTitle: 'مين أنا؟',
      name: 'مشاهير',
      rawLines: 'صلاح | لاعب كورة، مصري، مشهور\nنجيب محفوظ | كاتب، نوبل، مصري',
    );
    await SettingsService.setSelectedPackFor('who_am_i', pack.id);
    final items = RawDataManager.chosenPackItems('who_am_i_game')!;
    // ignore: avoid_print
    print('WHO items=$items');
    expect(items.length, 2);
    expect(items.first['name'], 'صلاح');
    expect(items.first['hints'], ['لاعب كورة', 'مصري', 'مشهور']);
    await UserPacks.clear();
  });

  test('truth_or_lie pack carries statement and truth flag', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    await UserPacks.clear();
    final pack = await UserPacks.addFieldsPack(
      gameId: 'truth_or_lie',
      gameTitle: 'صح ولا كدب',
      name: 'معلومات',
      rawLines: 'القاهرة عاصمة مصر | صح\nالشمس بتلف حوالين الأرض | غلط',
    );
    await SettingsService.setSelectedPackFor('truth_or_lie', pack.id);
    final items = RawDataManager.chosenPackItems('truth_or_lie')!;
    // ignore: avoid_print
    print('TRUTH items=$items');
    expect(items.length, 2);
    expect(items.first['statement'], 'القاهرة عاصمة مصر');
    expect(items.first['is_true'], true);
    expect(items[1]['is_true'], false);
    await UserPacks.clear();
  });
}
