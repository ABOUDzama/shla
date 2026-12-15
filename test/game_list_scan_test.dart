import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/data/game_art.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/game_registry.dart';
import 'package:shella/services/settings_service.dart';

/// مسح كامل لـ١٠٦ لعبة على نفس المصدر اللي الكارت بيرسم منه (kGameArtAll)،
/// + شوت لقايمة الألعاب والأغلفة اللي كانت بتقع على الأيقونة الافتراضية.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final outDir = Directory('${Directory.systemTemp.path}/list_scan');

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

  test('every game has an ASCII cover path that exists on disk', () {
    final missing = <String>[];
    final nonAscii = <String>[];
    final noFile = <String>[];
    for (final g in GameRegistry.games) {
      final p = kGameArtAll[g.title];
      if (p == null || p.isEmpty) {
        missing.add(g.title);
        continue;
      }
      if (p.codeUnits.any((c) => c > 127)) nonAscii.add('${g.title} -> $p');
      if (!File(p).existsSync()) noFile.add('${g.title} -> $p');
    }
    // ignore: avoid_print
    print('SCAN total=${GameRegistry.games.length} missing=${missing.length} nonAscii=${nonAscii.length} noFile=${noFile.length}');
    if (missing.isNotEmpty) print('MISSING $missing');
    if (nonAscii.isNotEmpty) print('NONASCII $nonAscii');
    if (noFile.isNotEmpty) print('NOFILE $noFile');
    expect(missing, isEmpty);
    expect(nonAscii, isEmpty);
    expect(noFile, isEmpty);
  });

  testWidgets('game list shows those covers', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: RepaintBoundary(
          key: boundaryKey,
          child: const Directionality(textDirection: TextDirection.rtl, child: HomeScreen()),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 180));
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 900)));

    Future<void> grab(String name) async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 180));
      }
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 700)));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 180));
      }
      tester.takeException();
      final bb = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final ll = bb.debugLayer! as OffsetLayer;
      final img = await tester.runAsync(() => ll.toImage(bb.paintBounds, pixelRatio: 2.0));
      final dd = await tester.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
      File('${outDir.path}/$name.png').writeAsBytesSync(dd!.buffer.asUint8List());
      // ignore: avoid_print
      print('SCAN shot $name icons=${find.byIcon(Icons.sports_esports).evaluate().length}');
    }

    // الخمسة اللي كانوا بيقعوا على الأيقونة (و«حجر ورقة مقص» معاهم).
    await tester.scrollUntilVisible(
      find.text('حساب سريع'),
      220,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 40,
    );
    // نرفع شوية لفوق عشان صف «خمّن الرقم / حساب سريع» يبان كامل.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 150));
    await tester.pump(const Duration(milliseconds: 300));
    await grab('list_after_1');
    await tester.scrollUntilVisible(
      find.text('الكلمة الناقصة'),
      140,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 20,
    );
    await grab('list_after_2');
    await tester.scrollUntilVisible(
      find.text('حجر ورقة مقص'),
      -160,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 20,
    );
    await grab('list_after_3');
    final icons = find.byIcon(Icons.sports_esports).evaluate().length;
    expect(icons, 0);
  });
}
