import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/services/resume_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ResumeService.instance.reset();
  });

  test('saves a state and reads it back', () async {
    final r = ResumeService.instance;
    expect(r.hasResume, isFalse);

    final ok = await r.save('إكس أو', <String, dynamic>{
      'b': <String>['X', '', 'O', '', 'X', '', '', '', ''],
      'x': false,
    });
    expect(ok, isTrue);
    expect(r.latestGame, 'إكس أو');
    expect(r.hasResume, isTrue);

    final back = await r.loadGame('إكس أو');
    expect(back, isNotNull);
    expect((back!['b'] as List).length, 9);
    expect(back['x'], isFalse);
  });

  test('the latest saved game wins', () async {
    final r = ResumeService.instance;
    await r.save('إكس أو', <String, dynamic>{'b': <String>[]});
    await r.save('كوب', <String, dynamic>{'b': <String>[]});
    expect(r.latestGame, 'كوب');
  });

  test('clearing the latest game removes the resume card', () async {
    final r = ResumeService.instance;
    await r.save('إكس أو', <String, dynamic>{'b': <String>[]});
    await r.clear('إكس أو');
    expect(r.hasResume, isFalse);
    expect(await r.loadGame('إكس أو'), isNull);
  });

  test('a cleared game never shows a stale card after reload', () async {
    final r = ResumeService.instance;
    await r.save('إكس أو', <String, dynamic>{'b': <String>[]});
    await r.clear('إكس أو');
    await r.reset();
    expect(r.latestGame, isNull);
  });
}
