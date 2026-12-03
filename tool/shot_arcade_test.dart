import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/screens/arcade_section_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

/// Captures the arcade grid to a PNG so covers can be eyeballed.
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

  testWidgets('shot', (tester) async {
    tester.view.physicalSize = const Size(1080, 2100);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(key: boundaryKey, child: const ArcadeSectionScreen()),
      ),
    ));
    final ctx = tester.element(find.byType(ArcadeSectionScreen));
    await tester.runAsync(() async {
      for (final path in ArcadeSectionScreen.covers.values) {
        await precacheImage(AssetImage(path), ctx);
      }
    });
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 800)));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    final b = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await tester.runAsync(() => b.toImage(pixelRatio: 2.0));
    final data = await tester.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
    File('/downloads/arcade_covers.png').writeAsBytesSync(data!.buffer.asUint8List());
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -1200));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    final img2 = await tester.runAsync(() => b.toImage(pixelRatio: 2.0));
    final data2 = await tester.runAsync(() => img2!.toByteData(format: ui.ImageByteFormat.png));
    File('/downloads/arcade_covers2.png').writeAsBytesSync(data2!.buffer.asUint8List());
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -1400));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    final img3 = await tester.runAsync(() => b.toImage(pixelRatio: 2.0));
    final data3 = await tester.runAsync(() => img3!.toByteData(format: ui.ImageByteFormat.png));
    File('/downloads/arcade_covers3.png').writeAsBytesSync(data3!.buffer.asUint8List());
    // Scroll to the very end so the six newest 1234 games show up.
    for (var d = 0; d < 5; d++) {
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -2000));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 600)));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    final img4 = await tester.runAsync(() => b.toImage(pixelRatio: 2.0));
    final data4 = await tester.runAsync(() => img4!.toByteData(format: ui.ImageByteFormat.png));
    File('/downloads/arcade_covers4.png').writeAsBytesSync(data4!.buffer.asUint8List());
  });
}
