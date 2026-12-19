import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/game_registry.dart';
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/screens/arcade_section_screen.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/screens/packs_screen.dart';
import 'package:shella/screens/pet_house_screen.dart';
import 'package:shella/screens/settings_screen.dart';
import 'package:shella/screens/shellty_screen.dart';
import 'package:shella/screens/store_screen.dart';

/// صفحة تعريف لعبة، ١٠٨٠×١٩٢٠، لثلاث ألعاب كانت بتطلع مربع غلاف فاضي.
/// بنستنى تحميل الصور فعلاً (runAsync) قبل التصوير.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final outDir = Directory('${Directory.systemTemp.path}/sweep');
  final tag = Platform.environment['SHLA_TAG'] ?? 'x';

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    PetSfx.mutedForTests = true;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    for (final f in ['Tajawal-Bold.ttf', 'Tajawal-ExtraBold.ttf']) {
      final tb = await File('assets/fonts/$f').readAsBytes();
      await (FontLoader('Tajawal')..addFont(Future.value(ByteData.sublistView(tb)))).load();
    }
    final icons = await File(Platform.environment['HOME']! +
            '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
    final emojiBytes = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emojiBytes))))
        .load();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
      'plugins.flutter.io/share',
      'flutter.baseflow.com/permissions/methods',
      'com.llfbandit.record/messages',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  testWidgets('sweep top screens', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final screens = <String, Widget Function()>{
      'home': () => const HomeScreen(),
      'arcade': () => const ArcadeSectionScreen(embedded: true),
      'shellty': () => const ShelltyScreen(embedded: true),
      'pethouse': () => const PetHouseScreen(),
      'store': () => const StoreScreen(),
      'settings': () => const SettingsScreen(),
      'packs': () => const PacksScreen(),
    };

    var i = 0;
    for (final e in screens.entries) {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
          home: Scaffold(
            body: RepaintBoundary(key: boundaryKey, child: e.value()),
          ),
        ),
      );
      for (var k = 0; k < 8; k++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 900)));
      for (var k = 0; k < 6; k++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      final err = tester.takeException();
      // ignore: avoid_print
      print('SWEEP ${e.key} err=${err == null ? "none" : err.toString().split("\n").first}');
      final b = boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) continue;
      final layer = b.debugLayer! as OffsetLayer;
      final image = await tester.runAsync(() => layer.toImage(b.paintBounds, pixelRatio: 2.0));
      final data = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
      File('${outDir.path}/${i.toString().padLeft(2, '0')}_${e.key}.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
      i++;
    }
    expect(i, greaterThan(0));
  }, timeout: const Timeout(Duration(minutes: 10)));
}
