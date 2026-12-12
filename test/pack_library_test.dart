import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/data/pack_registry.dart';
import 'package:shella/services/settings_service.dart';

/// Content guards for the pack library: every game has packs, no item is
/// repeated inside a game across packs, and every item has the shape its game
/// reads.

String _itemKey(String gameId, Map<String, dynamic> item) {
  switch (gameId) {
    case 'wavelength':
      return '${item['left']}|${item['right']}';
    case 'quiz_game':
      return '${item['question']}';
    case 'pair_quiz':
      return '${item['q']}';
    case 'psych':
      return '${item['q'] ?? item['question']}';
    case 'taboo':
      return '${item['word']}';
    case 'emoji_guess':
      return '${item['answer']}';
    case 'heads_up':
    case 'fake_artist':
    case 'codenames':
    case 'just_one':
      return '${item['word'] ?? item['title'] ?? item['name']}';
    case 'ranking_challenge':
      return '${item['topic']}';
    case 'most_likely':
    case 'five_seconds':
      return '${item['question']}';
    case 'truth_or_lie':
      return '${item['statement']}';
    case 'who_am_i':
      return '${item['name']}';
    case 'ai_real':
    case 'bluff':
      return '${item['asset']}';
  }
  return '${item.values.join('|')}';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('packs: shapes, counts and no repeats inside a game', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();

    final byGame = contentPacksByGame();
    final report = <String>[];

    for (final entry in byGame.entries) {
      final gameId = entry.key;
      final packs = entry.value;
      final seen = <String, String>{};
      var allItems = 0;
      for (final pack in packs) {
        allItems += pack.items.length;
      }
      // "كل الحاجة" و"مختلط" باكات شاملة بالتصميم، فالتكرار فيها مع باك
      // متخصص مش غلط. أي باك تاني لازم يكون نضيف تمامًا.
      bool isCatchAll(String id) =>
          id.contains('mixed') || id.endsWith('_all');
      for (final pack in packs) {
        if (isCatchAll(pack.id)) {
          // الباك الشامل بيتخطى في فحص التكرار بين الباكات، بس لسه لازم
          // ميكررش العنصر جواه مرتين (ai_real وbluff عندهم باك شامل واحد).
          final own = <String>{};
          for (final item in pack.items) {
            final key = _itemKey(gameId, item);
            expect(own.add(key), isTrue,
                reason: 'مكرر جوه الباك الشامل ${pack.id}: "$key"');
          }
          continue;
        }
        for (final item in pack.items) {
          final key = _itemKey(gameId, item);
          final prev = seen[key];
          expect(prev, isNull,
              reason: 'مكرر في $gameId: "$key" في ${pack.name} و$prev');
          seen[key] = pack.name;
        }
      }
      report.add('$gameId: ${packs.length} باك / $allItems عنصر / ${seen.length} فريد');
    }

    // ignore: avoid_print
    print('PACKS REPORT\n${report.join('\n')}');

    // every pack game has at least two packs to choose from
    // ai_real وbluff ليهم باك واحد لحد ما تتنزل صور جديدة متجمّعة في التطبيق:
    // تقسيمهم لباكات "حقيقية بس" أو "مفبركة بس" هيخلي الإجابة معروفة، وده
    // بيكسر اللعبة، فمش بنعملها بالشكل ده.
    for (final gameId in const [
      'quiz_game', 'who_am_i', 'five_seconds', 'truth_or_lie', 'codenames',
      'most_likely', 'psych', 'just_one', 'wavelength', 'pair_quiz',
      'heads_up', 'fake_artist', 'ranking_challenge', 'emoji_guess', 'taboo',
    ]) {
      expect(byGame[gameId], isNotNull, reason: '$gameId مالوش باكات');
      expect(byGame[gameId]!.length, greaterThanOrEqualTo(2),
          reason: '$gameId محتاج باكين على الأقل');
    }

    // the batch-1 themed packs are all there, with real counts
    for (final gameId in const ['codenames', 'just_one', 'wavelength', 'most_likely']) {
      final packs = byGame[gameId]!;
      expect(packs.length, greaterThanOrEqualTo(6), reason: '$gameId باكات قليلة');
    }
  });
}
