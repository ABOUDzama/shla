import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/data/user_packs.dart';
import 'package:shella/services/raw_data_manager.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a chosen pack is what the game actually loads', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    await UserPacks.clear();

    final plain = await RawDataManager.getGameData('who_am_i_game', <String, dynamic>{});
    // ignore: avoid_print
    print('NO CHOICE items=${(plain['items'] as List?)?.length}');

    final pack = await UserPacks.addQuizPack(
      name: 'باك مخصوص',
      rawLines: 'سؤال واحد؟ | جواب واحد\nسؤال تاني؟ | جواب تاني',
    );
    await SettingsService.setSelectedPackFor('who_am_i_game', pack.id);

    final chosen = await RawDataManager.getGameData('who_am_i_game', <String, dynamic>{});
    final items = (chosen['items'] as List).cast<Map<String, dynamic>>();
    // ignore: avoid_print
    print('CHOSEN items=${items.length} first=${items.first['question']}');

    expect(items.length, 2);
    expect(items.first['question'], 'سؤال واحد؟');
    expect(SettingsService.selectedPackFor('who_am_i_game'), pack.id);

    final other = await RawDataManager.getGameData('bluff_game', <String, dynamic>{});
    // ignore: avoid_print
    print('OTHER GAME chosen=${SettingsService.selectedPackFor('bluff_game')} items=${(other['items'] as List?)?.length}');
    expect(SettingsService.selectedPackFor('bluff_game'), isNull);

    await SettingsService.setSelectedPackFor('who_am_i_game', null);
    final back = await RawDataManager.getGameData('who_am_i_game', <String, dynamic>{});
    // ignore: avoid_print
    print('CLEARED default items=${(back['items'] as List?)?.length}');
    expect(SettingsService.selectedPackFor('who_am_i_game'), isNull);
    await UserPacks.clear();
  });
}
