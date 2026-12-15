import 'package:flutter_test/flutter_test.dart';
import 'package:shella/screens/packs_screen.dart';

void main() {
  test('كل لعبة محتوى ليها محرر باك', () {
    final ids = packEditorGameIds();
    for (final id in <String>[
      'never_have_i',
      'travel_bag',
      'password',
      'bus_complete',
      'would_rather',
      'proverb',
      'reactor_quiz',
    ]) {
      expect(ids.contains(id), isTrue, reason: 'محرر ناقص: $id');
    }
  });
}
