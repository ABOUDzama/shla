import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shella/games/offline/domino_game.dart';

Future<void> _pump(WidgetTester t, Widget w) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  await t.pumpWidget(Directionality(
    textDirection: TextDirection.ltr,
    child: Column(children: [
      for (final fw in [FontWeight.w400, FontWeight.w700, FontWeight.w900])
        Text('warm', style: GoogleFonts.cairo(fontWeight: fw)),
    ]),
  ));
  await t.runAsync(() => Future.delayed(const Duration(seconds: 1)));
  await t.pump();
  t.view.physicalSize = const Size(412, 900);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    home: Directionality(textDirection: TextDirection.rtl, child: w),
  ));
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('four players: hand is hidden until the phone is handed over',
      (t) async {
    await _pump(
        t,
        const DominoGame(
            debugPlayers: ['أ', 'ب', 'ج', 'د'], debugSeed: 7));
    expect(find.text('ادّي الموبايل لـ أ'), findsOneWidget);
    expect(find.byKey(const Key('domino_ready')), findsOneWidget);
    await t.tap(find.byKey(const Key('domino_ready')));
    await t.pump();
    expect(find.text('حجر أ'), findsOneWidget);
    expect(find.text('ادّي الموبايل لـ أ'), findsNothing);
  });

  testWidgets('two players: no handover screen', (t) async {
    await _pump(t, const DominoGame(debugPlayers: ['أ', 'ب'], debugSeed: 7));
    expect(find.byKey(const Key('domino_ready')), findsNothing);
    expect(find.text('حجر أ'), findsOneWidget);
  });
}
