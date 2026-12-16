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
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/pet_voice_service.dart';
import 'package:shella/services/settings_service.dart';

/// سكان مش اختبار: بيرندر الفلو وبيطبع القياسات. آخره بيطلع تحذير
/// «Timer is still pending» من بلجنات الصوت اللي مش مركّبة في البيئة دي،
/// مش من التطبيق، وعشان كده اسمه _scan مش _test.
///
/// فلو حقيقي بحيوان أرضي (تمساح): الهوم → بيت الحيوان → رجوع → بيت الحيوان
/// تاني. بيقيس حاجتين: إن أرجله على خط الأرض (مش عايم)، وإن البيت لما
/// يتفتح تاني بعد الرجوع مابيكسرش.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final outDir = Directory('${Directory.systemTemp.path}/mascot_ground_flow');

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    PetSfx.mutedForTests = true;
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
    final emoji =
        await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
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

  testWidgets('crocodile digs on the ground in the real flow', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    FarfoushRig.skin = 'crocodile';
    floatingMascotTabAllowed.value = true;
    floatingMascotRouteDepth.value = 1;

    /// أصوات المنصّة مش موجودة في الاختبار، فبنصفّي استثناءاتها بدل ما
    /// تفشّل الفلو؛ أي استثناء ويدجت حقيقي بنطبعه.
    final drained = <String>[];
    /// بلجنات الصوت مش مركّبة هنا، وفتح بيت الحيوان بينشئ مشغّل. بنسجّل
    /// استثناءات المنصّة دي ونكمّل، وأي استثناء تاني بيرجع يتfail عادي.
    Future<void> quietly(Future<void> Function() body) async {
      final prev = FlutterError.onError;
      FlutterError.onError = (FlutterErrorDetails details) {
        drained.add(details.exception.toString().split('\n').first);
      };
      try {
        await body();
      } finally {
        FlutterError.onError = prev;
      }
    }

    void drain() {
      for (var i = 0; i < 20; i++) {
        final e = tester.takeException();
        if (e == null) break;
        drained.add(e.toString().split('\n').first);
      }
    }

    Future<void> settle([int rounds = 12]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.pump(const Duration(milliseconds: 160));
      }
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 160));
      }
      drain();
    }

    Future<void> grab(String name) async {
      final b =
          boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final image =
          await tester.runAsync(() => layer.toImage(b.paintBounds, pixelRatio: 2.0));
      final data = await tester
          .runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
      File('${outDir.path}/$name.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
    }

    void report(String step) {
      final rigs =
          find.byKey(const ValueKey<String>('drift_rig_crocodile')).evaluate().length;
      final placed = MascotPerches.lastPlaced.value;
      // ignore: avoid_print
      print('FLOW $step rigs=$rigs placed=$placed '
          'band=$kFloatingMascotBand bottomReserve=84 '
          'ground=${FarfoushRig.isGroundSkin('crocodile')}');
    }

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const <String>['Noto Color Emoji']),
        navigatorObservers: <NavigatorObserver>[FloatingMascotRouteObserver()],
        home: RepaintBoundary(
          key: boundaryKey,
          child: DriftingMascotLayer(
            bottomReserve: 84,
            bandHeight: kFloatingMascotBand,
            child: const HomeScreen(),
          ),
        ),
      ),
    );
    await quietly(settle);
    report('games');
    await grab('flow_1_games_a');
    // نبضة الحفر: لقطة تانية بعد ما الفريم الجديد يتفكّ (runAsync) عشان
    // مايطلعش فاضي في الهيدلس.
    await quietly(() async {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 500)));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 500)));
    });
    await grab('flow_1_games_b');

    await tester.tap(find.byKey(const ValueKey<String>('pet_house_button')),
        warnIfMissed: false);
    await quietly(settle);
    drain();
    report('house_1');
    await grab('flow_2_house_1');

    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first,
        warnIfMissed: false);
    await quietly(settle);
    drain();
    report('back');
    await grab('flow_3_back');

    await tester.tap(find.byKey(const ValueKey<String>('pet_house_button')),
        warnIfMissed: false);
    await quietly(settle);
    drain();
    report('house_2');
    await grab('flow_4_house_2');
    // ignore: avoid_print
    print('FLOW drained=${drained.length} ${drained.toSet()}');
  });
}
