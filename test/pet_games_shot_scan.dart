import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/pet_games_screen.dart';
import 'package:shella/services/pet_house_service.dart';
import 'package:shella/services/audio_service.dart';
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

  testWidgets('pet games', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();

    Future<void> settle([int n = 10]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 160));
      }
    }

    Future<void> shot(String name) async {
      await settle(4);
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
    // أرت الأكل لازم يتحمّل قبل الشوت، وإلا بيتطلع دوائر فاضية.
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(PetGamesScreen));
      for (final f in PetFood.all) {
        await precacheImage(AssetImage(f.image), ctx);
      }
    });
    await settle(4);
    await shot('g0_list');

    const titles = <String>[
      'فرفوش جعان',
      'دغدغة',
      'خمّن اللون',
      'رتّب الأكل',
      'الغميضة',
      'بالون',
      'ذاكرة الأكل',
      'مزاج فرفوش',
      'قفزة الحبل',
      'جرى فرفوش',
    ];
    for (var i = 0; i < titles.length; i++) {
      final f = find.text(titles[i]);
      if (f.evaluate().isEmpty) {
        // ignore: avoid_print
        print('MISSING card ${titles[i]}');
        continue;
      }
      await tester.tap(f.first, warnIfMissed: false);
      await settle(10);
      await shot('g${i + 1}_open');
      final play = find.text('يلا نلعب');
      if (play.evaluate().isNotEmpty) {
        await tester.tap(play.first, warnIfMissed: false);
      }
      await settle(8);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 600)));
      await settle(4);
      await shot('g${i + 1}_play');
      // نلعب فعلاً: لمسات على أماكن الأكل عشان العدّاد يتحرك.
      if (i == 0) {
        // ندوس على الأكل نفسه: أي GestureDetector مقاسه زي دايرة الأكل.
        for (var k = 0; k < 40; k++) {
          final gds = find.byType(GestureDetector).evaluate().toList();
          Offset? hit;
          for (final e in gds) {
            final box = e.renderObject as RenderBox?;
            if (box == null || !box.hasSize) continue;
            final sz = box.size;
            if (sz.width > 40 && sz.width < 90 && sz.height == sz.width) {
              hit = box.localToGlobal(sz.center(Offset.zero));
              break;
            }
          }
          if (hit != null) {
            await tester.tapAt(hit);
          }
          await tester.pump(const Duration(milliseconds: 150));
        }
        await shot('g1_scored');
      }
      // الوقت يخلص عشان كارت النتيجة يبان.
      for (var k = 0; k < 34; k++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await settle(6);
      await shot('g${i + 1}_result');
      // نفس الكارت بعد ثانية ونص: لو الخط بيتحل بعد أول رسم، الفرق هيبان.
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 1500)));
      await settle(6);
      await shot('g${i + 1}_result_late');
      final claim = find.text('خد العملات');
      if (claim.evaluate().isNotEmpty) {
        await tester.tap(claim.first, warnIfMissed: false);
      } else {
        final close = find.byIcon(Icons.close_rounded);
        if (close.evaluate().isNotEmpty) {
          await tester.tap(close.first, warnIfMissed: false);
        }
      }
      await settle(10);
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
