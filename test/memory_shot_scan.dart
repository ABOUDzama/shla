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

  testWidgets('memory game', (tester) async {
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
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(PetGamesScreen));
      for (final f in PetFood.all) {
        await precacheImage(AssetImage(f.image), ctx);
      }
    });
    await settle(4);

    await tester.tap(find.text('ذاكرة الأكل').first, warnIfMissed: false);
    await settle(10);
    await shot('m0_open');

    final play = find.text('يلا نلعب');
    if (play.evaluate().isNotEmpty) {
      await tester.tap(play.first, warnIfMissed: false);
    }
    await settle(8);

    // نلعب فعلاً: نقلّب الكروت واحد ورا التاني.
    Future<void> tapCard(int i) async {
      final f = find.byKey(ValueKey<String>('mem_card_$i'));
      if (f.evaluate().isEmpty) return;
      await tester.tap(f.first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 150));
    }

    Future<void> resolve() async {
      await tester.pump(const Duration(milliseconds: 800));
      await settle(2);
    }

    String? idAt(int i) {
      final f = find.descendant(
        of: find.byKey(ValueKey<String>('mem_card_$i')),
        matching: find.byType(PetFoodIcon),
      );
      if (f.evaluate().isEmpty) return null;
      return (f.evaluate().first.widget as PetFoodIcon).food.id;
    }

    await tapCard(0);
    await tapCard(1);
    await shot('m1_reveal', frames: 2);
    await resolve();

    // نلعب بذكاء: نقلّب ٠، وبعدها كل كارت لحد ما نلاقي اللي يشبهه.
    var matched = false;
    for (var j = 2; j < 12 && !matched; j++) {
      await tapCard(0);
      final a = idAt(0);
      await tapCard(j);
      final b = idAt(j);
      if (a != null && a == b) {
        matched = true;
        // ignore: avoid_print
        print('matched $a at card 0 and $j');
        await tester.pump(const Duration(milliseconds: 200));
        await shot('m2_match', frames: 2);
      } else {
        await resolve();
      }
    }
    await shot('m2_board');
    // ignore: avoid_print
    print('best during play: ${PetBestService.best('memory')}');

    // الوقت يخلص: كارت النتيجة وأفضل نتيجة.
    for (var k = 0; k < 60; k++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await settle(8);
    await shot('m3_result');
    // ignore: avoid_print
    print('best after round: ${PetBestService.best('memory')}');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
