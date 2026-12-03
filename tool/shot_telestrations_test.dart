import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/offline/telestrations_game.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  setUp(() => AudioService.mutedForTests = true);

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final icons = await File(Platform.environment['HOME']! +
            '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(emoji)))).load();
  });

  Future<void> warmGoogleFonts(WidgetTester tester) async {
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Column(children: [
        for (final w in [
          FontWeight.w400, FontWeight.w500, FontWeight.w600,
          FontWeight.w700, FontWeight.w800, FontWeight.w900,
        ])
          Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
      ]),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('domino play', (tester) async {
    await warmGoogleFonts(tester);
    tester.view.physicalSize = const Size(824, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(
            key: boundaryKey,
            child: TelestrationsGame(
                debugPlayers: const ['هوست', 'كريم', 'نور'])),
      ),
    ));
    await tester.pump();

    final canvasFinder = find.byWidgetPredicate((w) =>
        w is CustomPaint && w.painter.runtimeType.toString() == '_StrokesPainter');

    Future<void> capture(String path) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.0);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
        debugPrint('SHOT $path ${image.width}x${image.height}');
        image.dispose();
      });
    }

    Future<void> drawHouse() async {
      final r = tester.getRect(canvasFinder.last);
      Future<void> stroke(List<Offset> points, int colorIndex) async {
        if (colorIndex > 0) {
          final dots = find.byWidgetPredicate((w) =>
              w is Container && w.constraints?.maxWidth == 26);
          await tester.tap(dots.at(colorIndex));
          await tester.pump();
        }
        final g = await tester.startGesture(r.topLeft + points.first);
        for (final p in points.skip(1)) {
          await g.moveTo(r.topLeft + p);
          await tester.pump();
        }
        await g.up();
        await tester.pump();
      }

      await stroke(const [
        Offset(60, 110), Offset(60, 190), Offset(180, 190), Offset(180, 110),
        Offset(60, 110), Offset(120, 60), Offset(180, 110),
      ], 0);
      await stroke(const [
        Offset(100, 190), Offset(100, 150), Offset(140, 150), Offset(140, 190),
      ], 2);
      await stroke(const [
        Offset(240, 80), Offset(262, 80), Offset(278, 98), Offset(262, 116),
        Offset(240, 116), Offset(224, 98), Offset(240, 80),
      ], 4);
    }

    await tester.tap(find.text('3 لاعبين'));
    await tester.pump();
    await tester.tap(find.textContaining('يلا'));
    await tester.pump();
    await drawHouse();
    await capture('/downloads/telestrations_draw.png');
    await tester.tap(find.text('خلصت الرسم'));
    await tester.pump();
    await tester.tap(find.textContaining('يلا'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'بيت');
    await tester.pump();
    await capture('/downloads/telestrations_guess.png');
    await tester.tap(find.text('تم'));
    await tester.pump();
    await tester.tap(find.textContaining('يلا'));
    await tester.pump();
    await drawHouse();
    await tester.tap(find.text('خلصت الرسم'));
    await tester.pump();
    await capture('/downloads/telestrations_reveal.png');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
