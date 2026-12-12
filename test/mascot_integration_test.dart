import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/drifting_mascot.dart';
import 'package:shella/mascot/farfoush_rig.dart';
import 'package:shella/mascot/floating_mascot.dart';
import 'package:shella/mascot/mascot_controller.dart';
import 'package:shella/services/settings_service.dart';

/// فرفوش الطاير لازم يبقى موصول بالتطبيق فعلاً: أي رد فعل جاي من الألعاب
/// (إجابة صح، إجابة غلط، نتيجة ماتش) لازم يبان على وشه، ولازم يختفي وهو
/// بيلعب جوه لعبة عشان ميقفش فوق الطاولة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    MascotController.instance.reset();
    floatingMascotHidden.value = false;
  });

  Future<void> pumpLayer(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: DriftingMascotLayer(child: Container()),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  String currentExpression(WidgetTester tester) {
    final rig = tester.widgetList<FarfoushRig>(find.byType(FarfoushRig));
    expect(rig, isNotEmpty, reason: 'فرفوش مش موجود في الشجرة');
    return rig.first.expression;
  }

  Future<void> finish(WidgetTester tester) async {
    MascotController.instance.reset();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('a correct answer hops on his face, then he settles', (tester) async {
    await pumpLayer(tester);
    expect(currentExpression(tester), isNot('hi'));

    // onCorrect is a bounce in the controller, which is the hop expression
    MascotController.instance.onAnswer(correct: true);
    await tester.pump(const Duration(milliseconds: 100));
    expect(currentExpression(tester), 'hi');

    // and the reaction lets go on its own: he is back to his own loop, which
    // may already have moved on to one of the perform expressions
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 100));
    expect(currentExpression(tester), isNot('hi'));

    await finish(tester);
  });

  testWidgets('winning a match is the party face', (tester) async {
    await pumpLayer(tester);
    MascotController.instance.matchOver(localWon: true);
    await tester.pump(const Duration(milliseconds: 100));
    expect(currentExpression(tester), 'party');
    await finish(tester);
  });

  testWidgets('a lost match makes him sad', (tester) async {
    await pumpLayer(tester);
    MascotController.instance.matchOver(localWon: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(currentExpression(tester), 'sad');
    await finish(tester);
  });

  testWidgets('he is not drawn while a game screen is open', (tester) async {
    await pumpLayer(tester);
    expect(find.byType(FarfoushRig), findsOneWidget);

    floatingMascotHidden.value = true;
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(FarfoushRig), findsNothing);

    floatingMascotHidden.value = false;
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(FarfoushRig), findsOneWidget);

    await finish(tester);
  });
}
