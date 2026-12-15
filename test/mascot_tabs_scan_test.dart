import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/drifting_mascot.dart';
import 'package:shella/mascot/floating_mascot.dart';
import 'package:shella/mascot/mascot_perches.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

/// كل تاب من تابات الهوم: هل الطير العايم موجود؟ + لقطة لكل تاب.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final outDir = Directory('${Directory.systemTemp.path}/mascot_scope_tabs');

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

  testWidgets('which tabs show the drifting mascot', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    floatingMascotTabAllowed.value = true;
    floatingMascotRouteDepth.value = 1;

    await tester.pumpWidget(
      MaterialApp(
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
      ),
    );
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 180));
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 800)));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 180));
    }

    const tabs = <String>[
      'الألعاب',
      'أونلاين',
      'بلوتوث',
      'شلتي',
      '1234',
      'الكأس',
      'الترتيب',
    ];
    for (final label in tabs) {
      final f = find.text(label);
      if (f.evaluate().isNotEmpty) {
        await tester.tap(f.last, warnIfMissed: false);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 160));
        }
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 160));
        }
      }
      tester.takeException();
      final rigs = find.byKey(const ValueKey<String>('drift_rig_')).evaluate().length;
      final allowed = floatingMascotTabAllowed.value;
      // ignore: avoid_print
      print('TABS $label rigs=$rigs allowed=$allowed placed=${MascotPerches.lastPlaced.value}');
      final b = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final image = await tester.runAsync(() => layer.toImage(b.paintBounds, pixelRatio: 2.0));
      final data = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
      File('${outDir.path}/tab_$label.png').writeAsBytesSync(data!.buffer.asUint8List());
    }
  });
}
