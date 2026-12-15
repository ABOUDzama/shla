import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show OffsetLayer;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/drifting_mascot.dart';
import 'package:shella/mascot/farfoush_rig.dart';
import 'package:shella/mascot/floating_mascot.dart';
import 'package:shella/mascot/mascot_perches.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/screens/store_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

/// شوتات لنطاق فرفوش العايم: الهوم (ظاهر)، المتجر (مختفي)، وبعد تغيير
/// الشخصية (بيتغير فوراً وهو عايم).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final outDir = Directory('${Directory.systemTemp.path}/shla_scope');
  final tag = Platform.environment['SHLA_TAG'] ?? 'shot';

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
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  tearDownAll(() => AudioService.mutedForTests = false);

  Future<void> settle(WidgetTester tester, {int rounds = 10}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 600)));
    for (var i = 0; i < rounds; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    tester.takeException();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    // بنصور من الـlayer مباشرة مش من الـboundary: الطبقة العايمة بتأنمي على
    // طول فالـboundary دايماً "محتاجة رسم" وبتترفض.
    await tester.pump(const Duration(milliseconds: 16));
    final b = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final layer = b.debugLayer! as OffsetLayer;
    final image = await tester.runAsync(
        () => layer.toImage(b.paintBounds, pixelRatio: 2.0));
    final data = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
    final p = '${outDir.path}/${tag}_$name.png';
    File(p).writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SCOPE $name -> $p');
  }

  // الهوم فيه فرخوش بتاعه (صورة الشلة)، فبنستهدف الطير العايم بمفتاحه.
  Finder drifting(String skin) => find.byKey(ValueKey<String>('drift_rig_$skin'));

  Widget app() => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        navigatorObservers: <NavigatorObserver>[FloatingMascotRouteObserver()],
        home: RepaintBoundary(
          key: boundaryKey,
          child: DriftingMascotLayer(
            bottomReserve: 84,
            bandHeight: kFloatingMascotBand,
            child: const HomeScreen(),
          ),
        ),
      );

  testWidgets('home shows the bird, a pushed page hides it, skin swaps it', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    FarfoushRig.skin = '';
    floatingMascotTabAllowed.value = true;

    await tester.pumpWidget(app());
    await settle(tester, rounds: 14);
    // ignore: avoid_print
    print('SCOPE home depth=${floatingMascotRouteDepth.value} allowed=${floatingMascotTabAllowed.value} hidden=${floatingMascotHidden.value} avoid=${MascotPerches.avoid.value.length} placed=${MascotPerches.lastPlaced.value} rects=${MascotPerches.avoid.value.map((r) => "${r.top.toInt()}..${r.bottom.toInt()}").toList()}');
    expect(drifting(''), findsOneWidget);
    final placed = MascotPerches.lastPlaced.value!;
    // الشريط المحجوز: من h-84-96 لـ h-84.
    final bandTop = 720 - 84 - kFloatingMascotBand;
    final bandBottom = 720 - 84;
    // ignore: avoid_print
    print('SCOPE band=$bandTop..$bandBottom placed=$placed');
    expect(placed.top, greaterThanOrEqualTo(bandTop - 1));
    expect(placed.bottom, lessThanOrEqualTo(bandBottom + 1));
    for (final a in MascotPerches.avoid.value) {
      expect(a.overlaps(placed), isFalse, reason: 'الطير غطى $a');
    }
    await capture(tester, '1_home');

    // شاشة المتجر مفتوحة فوق الهوم: الطير لازم يختفي تماماً.
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    // TickerMode مقفول عشان المتجر بيأنمي على طول، ولقطة الـboundary بترفض
    // تتصور وهي محتاجة رسم.
    nav.push(MaterialPageRoute<void>(builder: (_) => const StoreScreen()));
    await settle(tester, rounds: 10);
    // ignore: avoid_print
    print('SCOPE store depth=${floatingMascotRouteDepth.value} rig=${drifting('').evaluate().length}');
    expect(drifting(''), findsNothing);
    await capture(tester, '2_store_hidden');

    // رجوع للهوم، وبعدها تغيير الشخصية وهو عايم: لازم يعيد رسم نفسه.
    nav.pop();
    await settle(tester, rounds: 8);
    expect(drifting(''), findsOneWidget);
    FarfoushRig.skin = 'penguin';
    await settle(tester, rounds: 8);
    // ignore: avoid_print
    print('SCOPE skin=${FarfoushRig.skin} placed=${MascotPerches.lastPlaced.value} rects=${MascotPerches.avoid.value.map((r) => "${r.top.toInt()}..${r.bottom.toInt()}").toList()}');
    expect(drifting('penguin'), findsOneWidget);
    expect(drifting(''), findsNothing);
    await capture(tester, '3_skin_penguin');
    FarfoushRig.skin = '';
  });
}
