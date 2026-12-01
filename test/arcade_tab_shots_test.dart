import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/screens/arcade_section_screen.dart';
import 'package:shella/services/settings_service.dart';

/// Captures the whole الألعاب tab (the main offline games list) as a series of
/// 360x640 screenshots, scrolled from the top to the very end. The PNGs land
/// in test/goldens/arcade_tab_<n>.png for reports.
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
      final bytes = await File(
        'assets/fonts/Cairo-$name.ttf',
      ).readAsBytes();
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
    final emojiBytes = await File(
      'test/fonts_NotoColorEmoji.ttf',
    ).readAsBytes();
    final emojiLoader = FontLoader('Noto Color Emoji')
      ..addFont(Future.value(ByteData.sublistView(emojiBytes)));
    await emojiLoader.load();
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

  Future<void> settle(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> capture(WidgetTester tester, String name) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await settle(tester, 2);
    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await tester.runAsync(
      () => boundary.toImage(pixelRatio: 1.0),
    );
    final data = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.png),
    );
    final bytes = data!.buffer.asUint8List();
    File('test/goldens/arcade_tab_$name.png').writeAsBytesSync(bytes);
    expect(bytes.length, greaterThan(8000));
  }

  testWidgets('الألعاب tab: full list, top to bottom', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Warm google_fonts' async family registration before the tree exists.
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
    await tester.runAsync(
      () => Future.delayed(const Duration(seconds: 1)),
    );
    await tester.pump();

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
    await settle(tester, 6);
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(HomeScreen));
      await precacheImage(const AssetImage('assets/icon.png'), ctx);
      await precacheImage(
        const AssetImage('assets/avatars_2d/group.jpg'),
        ctx,
      );
      for (final path in ArcadeSectionScreen.covers.values) {
        await precacheImage(AssetImage(path), ctx);
      }
    });
    await settle(tester, 3);

    var shots = 0;
    var last = -1.0;
    while (shots < 20) {
      await capture(tester, '${shots.toString().padLeft(2, '0')}');
      shots++;
      final state = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      final pos = state.position.pixels;
      final max = state.position.maxScrollExtent;
      if (pos >= max - 1) break;
      if (pos == last) break;
      last = pos;
      await tester.drag(
        find.byType(Scrollable).first,
        const Offset(0, -480),
      );
      await settle(tester, 3);
    }
    // ignore: avoid_print
    print('ARCADETAB: captured $shots screenshots');
    expect(shots, greaterThan(2));
  });
}
