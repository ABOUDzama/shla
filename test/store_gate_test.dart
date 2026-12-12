import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/data/cosmetics.dart';
import 'package:shella/data/pack_registry.dart';
import 'package:shella/data/premium_packs.dart';
import 'package:shella/screens/packs_screen.dart';
import 'package:shella/screens/profile_screen.dart';
import 'package:shella/screens/store_screen.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/unlock_service.dart';

/// الفتحة الواحدة: كل حاجة مقفولة على بوليان واحد، والمتجر بيقول الحقيقة
/// عنه، والشكليات في البروفايل بتفتح المتجر وهي مقفولة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    await UnlockService.init();
    await UnlockService.setUnlocked(false);
  });

  /// يسيب أي callback خطوط معلّق قبل ما الشجرة تتشال.
  Future<void> drain(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
  }

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: child));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('the store tells the truth about the one flag', (tester) async {
    await pump(tester, const StoreScreen());
    expect(find.text('مقفولة'), findsOneWidget);
    expect(find.text('مفتوحة'), findsNothing);
    // المعاينة بتشتغل وهي مقفولة: دي الحاجة اللي بتتباع
    expect(find.text('دلوقتي'), findsOneWidget);
    expect(find.text('بالفتحة'), findsOneWidget);

    await UnlockService.setUnlocked(true);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('مفتوحة'), findsOneWidget);
    expect(find.text('مقفولة'), findsNothing);
    await drain(tester);
  });

  testWidgets('cosmetics are locked until the one flag is on', (tester) async {
    await pump(tester, const ProfileScreen());
    expect(find.text('الشكليات'), findsOneWidget);
    // مقفولة: كل إطار وكل لقب عليهم قفل
    expect(find.byIcon(Icons.lock), findsWidgets);
    expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);

    await UnlockService.setUnlocked(true);
    await tester.pumpWidget(const SizedBox.shrink());
    await pump(tester, const ProfileScreen());
    expect(find.byIcon(Icons.lock), findsNothing);
    expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
    await drain(tester);
  });

  test('choosing a frame and a title sticks, and clearing the unlock wipes them',
      () async {
    await UnlockService.setUnlocked(true);
    await UnlockService.setFrame(kAvatarFrames[2].id);
    await UnlockService.setTitle(kProfileTitles[3]);
    expect(UnlockService.frame.value, kAvatarFrames[2].id);
    expect(UnlockService.title.value, kProfileTitles[3]);

    await UnlockService.setUnlocked(false);
    expect(UnlockService.frame.value, isNull);
    expect(UnlockService.title.value, isNull);
  });

  testWidgets('a locked premium pack carries the كاملة badge', (tester) async {
    await pump(tester, const PacksScreen());
    var found = find.text('كاملة').evaluate().isNotEmpty;
    for (var i = 0; i < 14 && !found; i++) {
      await tester.drag(
          find.byType(CustomScrollView), const Offset(0, -700));
      await tester.pump(const Duration(milliseconds: 250));
      found = find.text('كاملة').evaluate().isNotEmpty;
    }
    expect(found, isTrue, reason: 'مفيش ولا باك مقفول ظهر بشارة كاملة');

    // ومع الفتحة، الشارة بتختفي
    await UnlockService.setUnlocked(true);
    await tester.pumpWidget(const SizedBox.shrink());
    await pump(tester, const PacksScreen());
    var stillThere = find.text('كاملة').evaluate().isNotEmpty;
    for (var i = 0; i < 14 && !stillThere; i++) {
      await tester.drag(
          find.byType(CustomScrollView), const Offset(0, -700));
      await tester.pump(const Duration(milliseconds: 250));
      stillThere = find.text('كاملة').evaluate().isNotEmpty;
    }
    expect(stillThere, isFalse, reason: 'الشارة لسه ظاهرة بعد الفتح');
    await drain(tester);
  });

  test('every premium id is a real pack, and none of them is a catch-all', () {
    final all = contentPacksByGame();
    final ids = <String>{};
    for (final list in all.values) {
      for (final p in list) {
        ids.add(p.id);
      }
    }
    final missing = kPremiumPackIds.where((id) => !ids.contains(id)).toList();
    expect(missing, isEmpty, reason: 'معرّفات مقفولة مش موجودة: $missing');
    for (final id in kPremiumPackIds) {
      expect(id.endsWith('_all'), isFalse, reason: '$id باك شامل');
    }
  });
}
