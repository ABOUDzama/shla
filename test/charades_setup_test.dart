// هل الزرار «اختار شلتك وابدأ» بيفتح لما تدوس على شريط فئة؟
// ده بيحسم إذا كان اللي واقف في الهارنس مشكلة هارنس ولا باج حقيقي في اللعبة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/charades_game.dart';

void main() {
  testWidgets('charades: اختيار فئة بيفتح زرار البدء', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: CharadesGame(debugCategories: const {'⚽ رياضة': ['كورة'], '🎬 أفلام': ['فيلم']}, debugSkipIntro: true)));
    // الفئات بتحمّل من الأصول؛ في الاختبار بترجع للقايمة الاحتياطية بعد فشل
    // التحميل، فبنستنى كام فريم من غير pumpAndSettle (فيه أنيميشن متكرر).
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // تحميل الفئات بيحتاج وقت حقيقي (مش ساعة وهمية).
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pump();

    // الأول بنعدّي شاشة الإنترو لو ظاهرة.
    final intro = find.textContaining('ابدأ اللعبة');
    if (intro.evaluate().isNotEmpty) {
      await tester.tap(intro.first, warnIfMissed: false);
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    // إيه اللي على الشاشة أصلاً؟
    // ignore: avoid_print
    print('TEXTS: ' + tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').where((t) => t.isNotEmpty).take(25).join(' | '));

    final chip = find.textContaining('رياضة');
    expect(chip, findsWidgets, reason: 'شريط الفئة «رياضة» مش ظاهر');

    final startLabel = find.textContaining('اختار شلتك وابدأ');
    expect(startLabel, findsOneWidget, reason: 'زرار البدء مش ظاهر');

    ElevatedButton startButton() =>
        tester.widget<ElevatedButton>(find.ancestor(
          of: startLabel,
          matching: find.byType(ElevatedButton),
        ));

    expect(startButton().onPressed, isNull,
        reason: 'الزرار المفروض يبدأ مقفول قبل اختيار فئة');

    await tester.tap(chip.first, warnIfMissed: false);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(startButton().onPressed, isNotNull,
        reason: 'بعد الدوس على الفئة الزرار لسه مقفول — باج حقيقي مش هارنس');
    // خطوط جوجل بتبعت relayout من الـplatform channel بعد التحميل؛ بنخلي
    // الوقت الحقيقي يمشي شوية عشان الرسالة توصل قبل تدمير الشجرة.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    });
    await tester.pump();
  });
}
