import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/services/ugc_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await UgcService.init();
  });

  test('blocking hides only that player and is case-insensitive', () async {
    await UgcService.block('  Aboud ');
    expect(UgcService.isBlocked('aboud'), isTrue);
    expect(UgcService.isBlocked('ABOUD'), isTrue);
    expect(UgcService.isBlocked('sara'), isFalse);
    expect(UgcService.isBlocked(''), isFalse);
  });

  test('unblock removes the player from the list', () async {
    await UgcService.block('aboud');
    await UgcService.unblock('ABOUD');
    expect(UgcService.isBlocked('aboud'), isFalse);
    expect(UgcService.blocked, isEmpty);
  });

  test('a message report keeps room, sender, message and time', () async {
    await UgcService.reportMessage(
      roomCode: '7K2Q',
      sender: 'aboud',
      messageId: 'm-17',
      text: 'كلام مخالف',
    );
    final reports = await UgcService.pendingReports();
    expect(reports, hasLength(1));
    expect(reports.first['kind'], 'message');
    expect(reports.first['room'], '7K2Q');
    expect(reports.first['sender'], 'aboud');
    expect(reports.first['messageId'], 'm-17');
    expect(reports.first['text'], 'كلام مخالف');
    expect(DateTime.tryParse(reports.first['at'] as String), isNotNull);
  });

  test('a player report has no message body', () async {
    await UgcService.reportPlayer(roomCode: '7K2Q', player: 'sara');
    final reports = await UgcService.pendingReports();
    expect(reports.single['kind'], 'player');
    expect(reports.single['sender'], 'sara');
    expect(reports.single['text'], '');
  });

  test('reports survive a restart', () async {
    await UgcService.reportMessage(
      roomCode: 'A1',
      sender: 'x',
      messageId: 'm1',
      text: 'hi',
    );
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('flutter.shla_ugc_reports_v1');
    expect(saved, hasLength(1));
    expect(await UgcService.reportCount(), 1);
  });

  test('the guidelines acknowledgement is remembered', () async {
    expect(UgcService.hasSeenGuidelines, isFalse);
    await UgcService.markGuidelinesSeen();
    expect(UgcService.hasSeenGuidelines, isTrue);
    await UgcService.init();
    expect(UgcService.hasSeenGuidelines, isTrue);
  });
}
