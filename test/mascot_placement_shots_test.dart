import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/mascot/mascot_controller.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/widgets/victory_friends.dart';

/// Placement options for فرفوش, captured from the real widgets at 360x640.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();

  setUpAll(() async {
    AudioService.mutedForTests = true;
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    for (final name in ['Regular', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')
            ..addFont(Future.value(ByteData.sublistView(bytes))))
          .load();
    }
    final icons = await File(
      Platform.environment['HOME']! +
          '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons))))
        .load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emoji))))
        .load();
  });

  Future<void> settle(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> capture(WidgetTester tester, String name) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 120)),
      );
      await settle(tester, 2);
      if (i >= 3) break;
    }
    await settle(tester, 3);
    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1));
    final data = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.png),
    );
    File('test/goldens/place_$name.png').writeAsBytesSync(
      data!.buffer.asUint8List(),
    );
  }

  testWidgets('home placement', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    MascotController.instance.reset();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(key: boundaryKey, child: const HomeScreen()),
        ),
      ),
    );
    await settle(tester, 6);
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(HomeScreen));
      await precacheImage(const AssetImage('assets/icon.png'), ctx);
    });
    await settle(tester, 3);
    MascotController.instance.pulse(MascotState.thinking, trigger: 'idle_nudge');
    await settle(tester, 8);
    await capture(tester, 'home_top');
    await tester.drag(find.byType(ListView), const Offset(0, -230));
    await settle(tester, 4);
    MascotController.instance.pulse(MascotState.thinking, trigger: 'idle_nudge');
    await settle(tester, 8);
    await capture(tester, 'home_scrolled');
    MascotController.instance.reset();
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('win panel', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    MascotController.instance.reset();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: const Color(0xFFFFF6E9),
            body: Center(
              child: RepaintBoundary(
                key: boundaryKey,
                child: VictoryFriends(
                  winnerName: 'لاعب 1',
                  winnerSeats: const [0],
                  playerCount: 2,
                  players: const ['لاعب 1', 'لاعب 2'],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester, 8);
    await capture(tester, 'win');
    await tester.pump(const Duration(seconds: 4));
    MascotController.instance.reset();
  });
}
