import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/floating_mascot.dart';
import 'package:shella/mascot/mascot_controller.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/services/settings_service.dart';

/// Frame-accurate capture of the real app running headless: home -> packs
/// card -> packs page scroll -> tap a question pack -> the game opens.
/// Frames land in /tmp/frames for ffmpeg.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final dir = Directory('/tmp/frames');
  var n = 0;

  setUpAll(() async {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    for (final name in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black',
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      final loader = FontLoader('Cairo')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    final icons = await File(
      Platform.environment['HOME']! +
          '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons))))
        .load();
    final emojiBytes = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emojiBytes))))
        .load();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(ch),
        (call) async => null,
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
  });

  Future<void> frames(WidgetTester tester, int count, {int ms = 120}) async {
    for (var i = 0; i < count; i++) {
      if (i % 4 == 0) {
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 40)),
        );
      }
      await tester.pump(Duration(milliseconds: ms));
      final boundary =
          boundaryKey.currentContext!.findRenderObject()
              as RenderRepaintBoundary;
      final image = await tester.runAsync(
        () => boundary.toImage(pixelRatio: 1.0),
      );
      final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.png),
      );
      File(
        '/tmp/frames/f${n.toString().padLeft(4, '0')}.png',
      ).writeAsBytesSync(data!.buffer.asUint8List());
      n++;
    }
  }

  testWidgets('capture packs flow', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            for (final w in [
              FontWeight.w400,
              FontWeight.w700,
              FontWeight.w900,
            ])
              Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
          ],
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await tester.pump();

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: FloatingMascotLayer(
              bottomReserve: 82 + MediaQuery.of(context).viewPadding.bottom,
              child: child!,
            ),
          ),
        ),
        home: const HomeScreen(),
      ),
    );
    MascotController.instance.reset();
    // real async so the mascot sheets decode before the first frames
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 600)),
    );
    await frames(tester, 26, ms: 160);

    // ignore: avoid_print
    print('MASCOT RECT: ' +
        tester
            .getRect(find.byType(FloatingMascot, skipOffstage: false))
            .toString());
    // ignore: avoid_print
    print('LAYER RECT: ' +
        tester
            .getRect(find.byType(FloatingMascotLayer, skipOffstage: false))
            .toString());
    // scroll down to the packs card
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -230));
    await frames(tester, 10, ms: 160);

    // tap the packs card
    await tester.tap(find.text('الباكات'));
    await frames(tester, 14, ms: 160);

    // scroll the packs page
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -190));
      await frames(tester, 5, ms: 140);
    }
    // back to the top
    for (var i = 0; i < 7; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 220));
      await frames(tester, 3, ms: 120);
    }

    // tap the first question pack
    await tester.tap(find.text('ثقافة عامة').first);
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 400)),
    );
    await frames(tester, 16, ms: 180);

    // ignore: avoid_print
    print('FRAMES: $n');
  });
}
