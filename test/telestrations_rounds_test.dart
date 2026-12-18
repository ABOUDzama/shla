import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shella/games/offline/telestrations_game.dart';

/// تليفون الرسم: السلسلة بقت بعدد جولات محدد (أو لحد ما الشلة تخرج)،
/// مش بعدد اللاعبين.
Future<void> _pump(WidgetTester tester, List<String> players) async {
  await tester.pumpWidget(
    MaterialApp(home: TelestrationsGame(debugPlayers: players)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> _oneStep(WidgetTester tester, int index) async {
  await tester.tap(find.textContaining('يلا'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
  if (index.isEven) {
    // خطوة رسم: خط صغير على الكانفس عشان ينفع يخلص.
    await tester.dragFrom(
      tester.getCenter(find.byType(Scaffold)),
      const Offset(20, 20),
    );
    await tester.pump();
    await tester.tap(find.text('خلصت الرسم'));
  } else {
    await tester.enterText(find.byType(TextField), 'بيت');
    await tester.tap(find.text('تم'));
  }
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  setUpAll(() {
    // من غير ما الخطوط تحاول تنزّل نفسها في التيست (بتسيب أنيميشن شغال).
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('«لحد ما تخرجوا» بتوقف بعد كل لفة كاملة', (tester) async {
    await _pump(tester, const ['أحمد', 'منى', 'كريم']);
    await tester.tap(find.byKey(const Key('tel_rounds_0')));
    await tester.pump();
    await tester.tap(find.text('3 لاعبين'));
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await _oneStep(tester, i);
    }
    expect(find.textContaining('خلصت جولة 1'), findsOneWidget);
    expect(find.byKey(const Key('tel_continue')), findsOneWidget);
    expect(find.byKey(const Key('tel_stop')), findsOneWidget);
    await tester.tap(find.byKey(const Key('tel_continue')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('جولة 2'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
  });
}
