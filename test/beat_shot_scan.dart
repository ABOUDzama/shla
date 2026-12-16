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
import 'package:shella/mascot/farfoush_rig.dart';
import 'package:shella/services/pet_house_service.dart';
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
      'Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black'
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')
            ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes))))
          .load();
    }
    for (final f in <String>['Tajawal-Bold.ttf', 'Tajawal-ExtraBold.ttf']) {
      final tb = await File('assets/fonts/$f').readAsBytes();
      await (FontLoader('Tajawal')
            ..addFont(Future<ByteData>.value(ByteData.sublistView(tb))))
          .load();
    }
    final icons = await File(
            '${Platform.environment['HOME']}/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes();
    await (FontLoader('MaterialIcons')
          ..addFont(Future<ByteData>.value(ByteData.sublistView(icons))))
        .load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future<ByteData>.value(ByteData.sublistView(emoji))))
        .load();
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
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  testWidgets('beat game', (tester) async {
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
      await tester.runAsync(() => GoogleFonts.pendingFonts(<TextStyle>[
            flatCairo(fontWeight: FontWeight.w800),
            flatCairo(fontWeight: FontWeight.w900),
          ]));
      await settle(4);
    }

    Future<void> shot(String name, {int frames = 4}) async {
      await resolveFonts();
      await settle(frames);
      final b =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final image = await tester.runAsync(
          () => layer.toImage(b.paintBounds, pixelRatio: 2.0));
      final data = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.png));
      File('${outDir.path}/$name.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT $name');
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme:
              ThemeData(fontFamilyFallback: const <String>['Noto Color Emoji']),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: PetGamesScreen(),
          ),
        ),
      ),
    );
    await settle(12);

    final entry = find.text('طبطبة');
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
    await shot('b0_open');

    final play = find.text('يلا نلعب');
    if (play.evaluate().isNotEmpty) {
      await tester.tap(play.first, warnIfMissed: false);
    }
    await settle(4);
    await shot('b1_play');

    // نقرا مكان النغمة من الشجرة، فندوس على الخط في وقتها بالظبط.
    double? lineTop() {
      for (final e in find.byType(Positioned).evaluate()) {
        final p = e.widget as Positioned;
        if (p.left == 0 && p.right == 0 && p.top != null) return p.top;
      }
      return null;
    }

    final lanes = find.byIcon(Icons.touch_app_rounded);
    final btnY = tester.getCenter(lanes.first).dy;
    var hitCount = 0;
    for (var i = 0; i < 1200; i++) {
      final lt = lineTop();
      if (lt != null) {
        final h = lt / 0.84;
        for (final e in find.byType(Positioned).evaluate()) {
          final p = e.widget as Positioned;
          if (p.height != 30 || p.top == null || p.left == null) continue;
          final center = p.top! + 15;
          if ((center - lt).abs() < 0.10 * h) {
            final x = p.left! + (p.width ?? 0) / 2;
            await tester.tapAt(Offset(x, btnY));
            hitCount++;
            await tester.pump(const Duration(milliseconds: 16));
            break;
          }
        }
      }
      await tester.pump(const Duration(milliseconds: 16));
      if (i == 300) await shot('b2_hit', frames: 2);
    }
    // ignore: avoid_print
    print('taps that landed on the line: $hitCount');
    // الوقت يخلص عشان كارت النتيجة وأفضل نتيجة.
    for (var k = 0; k < 50; k++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await settle(8);
    await shot('b3_result');
    // ignore: avoid_print
    print('best after round: ${PetBestService.best('beat')}');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
