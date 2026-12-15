import 'package:flutter_test/flutter_test.dart';
import 'package:shella/mascot/mascot_lines.dart';

/// كل تريجر لازم يكون عنده بول كفاية: سطر واحد بيتكرر وبيبقى ممل، وده
/// اللي بيخلي فرفوش شبه روبوت بدل ما يبقى صاحب.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every mascot trigger has at least three lines', () async {
    final pools = await MascotLines.load();
    expect(pools.containsKey('win'), isTrue);
    for (final entry in pools.entries) {
      expect(
        entry.value.length,
        greaterThanOrEqualTo(3),
        reason: 'trigger ${entry.key} needs at least three lines',
      );
      for (final line in entry.value) {
        expect(line.trim(), isNotEmpty);
      }
    }
  });

  test('the new streak, box and share triggers exist', () async {
    final pools = await MascotLines.load();
    for (final trigger in <String>[
      'streak_alive',
      'streak_broken',
      'streak_milestone',
      'daily_box',
      'share_card',
    ]) {
      expect(pools[trigger], isNotNull, reason: 'missing $trigger');
      expect(pools[trigger]!.length, greaterThanOrEqualTo(3));
    }
  });
}
