import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/mascot_studio_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outDir = Directory('${Platform.environment['HOME']}/shots/studio2');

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

  Future<void> shot(WidgetTester tester, GlobalKey key, String name) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 260)));
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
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

  Future<void> tapTab(WidgetTester tester, String label) async {
    final f = find.text(label);
    for (var i = 0; i < 5 && f.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).at(0), const Offset(80, 0));
      await tester.pump(const Duration(milliseconds: 140));
    }
    for (var i = 0; i < 6 && f.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).at(0), const Offset(-80, 0));
      await tester.pump(const Duration(milliseconds: 140));
    }
    if (f.evaluate().isEmpty) {
      // ignore: avoid_print
      print('MISSING TAB $label');
      return;
    }
    await tester.tap(f.first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 220));
  }

  Future<void> tapText(WidgetTester tester, String label) async {
    final f = find.text(label);
    await tester.ensureVisible(f);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(f, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('studio tabs', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const <String>['Noto Color Emoji']),
        home: RepaintBoundary(
          key: key,
          child: const Directionality(
            textDirection: TextDirection.rtl,
            child: MascotStudioScreen(),
          ),
        ),
      ),
    );
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 160));
    }
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 900)));
    await shot(tester, key, 's1_shape_tab');

    await tapText(tester, 'الجسم');
    await shot(tester, key, 's2_body_tab');

    // قطعتين ورا بعض في نفس الخانة: التانية لازم تستبدل الأولى.
    await tapText(tester, 'مرولة');
    await tapText(tester, 'وشاح');
    await shot(tester, key, 's3_body_replaced');

    // خانتين مختلفتين مع بعض: طاقية + نضارة.
    await tapText(tester, 'الراس');
    await tapText(tester, 'طاقية');
    await tapText(tester, 'الوش');
    await tapText(tester, 'نضارة');
    await shot(tester, key, 's4_head_face');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
