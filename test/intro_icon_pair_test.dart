import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/models/game_model.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/game_registry.dart';
import 'package:shella/services/settings_service.dart';

/// Renders only الضامة and أربعة في صف so the two intro icons can be compared
/// side by side after the icon change.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final w = int.parse(Platform.environment['SHLA_W'] ?? '360');
  final outDir = Directory('${Directory.systemTemp.path}/shla_pair');

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      final loader = FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    for (final f in ['Tajawal-Bold.ttf', 'Tajawal-ExtraBold.ttf']) {
      final tb = await File('assets/fonts/$f').readAsBytes();
      final tl = FontLoader('Tajawal')..addFont(Future.value(ByteData.sublistView(tb)));
      await tl.load();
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
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers', 'plugins.flutter.io/share']) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  tearDownAll(() => AudioService.mutedForTests = false);

  Future<void> settle(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  testWidgets('pair icons', (tester) async {
    tester.view.physicalSize = Size(w.toDouble(), w == 360 ? 720 : 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: [Text('warm', style: GoogleFonts.cairo())]),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await tester.pump();
    final titles = ['الضامة', 'أربعة في صف'];
    final games = GameRegistry.games.where((GameModel g) => titles.contains(g.title)).toList();
    for (final g in games) {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RepaintBoundary(key: boundaryKey, child: g.screen),
          ),
        ),
      );
      await settle(tester, 2);
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 250)));
      await settle(tester, 2);
      final boundary = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1.0));
      final data = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
      final name = g.title == 'الضامة' ? 'damah' : 'connect4';
      File('${outDir.path}/${name}_$w.png').writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('PAIR ${g.title} -> ${outDir.path}/${name}_$w.png');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 200));
      tester.takeException();
    }
  });
}
