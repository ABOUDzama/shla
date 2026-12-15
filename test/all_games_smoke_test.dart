import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/models/game_model.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/game_registry.dart';
import 'package:shella/services/settings_service.dart';

/// Opens every game in the registry, one by one, and records whether its
/// screen builds and paints without throwing. One PNG per game lands in
/// test/goldens/allgames/ so the report can show real rendered screens.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  // Keep the repo clean: renders land in the system temp dir.
  final sweepW = int.parse(Platform.environment['SHLA_W'] ?? '360');
  final outDir = Directory(
    '${Directory.systemTemp.path}/shla_allgames_$sweepW',
  );

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black',
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      final loader = FontLoader('Cairo')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    for (final f in ['Tajawal-Bold.ttf', 'Tajawal-ExtraBold.ttf']) {
      final tb = await File('assets/fonts/$f').readAsBytes();
      final tl = FontLoader('Tajawal')
        ..addFont(Future.value(ByteData.sublistView(tb)));
      await tl.load();
    }
    final icons = await File(
      Platform.environment['HOME']! +
          '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons)));
    await iconLoader.load();
    final emojiBytes = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    final emojiLoader = FontLoader('Noto Color Emoji')
      ..addFont(Future.value(ByteData.sublistView(emojiBytes)));
    await emojiLoader.load();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
      'plugins.flutter.io/share',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
    if (outDir.existsSync()) {
      for (final f in outDir.listSync()) {
        f.deleteSync();
      }
    } else {
      outDir.createSync(recursive: true);
    }
  });

  tearDownAll(() => AudioService.mutedForTests = false);

  Future<void> settle(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  String slug(String s) {
    final buf = StringBuffer();
    for (final r in s.runes) {
      buf.write(String.fromCharCode(r));
    }
    return buf
        .toString()
        .replaceAll(RegExp(r'[^\w\u0600-\u06FF]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  testWidgets('every registry game opens and paints', (tester) async {
    tester.view.physicalSize = Size(sweepW.toDouble(), sweepW == 360 ? 720 : 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            for (final w in [
              FontWeight.w400,
              FontWeight.w500,
              FontWeight.w600,
              FontWeight.w700,
              FontWeight.w800,
              FontWeight.w900,
            ])
              Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
          ],
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await tester.pump();

    final games = GameRegistry.games;
    final failures = <String>[];
    final empty = <String>[];
    var shot = 0;

    for (final GameModel g in games) {
      final label = '${g.arcade1234 ? '1234' : 'main'}/${g.title}';
      tester.takeException();
      try {
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: RepaintBoundary(key: boundaryKey, child: g.screen),
            ),
          ),
        );
        await settle(tester, 2);
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 250)));
        await settle(tester, 2);
        final err = tester.takeException();
        if (err != null) {
          failures.add('$label -> ${err.toString().split('\n').first}');
        } else {
          final cta = find.text('ابدأ اللعبة');
          if (cta.evaluate().isNotEmpty) {
            final r = tester.getRect(cta.first);
            // ignore: avoid_print
            print('SHOTFIT ${g.title} bottom=${r.bottom.toStringAsFixed(0)} cut=${(r.bottom - tester.view.physicalSize.height).toStringAsFixed(0)}');
          }
          final boundary = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await tester.runAsync(
            () => boundary.toImage(pixelRatio: 1.0),
          );
          final data = await tester.runAsync(
            () => image!.toByteData(format: ui.ImageByteFormat.png),
          );
          final bytes = data!.buffer.asUint8List();
          final name =
              '${shot.toString().padLeft(3, '0')}_${g.arcade1234 ? 'a' : 'm'}_${slug(g.title)}.png';
          File('${outDir.path}/$name').writeAsBytesSync(bytes);
          if (bytes.length < 6000) empty.add('$label (${bytes.length}B)');
        }
      } catch (e) {
        failures.add('$label -> threw ${e.toString().split('\n').first}');
      }
      shot++;
      // Drop the tree so the next game starts clean and timers get disposed.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 200));
      tester.takeException();
    }

    // ignore: avoid_print
    print('ALLGAMES total=${games.length} '
        'main=${games.where((g) => !g.arcade1234).length} '
        '1234=${games.where((g) => g.arcade1234).length}');
    // ignore: avoid_print
    print('ALLGAMES failures=${failures.length}');
    for (final f in failures) {
      // ignore: avoid_print
      print('ALLGAMES FAIL $f');
    }
    // ignore: avoid_print
    print('ALLGAMES blank=${empty.length}');
    for (final e in empty) {
      // ignore: avoid_print
      print('ALLGAMES BLANK $e');
    }
    expect(failures, isEmpty);
  });
}
