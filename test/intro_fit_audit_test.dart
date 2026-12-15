import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/models/game_model.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/game_registry.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
      Platform.environment['HOME']! + '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
    final emojiBytes = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(emojiBytes)))).load();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers', 'plugins.flutter.io/share']) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
  });

  tearDownAll(() => AudioService.mutedForTests = false);

  Future<void> settle(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  testWidgets('intro CTA fits', (tester) async {
    final w = int.parse(Platform.environment['SHLA_W'] ?? '360');
    final h = int.parse(Platform.environment['SHLA_H'] ?? '720');
    tester.view.physicalSize = Size(w.toDouble(), h.toDouble());
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            for (final fw in [FontWeight.w400, FontWeight.w700, FontWeight.w800, FontWeight.w900])
              Text('warm', style: GoogleFonts.cairo(fontWeight: fw)),
          ],
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await tester.pump();

    final rows = <String>[];
    for (final GameModel g in GameRegistry.games) {
      tester.takeException();
      try {
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: g.screen,
            ),
          ),
        );
        await settle(tester, 2);
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
        await settle(tester, 2);
        final f = find.text('ابدأ اللعبة');
        if (f.evaluate().isEmpty) {
          rows.add('NOINTRO\t${g.title}');
        } else {
          final box = tester.getRect(f.first);
          final cut = box.bottom - h;
          rows.add('${cut > 0 ? 'CUT' : 'OK'}\t${g.title}\tctaBottom=${box.bottom.toStringAsFixed(0)}\tcut=${cut.toStringAsFixed(0)}');
        }
      } catch (e) {
        rows.add('ERR\t${g.title}\t${e.toString().split('\n').first}');
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 200));
      tester.takeException();
    }
    // ignore: avoid_print
    print('FITAUDIT ${w}x$h');
    for (final r in rows) {
      // ignore: avoid_print
      print('FITAUDIT $r');
    }
    expect(rows, isNotEmpty);
  });
}
