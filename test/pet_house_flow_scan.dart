import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/mascot_skin.dart';
import 'package:shella/screens/pet_house_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/pet_house_service.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outDir = Directory('${Platform.environment['HOME']}/shots/house');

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

  testWidgets('house flow', (tester) async {
    PetHouseService.seed(PetNeeds(hunger: 22, energy: 66, joy: 50, hygiene: 28));
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();

    Future<void> settle([int frames = 8]) async {
      for (var i = 0; i < frames; i++) {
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
      final n = PetHouseService.needs.value;
      // ignore: avoid_print
      print('SHOT $name hunger=${n.hunger.toStringAsFixed(0)} '
          'energy=${n.energy.toStringAsFixed(0)} joy=${n.joy.toStringAsFixed(0)} '
          'hygiene=${n.hygiene.toStringAsFixed(0)} '
          'sleeping=${PetHouseService.sleeping.value}');
    }

    Future<void> pumpHouse() async {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme:
              ThemeData(fontFamilyFallback: const <String>['Noto Color Emoji']),
          home: RepaintBoundary(
            key: key,
            child: const PetHouseScreen(),
          ),
        ),
      );
      await settle(12);
      // أرت الأكل بيتحمّل هنا، وإلا الصور بتطلع دوائر فاضية في الشوت.
      await tester.runAsync(() async {
        final ctx = tester.element(find.byType(PetHouseScreen));
        for (final f in PetFood.all) {
          await precacheImage(AssetImage(f.image), ctx);
        }
      });
      await settle(4);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 500)));
      await settle(4);
    }

    await pumpHouse();
    await shot('f1_living');

    // المطبخ: نفتح باب التلاجة، نسحب أكل، ونسحبه لبقّه.
    await tester.tap(find.text('المطبخ'), warnIfMissed: false);
    await settle(6);
    await shot('f2_kitchen');

    await tester.tap(find.text('اسحب الباب'), warnIfMissed: false);
    await settle(6);
    await shot('f3_fridge_open');

    final draggables = find.byType(Draggable<PetFood>);
    // ignore: avoid_print
    print('fridge draggables: ${draggables.evaluate().length}');
    if (draggables.evaluate().isNotEmpty) {
      final food = tester.getCenter(draggables.first);
      final pet = tester.getCenter(find.text('اسحبه لبقّه').hitTestable().evaluate().isEmpty
          ? draggables.first
          : draggables.first);
      // ignore: avoid_print
      print('food at $food');
      final mouth = Offset(180, 452);
      final g = await tester.startGesture(food);
      await tester.pump(const Duration(milliseconds: 120));
      for (var i = 1; i <= 8; i++) {
        await g.moveTo(Offset(food.dx + (mouth.dx - food.dx) * i / 8,
            food.dy + (mouth.dy - food.dy) * i / 8));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await g.up();
      await settle(6);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 1600)));
      await settle(6);
      // ignore: avoid_print
      print('pet center $pet');
    }
    await shot('f4_after_eat');

    // الحمام: دش → مبلول → صابون → تنشيف بلمسة على الجسم.
    await tester.tap(find.text('الحمام'), warnIfMissed: false);
    await settle(6);
    await tester.tap(find.text('دش'), warnIfMissed: false);
    await settle(4);
    await shot('f5_wet');
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2600)));
    await settle(4);
    await tester.tap(find.text('صابون'), warnIfMissed: false);
    await settle(4);
    await shot('f6_soap');
    await tester.tapAt(const Offset(180, 470));
    await tester.pump(const Duration(milliseconds: 400));
    await settle(10);
    await shot('f7_dried');

    // أوضة النوم: النور يقفل → ينام.
    await tester.tap(find.text('أوضة النوم'), warnIfMissed: false);
    await settle(6);
    await tester.tap(find.text('اقفل النور'), warnIfMissed: false);
    await settle(6);
    await shot('f8_sleep');

    // خروج ورجوع: شاشة جديدة من الصفر، الحالة لازم تفضل.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 300));
    await pumpHouse();
    await shot('f9_return');

    // حيوان أرضي مش طير في نفس البيت.
    await MascotSkin.set('crocodile');
    await pumpHouse();
    await tester.tap(find.text('المطبخ'), warnIfMissed: false);
    await settle(6);
    await shot('f10_crocodile');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
