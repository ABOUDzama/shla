import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/data/image_packs.dart';
import 'package:shella/data/user_packs.dart';
import 'package:shella/services/raw_data_manager.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('picked images are copied into app storage and load offline', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    await UserPacks.clear();

    final tmp = Directory.systemTemp.createTempSync('shla_img_');
    final src1 = File('${tmp.path}/a.jpg')..writeAsBytesSync(List<int>.filled(64, 7));
    final src2 = File('${tmp.path}/b.png')..writeAsBytesSync(List<int>.filled(64, 9));

    final pack = await ImagePacks.addImagePack(
      gameId: 'bluff',
      gameTitle: 'حقيقي ولا خدعة',
      name: 'صور الشلة',
      images: [PickedImage(src1.path), PickedImage(src2.path, isReal: false)],
      targetRoot: Directory('${tmp.path}/app'),
    );
    // ignore: avoid_print
    print('IMAGEPACK items=${pack.count} first=${pack.items.first['asset']}');

    expect(pack.count, 2);
    final stored = pack.items.first['asset'] as String;
    expect(stored.startsWith('/'), isTrue, reason: 'absolute path in app storage');
    expect(File(stored).existsSync(), isTrue, reason: 'copied, not referenced');
    expect(stored.contains('/user_packs/'), isTrue);

    // each image keeps its own label: one real, one AI
    expect(pack.items[0]['isReal'], isTrue);
    expect(pack.items[0]['isAI'], isFalse);
    expect(pack.items[1]['isReal'], isFalse);
    expect(pack.items[1]['isAI'], isTrue);
    // ignore: avoid_print
    print('IMAGEPACK flags=${pack.items.map((e) => e['isReal']).toList()}');

    // the original can go away and the pack still has its own copy
    src1.deleteSync();
    expect(File(stored).existsSync(), isTrue);

    await SettingsService.setSelectedPackFor('bluff', pack.id);
    final loaded = await RawDataManager.getGameData('bluff_game', <String, dynamic>{});
    // ignore: avoid_print
    print('BLUFF game sees ${(loaded['items'] as List).length} images');
    expect((loaded['items'] as List).length, 2);
    final loadedFlags = (loaded['items'] as List)
        .map((e) => (e as Map)['isReal'])
        .toList();
    expect(loadedFlags, [true, false]);

    // the same pack shape works for حقيقي ولا AI, which reads isAI
    await SettingsService.setSelectedPackFor('ai_real', pack.id);
    final aiLoaded =
        await RawDataManager.getGameData('ai_real_game', <String, dynamic>{});
    final aiFlags =
        (aiLoaded['items'] as List).map((e) => (e as Map)['isAI']).toList();
    // ignore: avoid_print
    print('AI_REAL game sees ${aiFlags.length} images isAI=$aiFlags');
    expect(aiFlags, [false, true]);

    // an empty pick is refused instead of saving a broken pack
    expect(
      () => ImagePacks.addImagePack(
        gameId: 'bluff',
        gameTitle: 'حقيقي ولا خدعة',
        name: 'فاضي',
        images: const [],
        targetRoot: Directory('${tmp.path}/app'),
      ),
      throwsArgumentError,
    );

    await UserPacks.clear();
    tmp.deleteSync(recursive: true);
  });
}
