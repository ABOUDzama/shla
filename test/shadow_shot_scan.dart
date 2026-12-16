import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/pet_games_screen.dart';
import 'package:shella/services/pet_best_service.dart';
import 'package:shella/widgets/pet_food_icon.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/theme/flat_theme.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outDir = Directory('${Platform.environment['HOME']}/shots/games');

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in <String>[
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black',
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader(
        'Cairo',
      )..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)))).load();
    }
    for (final f in <String>['Tajawal-Bold.ttf', 'Tajawal-ExtraBold.ttf']) {
      final tb = await File('assets/fonts/$f').readAsBytes();
      await (FontLoader(
        'Tajawal',
      )..addFont(Future<ByteData>.value(ByteData.sublistView(tb)))).load();
    }
    final icons = await File(
      '${Platform.environment['HOME']}/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(Future<ByteData>.value(ByteData.sublistView(icons)))).load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader(
      'Noto Color Emoji',
    )..addFont(Future<ByteData>.value(ByteData.sublistView(emoji)))).load();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in <String>[
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
      'plugins.flutter.io/share',
      'flutter.baseflow.com/permissions/methods',
      'com.llfbandit.record/messages',
      'plugin.csdcorp/speech_to_text',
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
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  testWidgets('shadow game', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();

    Future<void> settle([int n = 10]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 160));
      }
    }

    Future<void> resolveFonts() async {
      await tester.runAsync(
        () => GoogleFonts.pendingFonts(<TextStyle>[
          flatCairo(fontWeight: FontWeight.w800),
          flatCairo(fontWeight: FontWeight.w900),
        ]),
      );
      await settle(4);
    }

    Future<void> shot(String name, {int frames = 2, bool fonts = true}) async {
      if (fonts) await resolveFonts();
      await settle(frames);
      final b =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final image = await tester.runAsync(
        () => layer.toImage(b.paintBounds, pixelRatio: 2.0),
      );
      final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.png),
      );
      File(
        '${outDir.path}/$name.png',
      ).writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT $name');
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamilyFallback: const <String>['Noto Color Emoji'],
          ),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: PetGamesScreen(),
          ),
        ),
      ),
    );
    await settle(12);

    final entry = find.text('قفزة الظل');
    if (entry.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        entry,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(6);
    }
    await tester.tap(entry.first, warnIfMissed: false);
    await settle(10);
    await shot('s0_open');

    final play = find.text('يلا نلعب');
    if (play.evaluate().isNotEmpty) {
      await tester.tap(play.first, warnIfMissed: false);
    }
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await shot('s1_play', frames: 0, fonts: false);

    // نستنى لحد ما الظل يبقى على الدايرة وبعدين ندوس
    final shadow = find.byKey(const ValueKey('shadow'));
    final ring = find.byKey(const ValueKey('ring'));
    var aligned = false;
    for (var i = 0; i < 400; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      if (shadow.evaluate().isEmpty || ring.evaluate().isEmpty) continue;
      final dx = (tester.getCenter(shadow).dx - tester.getCenter(ring).dx)
          .abs();
      if (dx < 5) {
        aligned = true;
        break;
      }
    }
    // ignore: avoid_print
    print('ALIGNED $aligned');
    if (shadow.evaluate().isNotEmpty && ring.evaluate().isNotEmpty) {
      final Rect sr = tester.getRect(shadow);
      final Rect rr = tester.getRect(ring);
      // ignore: avoid_print
      print(
        'RECTS ${sr.left},${sr.top},${sr.right},${sr.bottom} '
        '${rr.left},${rr.top},${rr.right},${rr.bottom}',
      );
    }
    await tester.tapAt(tester.getCenter(ring));
    for (var i = 0; i < 2; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await shot('s2_hit', frames: 0, fonts: false);

    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await shot('s3_round2', frames: 0, fonts: false);

    // محاولة بعيدة عشان نشوف حالة الغلط
    var far = false;
    for (var i = 0; i < 400; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      if (shadow.evaluate().isEmpty || ring.evaluate().isEmpty) continue;
      final dx = (tester.getCenter(shadow).dx - tester.getCenter(ring).dx)
          .abs();
      if (dx > 90) {
        far = true;
        break;
      }
    }
    // ignore: avoid_print
    print('FAR $far');
    await tester.tapAt(tester.getCenter(ring));
    for (var i = 0; i < 2; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await shot('s4_miss', frames: 0, fonts: false);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  });
}
