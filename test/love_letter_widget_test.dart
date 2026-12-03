import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shella/games/offline/love_letter_game.dart';
import 'package:shella/services/audio_service.dart';

Future<void> flushFontCallbacks(WidgetTester tester) async {
  await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
  await tester.pump();
}

Future<void> warmGoogleFonts(WidgetTester tester) async {
  await tester.pumpWidget(Directionality(
    textDirection: TextDirection.ltr,
    child: Column(children: [
      for (final w in [
        FontWeight.w400,
        FontWeight.w700,
        FontWeight.w900,
      ])
        Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
    ]),
  ));
  await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
  await tester.pump();
}

Widget shell(Widget game) => MaterialApp(
      theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
      home: Directionality(textDirection: TextDirection.rtl, child: game),
    );

Future<void> capture(WidgetTester tester, String name) async {
  final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary),
  );
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2));
  final bytes =
      await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
  File('/downloads/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  setUp(() => AudioService.mutedForTests = true);
  tearDown(() => AudioService.mutedForTests = false);

  testWidgets('love letter: intro shows the official rules', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await warmGoogleFonts(tester);

    await tester.pumpWidget(shell(const RepaintBoundary(
      key: ValueKey('ll_root'),
      child: LoveLetterGame(),
    )));
    await flushFontCallbacks(tester);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.textContaining('16 كارت'), findsOneWidget);
    expect(find.textContaining('إزاي تلعب؟'), findsOneWidget);
    await capture(tester, 'love_letter_intro');
  });

  testWidgets('love letter: a full turn draws, picks and resolves', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await warmGoogleFonts(tester);

    await tester.pumpWidget(shell(const RepaintBoundary(
      key: ValueKey('ll_game'),
      child: LoveLetterGame(seed: 5, debugPlayers: ['عبود', 'محمود', 'سارة']),
    )));
    await flushFontCallbacks(tester);
    await tester.pump(const Duration(milliseconds: 200));

    // Pass-the-phone screen for the starting player.
    expect(find.textContaining('مرر الموبايل'), findsOneWidget);
    await capture(tester, 'love_letter_pass');

    await tester.tap(find.textContaining('أنا '));
    await tester.pump(const Duration(milliseconds: 200));

    // Draw a card, then play the Handmaid if we hold it, else the first card.
    await tester.tap(find.textContaining('اسحب كارت'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('اختار كارت ترميه'), findsOneWidget);
    await capture(tester, 'love_letter_turn');

    // Play the Baron (or whatever the second card is) at the next player and
    // land on the resolution screen.
    await tester.tap(find.textContaining('البارون'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('اختار لاعب'), findsOneWidget);
    await capture(tester, 'love_letter_target');
    await tester.tap(find.textContaining('محمود').last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('تمام'), findsOneWidget);
    await capture(tester, 'love_letter_result');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
