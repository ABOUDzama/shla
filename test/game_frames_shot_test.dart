import 'dart:io';
import 'dart:math' as math;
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
import 'package:shella/shot_harness.dart';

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
  // الفريمات بتتكتب في الهوم مش /tmp: /tmp بيتمسح مع ريستارت الساندبوكس.
  final outDir = Directory(
      '${Platform.environment['HOME']}/promoframes/$tag');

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
    final w = double.tryParse(Platform.environment['SHLA_W'] ?? '360') ?? 360;
    final h = double.tryParse(Platform.environment['SHLA_H'] ?? '640') ?? 640;
    tester.view.physicalSize = Size(w, h);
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
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: autoTapForShots(g.screen),
            ),
          ),
        ),
      );
      // استقرار أولي + وقت حقيقي لتحميل الأصول.
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 700)));
      // الدوس التلقائي بيعدّي شاشات الإعداد (ابدأ اللعبة → لاعب واحد →
      // أه/يلا) لحد ما اللعب الحقيقي يبدأ: بنسيب له وقت قبل التصوير.
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 400));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      }
      // خطوات زيادة بلصق أسماء الأزرار: ألعاب زي جري الفراخ وحرب البطاريق
      // سؤالها «تتحدى مين؟» بإجابة مختلفة عن «اه».
      final extra = Platform.environment['SHLA_EXTRA'] ?? '';
      if (extra.isNotEmpty) {
        for (final label in extra.split('|')) {
          final f = find.text(label);
          if (f.evaluate().isEmpty) {
            // ignore: avoid_print
            print('FRAMES $tag $title no_label=$label');
            continue;
          }
          await tester.tap(f.first, warnIfMissed: false);
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 150));
          }
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
        }
      }
      // جولة خلصت أثناء التسخين: نبدأ واحدة جديدة قبل التصوير.
      Future<void> restart() async {
        for (final label in <String>['العبوا تاني', 'العب تاني', 'تاني']) {
          final f = find.text(label);
          if (f.evaluate().isEmpty) continue;
          await tester.tap(f.first, warnIfMissed: false);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 120));
          }
          return;
        }
      }

      await restart();
      // مشي في شاشات الاختيار بالزرار الأول نفسه (FilledButton) بدل مطابقة
      // نص فيها إيموجي: «لاعب واحد» → «بوت يرمي كمان» → اللعب.
      if ((Platform.environment['SHLA_BUTTONS'] ?? '0') == '1') {
        for (var k = 0; k < 4; k++) {
          final b = find.byType(FilledButton);
          if (b.evaluate().isEmpty) break;
          await tester.tap(b.first, warnIfMissed: false);
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 140));
          }
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 250)));
        }
      }
      tester.takeException();
      // ignore: avoid_print
      print('FRAMES $tag $title warmed');

      // لعب حقيقي: دوسات عشوائية في منطقة اللعب كل شوية، عشان الألعاب اللي
      // مستنية لمسة (مضرب الهوكي، برج التكديس) تتحرك بدل ما تفضل واقفة.
      final tapOn = (Platform.environment['SHLA_TAPS'] ?? '1') == '1';
      final swipeOn = (Platform.environment['SHLA_SWIPES'] ?? '1') == '1';
      final rnd = math.Random(7);
      // سحب بإصبع حقيقي (down → move ×4 → up): الألعاب اللي مضربها بيتسحب
      // زي الهوكي مش بتتحرك بالدوس خالص.
      Future<void> swipe() async {
        final x1 = 40 + rnd.nextDouble() * (w - 80);
        final y1 = h * 0.35 + rnd.nextDouble() * (h * 0.50);
        final x2 = (x1 + (rnd.nextDouble() - 0.5) * w * 0.7).clamp(20.0, w - 20);
        final y2 = (y1 + (rnd.nextDouble() - 0.5) * h * 0.4).clamp(h * 0.30, h - 40);
        final g = await tester.startGesture(Offset(x1, y1));
        for (var s = 1; s <= 4; s++) {
          await g.moveTo(Offset(x1 + (x2 - x1) * s / 4, y1 + (y2 - y1) * s / 4));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await g.up();
      }
      var ok = 0;
      for (var f = 0; f < frames; f++) {
        await tester.pump(Duration(milliseconds: stepMs));
        if (f % 25 == 0) await restart();
        if ((Platform.environment['SHLA_THROW'] ?? '0') == '1' && f % 6 == 1) {
          // رمية موجّهة: من تحت (ناحية لاعبنا) لفوق ناحية الخصم.
          final g = await tester.startGesture(Offset(w * 0.5, h * 0.82));
          for (var st = 1; st <= 3; st++) {
            await g.moveTo(Offset(
                w * 0.5 + (rnd.nextDouble() - 0.5) * w * 0.25,
                h * 0.82 - h * 0.62 * st / 3));
            await tester.pump(const Duration(milliseconds: 16));
          }
          await g.up();
          await tester.pump(const Duration(milliseconds: 40));
        }
        if (swipeOn && f % 9 == 2) {
          await swipe();
          await tester.pump(const Duration(milliseconds: 40));
        }
        if (tapOn && f % 12 == 4) {
          final dx = 30 + rnd.nextDouble() * (w - 60);
          final dy = h * 0.40 + rnd.nextDouble() * (h * 0.45);
          await tester.tapAt(Offset(dx, dy));
          await tester.pump(const Duration(milliseconds: 40));
        }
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
