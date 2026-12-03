import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/screens/arcade_section_screen.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

/// Captures every game cover of a section in one tall PNG so they can be
/// eyeballed side by side.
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

  Future<void> shoot(WidgetTester tester, Widget screen, String name,
      {double height = 9000, List<String> covers = const []}) async {
    tester.view.physicalSize = Size(1080, height);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(key: boundaryKey, child: screen),
      ),
    ));
    final ctx = tester.element(find.byType(RepaintBoundary).first);
    await tester.runAsync(() async {
      for (final path in covers) {
        try {
          await precacheImage(AssetImage(path), ctx);
        } catch (_) {}
      }
    });
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 900)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    final boundary = boundaryKey.currentContext!.findRenderObject()!
        as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('/downloads/$name.png');
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
    debugPrint('SHOT $name ${image.width}x${image.height}');
  }

  testWidgets('main grid covers', (tester) async {
    await shoot(tester, const HomeScreen(), 'covers_main');
  });

  testWidgets('1234 covers', (tester) async {
    await shoot(tester, const ArcadeSectionScreen(), 'covers_1234',
        covers: ArcadeSectionScreen.covers.values.toList());
  });
}
