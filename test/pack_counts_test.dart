import 'package:flutter_test/flutter_test.dart';
import 'package:shella/data/pack_registry.dart';

void main() {
  test('pack registry counts', () {
    final packs = allContentPacks();
    final byGame = contentPacksByGame();
    for (final e in byGame.entries) {
      final total = e.value.fold<int>(0, (s, p) => s + p.count);
      print('${e.key} | ${e.value.first.gameTitle} | ${e.value.length} packs | $total items');
      for (final p in e.value) {
        print('   - ${p.id} | ${p.icon} ${p.name} | ${p.level} | ${p.count}');
      }
    }
    print('TOTAL packs ${packs.length} items ${packs.fold<int>(0, (s, p) => s + p.count)}');
  });
}
