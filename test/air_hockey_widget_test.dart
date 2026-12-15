import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/games/offline/air_hockey_game.dart';
import 'package:shella/games/offline/air_hockey_logic.dart';
import 'package:shella/services/audio_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => AudioService.mutedForTests = true);
  tearDown(() => AudioService.mutedForTests = false);
  final boundaryKey = GlobalKey();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      final loader = FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    final emojiBytes = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    final l = FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(emojiBytes)));
    await l.load();
    SharedPreferences.setMockInitialValues({'sound_enabled': false});
  });

  AirHockeyMatch m(WidgetTester t) =>
      (t.state(find.byType(AirHockeyGame)) as dynamic).debugMatch as AirHockeyMatch;

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(key: boundaryKey, child: const AirHockeyGame(randomSeed: 5)),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.text('ابدأ اللعبة'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> capture(WidgetTester tester, String name) async {
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 60));
    final boundary = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
    final byteData = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
    final bytes = byteData!.buffer.asUint8List();
    File('test/goldens/$name.png').writeAsBytesSync(bytes);
    expect(bytes.length, greaterThan(8000));
  }

  testWidgets('2 humans: dragging in each half moves only that mallet', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('hockey_two')));
    await tester.pump(const Duration(milliseconds: 200));
    final match = m(tester);
    expect(match.botSeats, isEmpty);
    final table = find.byKey(const ValueKey('hockey_table'));
    final rect = tester.getRect(table);
    final bottom = Offset(rect.left + rect.width * 0.2, rect.top + rect.height * 0.85);
    final top = Offset(rect.left + rect.width * 0.8, rect.top + rect.height * 0.15);
    final g0 = await tester.startGesture(bottom);
    final g1 = await tester.startGesture(top);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(match.mx[0], closeTo(20, 3));
    expect(match.mx[1], closeTo(80, 3));
    expect(match.my[0], greaterThan(AirHockeyMatch.fieldH / 2));
    expect(match.my[1], lessThan(AirHockeyMatch.fieldH / 2));
    await capture(tester, 'air_hockey_play_2p');
    await g0.up();
    await g1.up();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('1 human: bot owns the top seat, touching the top half does nothing', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('hockey_one')));
    await tester.pump(const Duration(milliseconds: 200));
    final match = m(tester);
    expect(match.botSeats, {1});
    final rect = tester.getRect(find.byKey(const ValueKey('hockey_table')));
    final g = await tester.startGesture(Offset(rect.left + 10, rect.top + 10));
    await tester.pump(const Duration(milliseconds: 100));
    expect(match.targetX[1], isNot(10 / rect.width * 100), reason: 'bot target is the bot own');
    await g.up();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('5 goals end the match with the friends victory', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('hockey_two')));
    await tester.pump(const Duration(milliseconds: 200));
    final match = m(tester);
    match.scores[0] = 4;
    match.puckX = 50;
    match.puckY = 5;
    match.puckVx = 0;
    match.puckVy = -150;
    for (var i = 0; i < 80 && !match.over; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(match.winner, 0);
    expect(find.text('العبوا تاني'), findsOneWidget);
    await capture(tester, 'air_hockey_win');
    // MascotController is a singleton and keeps a timer for the celebration
    // pose; let it run out before tearing the tree down, or the binding reports
    // a pending timer.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('small 360x640 screen: picker and table render without overflow', (tester) async {
    await open(tester);
    tester.view.physicalSize = const Size(360, 640);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const ValueKey('hockey_one')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    final rect = tester.getRect(find.byKey(const ValueKey('hockey_table')));
    expect(rect.height, greaterThan(300));
    expect(rect.bottom, lessThanOrEqualTo(640));
    await capture(tester, 'small360_air_hockey');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
