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
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

/// سكان زقزوق: بينزل الأرض يحفر ويرجع يطير — لقطات من الدورة كاملة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final outDir = Directory('${Platform.environment['HOME']}/shots/zaq');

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

  testWidgets('zaqzouq lands, digs, flies', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    FarfoushRig.skin = '';
    floatingMascotTabAllowed.value = true;
    floatingMascotRouteDepth.value = 1;

    Future<void> settle(int rounds) async {
      for (var i = 0; i < rounds; i++) {
        await tester.pump(const Duration(milliseconds: 120));
        await tester
            .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      }
    }

    Future<void> grab(String name) async {
      final b =
          boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final image = await tester
          .runAsync(() => layer.toImage(b.paintBounds, pixelRatio: 2.0));
      final data = await tester
          .runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
      File('${outDir.path}/$name.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
    }

    bool diggingNow() => tester
        .widgetList<FarfoushRig>(find.byType(FarfoushRig))
        .any((r) => r.digging);
    bool flyingNow() => tester
        .widgetList<FarfoushRig>(find.byType(FarfoushRig))
        .any((r) => r.flying);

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
    await settle(14);
    // ignore: avoid_print
    print('ZAQ start placed=${MascotPerches.lastPlaced.value} '
        'flying=${flyingNow()} digging=${diggingNow()}');
    await grab('zaq_0_fly');

    var gotDig = false;
    var digFrame = 0;
    for (var step = 0; step < 400 && !gotDig; step++) {
      await settle(1);
      if (diggingNow()) {
        gotDig = true;
        // ignore: avoid_print
        print('ZAQ digging at step $step placed=${MascotPerches.lastPlaced.value}');
        await settle(4);
        await grab('zaq_1_dig_start');
        await settle(3);
        await grab('zaq_2_dig_mid');
        digFrame = step;
      }
    }
    if (gotDig) {
      var backToFly = false;
      for (var step = digFrame; step < digFrame + 120 && !backToFly; step++) {
        await settle(1);
        if (!diggingNow() && flyingNow()) {
          backToFly = true;
          await settle(2);
          await grab('zaq_3_fly_again');
          // ignore: avoid_print
          print('ZAQ back to flying at step $step placed=${MascotPerches.lastPlaced.value}');
        }
      }
      // ignore: avoid_print
      print('ZAQ backToFly=$backToFly');
    }
    // ignore: avoid_print
    print('ZAQ gotDig=$gotDig');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
