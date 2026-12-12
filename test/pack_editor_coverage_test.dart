import 'package:flutter_test/flutter_test.dart';
import 'package:shella/data/pack_registry.dart';
import 'package:shella/screens/packs_screen.dart';

/// كل لعبة ليها باكات لازم يبقى ليها محرر في "باك من عندك"، وإلا المستخدم
/// مش يقدر يعمل باك ليها. الاختبار ده بيمنع الجاب ده يرجع تاني.
void main() {
  test('every pack game has an add-pack editor', () {
    final games = contentPacksByGame().keys.toList()..sort();
    final editors = packEditorGameIds().toSet();
    final missing = games.where((g) => !editors.contains(g)).toList();
    // ignore: avoid_print
    print('PACK GAMES ${games.length}: $games');
    // ignore: avoid_print
    print('EDITORS ${editors.length}');
    // ignore: avoid_print
    print('MISSING $missing');
    expect(missing, isEmpty);
  });
}
