import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/services/settings_service.dart';

/// لقطات الشبكة الرئيسية بالتمرير من فوق لتحت.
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
    for (final f
        in Directory('assets/fonts').listSync().whereType<File>().where(
          (f) => f.path.split('/').last.startsWith('Tajawal-'),
        )) {
      final bytes = await f.readAsBytes();
      final loader = FontLoader('Tajawal')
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
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    final emojiLoader = FontLoader('Noto Color Emoji')
      ..addFont(Future.value(ByteData.sublistView(emoji)));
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

  Future<void> settle(WidgetTester tester, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> warm(WidgetTester tester) async {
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

  Future<void> capture(WidgetTester tester, String name) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 400)),
    );
    await settle(tester, 2);
    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await tester.runAsync(
      () => boundary.toImage(pixelRatio: 2.0),
    );
    final data = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.png),
    );
    final bytes = data!.buffer.asUint8List();
    File('/tmp/home_page_$name.png').writeAsBytesSync(bytes);
    expect(bytes.length, greaterThan(8000));
  }

  testWidgets('home full grid', (tester) async {
    tester.view.physicalSize = const Size(412, 7700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await warm(tester);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(key: boundaryKey, child: const HomeScreen()),
        ),
      ),
    );
    await settle(tester, 10);
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(Scaffold).first);
      for (final asset in const [
        'assets/icon.png',
        'assets/avatars_2d/group.jpg',
      ]) {
        try {
          await precacheImage(AssetImage(asset), ctx);
        } catch (_) {}
      }
    });
    await settle(tester, 6);
    await capture(tester, 'full');
  });

  testWidgets('home scroll pages', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await warm(tester);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(key: boundaryKey, child: const HomeScreen()),
        ),
      ),
    );
    await settle(tester, 10);
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(Scaffold).first);
      for (final asset in const [
        'assets/icon.png',
        'assets/avatars_2d/group.jpg',
      ]) {
        try {
          await precacheImage(AssetImage(asset), ctx);
        } catch (_) {}
      }
    });
    await settle(tester, 6);

    final scrollable = find.byType(Scrollable).first;
    final pos = tester.state<ScrollableState>(scrollable).position;
    // ignore: avoid_print
    print('MAX_SCROLL=${pos.maxScrollExtent} VIEW=${pos.viewportDimension}');

    var page = 0;
    var guard = 0;
    while (guard++ < 40) {
      await capture(tester, page.toString().padLeft(2, '0'));
      if (pos.pixels >= pos.maxScrollExtent - 1) break;
      final before = pos.pixels;
      await tester.drag(scrollable, const Offset(0, -760));
      await settle(tester, 4);
      if ((pos.pixels - before).abs() < 1) break;
      page++;
    }
    // ignore: avoid_print
    print('PAGES=$page FINAL_PIXELS=${pos.pixels}');
  });
}
