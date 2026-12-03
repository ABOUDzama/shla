import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shella/games/offline/coup_game.dart';
import 'package:shella/services/audio_service.dart';

Future<void> flushFontCallbacks(WidgetTester tester) async {
  await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
  await tester.pump();
}

Future<void> warmGoogleFonts(WidgetTester tester) async {
  await tester.pumpWidget(Directionality(
    textDirection: TextDirection.ltr,
    child: Column(children: [
      for (final w in [FontWeight.w400, FontWeight.w700, FontWeight.w900])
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

  testWidgets('coup: pass the phone, then the action list with a real hand',
      (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await warmGoogleFonts(tester);

    await tester.pumpWidget(shell(const RepaintBoundary(
      child: CoupGame(seed: 9, debugPlayers: ['عبود', 'محمود', 'سارة']),
    )));
    await flushFontCallbacks(tester);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('مرر الموبايل'), findsOneWidget);
    await capture(tester, 'coup_pass');

    await tester.tap(find.textContaining('أنا '));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('دور '), findsWidgets);
    expect(find.text('ضريبة'), findsOneWidget);
    await capture(tester, 'coup_action');

    // Take income, then the next player's challenge window opens on a claim.
    await tester.tap(find.text('دخل'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('مرر الموبايل'), findsOneWidget);
    await capture(tester, 'coup_next_pass');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('coup: a challenge window renders', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await warmGoogleFonts(tester);

    await tester.pumpWidget(shell(const RepaintBoundary(
      child: CoupGame(seed: 9, debugPlayers: ['عبود', 'محمود']),
    )));
    await flushFontCallbacks(tester);
    await tester.tap(find.textContaining('أنا '));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('ضريبة'));
    await tester.pump(const Duration(milliseconds: 300));
    // Hand the phone to the other player first, then the challenge window.
    await tester.tap(find.textContaining('أنا '));
    await tester.pump(const Duration(milliseconds: 300));
    // The other player is asked to challenge.
    expect(find.textContaining('بتتحداه'), findsOneWidget);
    await capture(tester, 'coup_challenge');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
