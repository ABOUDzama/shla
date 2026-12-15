import 'package:flutter_test/flutter_test.dart';
import 'package:shella/data/pack_registry.dart';

void main() {
  test('pack coverage', () {
    final all = allContentPacks();
    final byGame = <String, int>{};
    for (final p in all) {
      byGame[p.gameTitle] = (byGame[p.gameTitle] ?? 0) + 1;
    }
    final keys = byGame.keys.toList()..sort();
    // ignore: avoid_print
    print('PACKS ${all.length} GAMES ${keys.length}');
    for (final k in keys) {
      // ignore: avoid_print
      print('GAME|$k|${byGame[k]}');
    }
  });
}
