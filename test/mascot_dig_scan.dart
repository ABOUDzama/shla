import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/drifting_mascot.dart';
import 'package:shella/mascot/farfoush_rig.dart';
import 'package:shella/mascot/floating_mascot.dart';
import 'package:shella/mascot/mascot_perches.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/screens/pet_house_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

/// سكان: (١) نبضة الحفر في بيت فرفوش للحيوان الأرضي، (٢) نطاق فرفوش العايم
/// بعد ما اتشال الشريط المحجوز.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final outDir = Directory('${Platform.environment['HOME']}/shots/dig');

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
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  testWidgets('ground animal digs inside the pet house', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    FarfoushRig.skin = 'crocodile';

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const <String>['Noto Color Emoji']),
        home: RepaintBoundary(
          key: boundaryKey,
          child: const Directionality(
            textDirection: TextDirection.rtl,
            child: PetHouseScreen(),
          ),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    bool rigFlying() {
      final rigs = tester.widgetList<FarfoushRig>(find.byType(FarfoushRig));
      return rigs.any((r) => r.flying);
    }

    Future<void> grab(String name) async {
      final b =
          boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final image =
          await tester.runAsync(() => layer.toImage(b.paintBounds, pixelRatio: 2.0));
      final data = await tester
          .runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
      File('${outDir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    }

    var sawDig = false;
    for (var t = 0; t < 14; t++) {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      final flying = rigFlying();
      if (flying && !sawDig) {
        sawDig = true;
        // نستنى الفريم الجديد يتفكّ قبل اللقطة، وإلا الشكل بيطلع فاضي
        // (الفريم بيتغيّر كل ١٧٥ مللي ومسار الصورة جديد كل مرة).
        for (var round = 0; round < 4; round++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 250)));
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 40));
          }
        }
        final imgs = find.descendant(
            of: find.byType(FarfoushRig).first, matching: find.byType(Image));
        for (final w in tester.widgetList<Image>(imgs)) {
          final im = w.image;
          // ignore: avoid_print
          print('DIGIMG ${im is AssetImage ? im.assetName : im.runtimeType}');
        }
        await grab('dig_on');
        // ignore: avoid_print
        print('DIG first flying=true at step $t');
      }
      if (!flying && sawDig) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 350)));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
        await grab('dig_off');
        // ignore: avoid_print
        print('DIG back to standing at step $t');
        break;
      }
    }
    // ignore: avoid_print
    print('DIG sawDig=$sawDig');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('dig cycle burst: 60 frames at 100ms', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    FarfoushRig.skin = 'crocodile';
    final burst = Directory('${outDir.path}/burst');
    if (!burst.existsSync()) burst.createSync(recursive: true);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const <String>['Noto Color Emoji']),
        home: RepaintBoundary(
          key: boundaryKey,
          child: const Directionality(
            textDirection: TextDirection.rtl,
            child: PetHouseScreen(),
          ),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    for (var f = 0; f < 60; f++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 90)));
      final flying =
          tester.widgetList<FarfoushRig>(find.byType(FarfoushRig)).any((r) => r.flying);
      final b = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final image =
          await tester.runAsync(() => layer.toImage(b.paintBounds, pixelRatio: 2.0));
      final data = await tester
          .runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
      File('${burst.path}/b${f.toString().padLeft(3, '0')}_${flying ? 'dig' : 'stand'}.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
    }
    // ignore: avoid_print
    print('BURST done');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('mascot scope: home and 1234 only, free flight', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    FarfoushRig.skin = '';

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const <String>['Noto Color Emoji']),
        navigatorObservers: <NavigatorObserver>[FloatingMascotRouteObserver()],
        home: RepaintBoundary(
          key: boundaryKey,
          child: const DriftingMascotLayer(
            bottomReserve: 84,
            bandHeight: 0,
            child: HomeScreen(),
          ),
        ),
      ),
    );
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 180));
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 160));
    }

    for (final label in <String>['الألعاب', '1234', 'شلتي', 'الكأس']) {
      final f = find.text(label);
      if (f.evaluate().isNotEmpty) {
        await tester.tap(f.last, warnIfMissed: false);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 160));
        }
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      }
      tester.takeException();
      // ignore: avoid_print
      print('SCOPE $label allowed=${floatingMascotTabAllowed.value} '
          'placed=${MascotPerches.lastPlaced.value}');
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
