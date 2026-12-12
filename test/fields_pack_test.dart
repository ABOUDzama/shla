import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/data/user_packs.dart';
import 'package:shella/services/raw_data_manager.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the compound shapes land in their games', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    await UserPacks.clear();

    final taboo = await UserPacks.addFieldsPack(
      gameId: 'taboo',
      gameTitle: 'كلمات ممنوعة',
      name: 'تابو الشلة',
      rawLines: 'شيشة | قعدة، مزاج، نار\nبلا ممنوعات | ',
    );
    // ignore: avoid_print
    print('TABOO items=${taboo.count} first=${taboo.items.first}');
    expect(taboo.count, 1);

    final emoji = await UserPacks.addFieldsPack(
      gameId: 'emoji_guess',
      gameTitle: 'إيموجي إيه؟',
      name: 'إيموجي الشلة',
      rawLines: 'قعدة السطوح | 🌙🪑☕',
    );
    // ignore: avoid_print
    print('EMOJI items=${emoji.count} first=${emoji.items.first}');
    expect(emoji.items.first['emojis'], '🌙🪑☕');

    final pair = await UserPacks.addFieldsPack(
      gameId: 'pair_quiz',
      gameTitle: 'مين يعرف مين؟',
      name: 'أسئلة الشلة',
      rawLines: 'إيه مشروب {n}؟ | شاي، قهوة، عصير، حاجة تانية',
    );
    // ignore: avoid_print
    print('PAIRQUIZ options=${(pair.items.first['options'] as List).length}');
    expect((pair.items.first['options'] as List).length, 4);

    final rank = await UserPacks.addFieldsPack(
      gameId: 'ranking_challenge',
      gameTitle: 'تحدي الترتيب',
      name: 'ترتيب الشلة',
      rawLines: 'رتّب من الأصغر | عصفور، قطة، كلب، حصان',
    );
    // ignore: avoid_print
    print('RANK items=${(rank.items.first['items'] as List).length}');

    await SettingsService.setSelectedPackFor('taboo', taboo.id);
    final loaded = await RawDataManager.getGameData('taboo_game', <String, dynamic>{});
    // ignore: avoid_print
    print('TABOO game sees ${(loaded['items'] as List).length} cards');
    expect((loaded['items'] as List).length, 1);
    await UserPacks.clear();
  });
}
