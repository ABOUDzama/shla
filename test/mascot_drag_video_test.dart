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

/// Headless capture of dragging the floating mascot, letting go, and opening
/// the app again: the mascot comes back where it was left. /tmp/frames.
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
    // idle first
    await frames(tester, 20, ms: 33);

    final start = tester.getRect(find.byType(FloatingMascot, skipOffstage: false));
    final g = await tester.startGesture(start.center);
    const steps = 22;
    const dx = 6.0, dy = -12.0;
    for (var i = 0; i < steps; i++) {
      await g.moveBy(const Offset(dx, dy));
      await frames(tester, 1, ms: 33);
    }
    await g.up();
    // held there, nothing snaps back
    await frames(tester, 30, ms: 33);
    // ignore: avoid_print
    print('DRAGGED ${tester.getRect(find.byType(FloatingMascot, skipOffstage: false))}');
    // ignore: avoid_print
    print('SAVED x=${SettingsService.mascotPosX} y=${SettingsService.mascotPosY}');

    // fresh widget tree = next launch
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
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
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 600)),
    );
    await frames(tester, 24, ms: 33);
    // ignore: avoid_print
    print('REOPENED ${tester.getRect(find.byType(FloatingMascot, skipOffstage: false))}');
    // ignore: avoid_print
    print('FRAMES: $n');
  });
}
