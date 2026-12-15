import 'package:flutter_test/flutter_test.dart';
import 'package:shella/services/reminder_service.dart';
import 'package:shella/services/results_service.dart';

MatchResult at(int hour, {int daysAgo = 0}) {
  final d = DateTime.now().subtract(Duration(days: daysAgo));
  return MatchResult(
    'إكس أو',
    'أحمد',
    const <String>[],
    DateTime(d.year, d.month, d.day, hour, 30).millisecondsSinceEpoch,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the usual hour is the most repeated play hour', () {
    final results = <MatchResult>[
      at(21),
      at(21),
      at(21),
      at(18),
      at(9),
    ];
    expect(ReminderService.usualHourOf(results), 21);
  });

  test('no history falls back to the evening default', () {
    expect(ReminderService.usualHourOf(const <MatchResult>[]), ReminderService.defaultHour);
  });

  test('only the latest twenty matches decide the hour', () {
    // ٢٠ ماتش الساعة ١٩، وواحد قديم الساعة ٩ — القديم مايأثرش.
    final results = <MatchResult>[
      at(9, daysAgo: 40),
      for (var i = 0; i < 20; i++) at(19),
    ];
    expect(ReminderService.usualHourOf(results), 19);
  });

  test('the reminder text follows the absence and the streak', () {
    final playedToday = ReminderService.textFor(daysSincePlay: 0, streak: 4);
    expect(playedToday.body.contains('4'), isTrue);

    final oneDay = ReminderService.textFor(daysSincePlay: 1, streak: 0);
    expect(oneDay.title, contains('يوم'));

    final many = ReminderService.textFor(daysSincePlay: 5, streak: 0);
    expect(many.title, contains('5'));
  });
}
