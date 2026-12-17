import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/data/film_charades_data.dart';
import 'package:shella/games/offline/film_charades_game.dart';
import 'package:shella/services/audio_service.dart';

/// «تمثيل بالأفلام»: الإنترو باسم اللعبة، وبعده شاشة الفئات فيها فئات
/// الأفلام الحقيقية من البنك.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => AudioService.mutedForTests = true);
  tearDown(() => AudioService.mutedForTests = false);

  testWidgets('إنترو باسم اللعبة وبعده فئات الأفلام', (t) async {
    t.view.physicalSize = const Size(412, 900);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    await t.pumpWidget(const MaterialApp(home: FilmCharadesGame()));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('تمثيل بالأفلام'), findsWidgets);
    expect(find.textContaining('١٥٠+ عنوان'), findsOneWidget);

    await t.tap(find.text('ابدأ اللعبة'));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }

    for (final cat in kFilmCharadesCategories.keys) {
      expect(
        find.textContaining(
          cat.replaceAll(RegExp(r'[^\u0600-\u06FF\s]'), '').trim(),
        ),
        findsWidgets,
        reason: 'الفئة $cat لازم تبان في شاشة الاختيار',
      );
    }

    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 1));
  });
}
