import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/games/offline/word_match_game.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

/// «كلمتك وكلمتي»: الإنترو بيشرح اللعبة وزرار البدء ظاهر، وبعديه شاشة
/// اختيار اللاعبين.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => AudioService.mutedForTests = true);
  tearDown(() => AudioService.mutedForTests = false);

  testWidgets('الإنترو بيشرح اللعبة وبيفتح اختيار اللاعبين', (t) async {
    t.view.physicalSize = const Size(412, 900);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    await t.pumpWidget(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: WordMatchGame(),
        ),
      ),
    );
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await t.pump(const Duration(milliseconds: 300));

    // الإنترو: الاسم + شرح فيه قوانين اللعبة
    expect(find.text('كلمتك وكلمتي'), findsWidgets);
    expect(find.textContaining('مفيش حد بيخسر'), findsOneWidget);

    // زرار البدء ظاهر ومش تحت الطية
    final start = find.text('ابدأ اللعبة');
    expect(start, findsOneWidget);
    final box = t.getRect(start);
    expect(box.bottom, lessThan(900), reason: 'الزرار لازم يبان على الشاشة');

    await t.tap(start);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('مين هيلعب؟'), findsOneWidget);

    // سيب الأنيميشن وحاجات الخطوط تخلص قبل ما الشجرة تتقفل
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 1));
  });
}
