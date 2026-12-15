import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/models/game_model.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/game_registry.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final b = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(b)))).load();
    }
    for (final f in ['Tajawal-Bold.ttf', 'Tajawal-ExtraBold.ttf']) {
      final b = await File('assets/fonts/$f').readAsBytes();
      await (FontLoader('Tajawal')..addFont(Future.value(ByteData.sublistView(b)))).load();
    }
    final icons = await File(Platform.environment['HOME']! +
        '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytes();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(emoji)))).load();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers', 'plugins.flutter.io/share']) {
      m.setMockMethodCallHandler(MethodChannel(ch), (c) async => null);
    }
    m.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (c) async => <String>['none']);
  });

  testWidgets('cover paints after async decode', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    for (final title in ['رسالة حب', 'أول حرف', 'كوب', 'حقيقي ولا AI']) {
      final g = GameRegistry.games.firstWhere((GameModel x) => x.title == title);
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(key: key, child: g.screen),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      // let real async work (asset decode) finish, then pump again
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await tester.runAsync(() => b.toImage(pixelRatio: 1.0));
      final data = await tester.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
      final out = '/tmp/covers_${title.replaceAll(' ', '_')}.png';
      File(out).writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('COVER $title -> $out');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
