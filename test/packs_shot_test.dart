import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/data/pack_registry.dart';
import 'package:shella/screens/packs_screen.dart';
import 'package:shella/services/settings_service.dart';

/// Screenshots of the packs entry on home and the packs page itself.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();

  setUpAll(() async {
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
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons)));
    await iconLoader.load();
    final emojiBytes = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    final emojiLoader = FontLoader('Noto Color Emoji')
      ..addFont(Future.value(ByteData.sublistView(emojiBytes)));
    await emojiLoader.load();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
  });

  Future<void> settle(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> capture(WidgetTester tester, String path) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await settle(tester, 2);
    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
    final data = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.png),
    );
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
    expect(data.lengthInBytes, greaterThan(8000));
  }

  Future<void> warmFonts(WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            for (final w in [
              FontWeight.w400,
              FontWeight.w500,
              FontWeight.w600,
              FontWeight.w700,
              FontWeight.w800,
              FontWeight.w900,
            ])
              Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
          ],
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await tester.pump();
  }

  testWidgets('packs page narrow 320', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await warmFonts(tester);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const PacksScreen(),
          ),
        ),
      ),
    );
    await settle(tester, 6);
    await capture(tester, 'test/goldens/packs_320_00.png');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -420));
    await settle(tester, 4);
    await capture(tester, 'test/goldens/packs_320_01.png');
    // filter: hard only
    await tester.tap(find.text('صعب').first);
    await settle(tester, 4);
    await capture(tester, 'test/goldens/packs_320_hard.png');
  });

  testWidgets('home with packs entry', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await warmFonts(tester);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const HomeScreen(),
          ),
        ),
      ),
    );
    await settle(tester, 8);
    await capture(tester, 'test/goldens/packs_home.png');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
    await settle(tester, 4);
    await capture(tester, 'test/goldens/packs_home_2.png');
  });

  testWidgets('every pack icon glyph', (tester) async {
    tester.view.physicalSize = const Size(720, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await warmFonts(tester);
    final icons = <String>[];
    for (final p in allContentPacks()) {
      if (!icons.contains(p.icon)) icons.add(p.icon);
    }
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: RepaintBoundary(
          key: boundaryKey,
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final i in icons)
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    color: const Color(0xFFF3F3F3),
                    child: Text(
                      i,
                      style: const TextStyle(
                        fontSize: 30,
                        fontFamilyFallback: ['Noto Color Emoji'],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await settle(tester, 4);
    await capture(tester, 'test/goldens/packs_icons.png');
  });
}
