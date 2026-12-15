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
import 'package:shella/services/settings_service.dart';

/// فريمات متتابعة من لعبة شغالة فعلاً (مش صورة ثابتة): بنعمل pump للعبة
/// وهي بتحرك نفسها، وبنحفظ الفريمات عشان تتحوّل فيديو.
///
/// SHLA_TAG = اسم المجموعة، SHLA_GAMES = عناوين مفصولة بـ|، SHLA_FRAMES = عدد
/// الفريمات، SHLA_STEP = الميلي ثانية بين الفريم، SHLA_SCALE = pixelRatio.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final tag = Platform.environment['SHLA_TAG'] ?? 'p';
  final gamesEnv = Platform.environment['SHLA_GAMES'] ?? 'اضرب الخلد';
  final frames = int.tryParse(Platform.environment['SHLA_FRAMES'] ?? '24') ?? 24;
  final stepMs = int.tryParse(Platform.environment['SHLA_STEP'] ?? '70') ?? 70;
  final scale = double.tryParse(Platform.environment['SHLA_SCALE'] ?? '2.5') ?? 2.5;
  final outDir = Directory('${Directory.systemTemp.path}/promo2/$tag');

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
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
  });

  testWidgets('game frames', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final title in gamesEnv.split('|')) {
      final g = GameRegistry.games.firstWhere((e) => e.title == title,
          orElse: () => throw StateError('no game $title'));
      final safe = title.replaceAll(' ', '_');
      final dir = Directory('${outDir.path}/$safe');
      if (!dir.existsSync()) dir.createSync(recursive: true);

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
          home: RepaintBoundary(
            key: boundaryKey,
            child: Directionality(textDirection: TextDirection.rtl, child: g.screen),
          ),
        ),
      );
      // استقرار أولي + وقت حقيقي لتحميل الأصول.
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 700)));
      // صفحة التعريف لازم تتعدّى الأول: بنبدأ اللعبة نفسها.
      final start = find.text('ابدأ اللعبة');
      if (start.evaluate().isNotEmpty) {
        await tester.tap(start.first);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 120));
        }
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
      }

      var ok = 0;
      for (var f = 0; f < frames; f++) {
        await tester.pump(Duration(milliseconds: stepMs));
        tester.takeException();
        final ctx = boundaryKey.currentContext;
        if (ctx == null) break;
        final b = ctx.findRenderObject() as RenderRepaintBoundary?;
        final layer = b?.debugLayer as OffsetLayer?;
        if (b == null || layer == null) break;
        final image = await tester.runAsync(() => layer.toImage(b.paintBounds, pixelRatio: scale));
        if (image == null) break;
        final data = await tester.runAsync(() => image.toByteData(format: ui.ImageByteFormat.png));
        if (data == null) break;
        File('${dir.path}/f${f.toString().padLeft(3, '0')}.png')
            .writeAsBytesSync(data.buffer.asUint8List());
        ok++;
      }
      // ignore: avoid_print
      print('FRAMES $tag $title $ok');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 400));
    }
  });
}
