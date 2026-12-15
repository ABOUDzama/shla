import 'package:flutter_test/flutter_test.dart';
import 'package:shella/data/pack_registry.dart';
import 'package:shella/data/online_game_meta.dart';

void main() {
  test('gap', () {
    final have = <String>{};
    for (final p in allContentPacks()) {
      have.add(p.gameTitle);
    }
    final missing = <String>[];
    for (final e in kOnlineGameMeta.entries) {
      if (!have.contains(e.value.title)) missing.add('${e.key}|${e.value.title}');
    }
    // ignore: avoid_print
    print('MISSING ${missing.length}');
    for (final m in missing) {
      // ignore: avoid_print
      print('M|$m');
    }
  });
}
