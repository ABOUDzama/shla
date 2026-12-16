import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/pet_games_screen.dart';
import 'package:shella/services/pet_best_service.dart';
import 'package:shella/widgets/pet_food_icon.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/theme/flat_theme.dart';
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

  testWidgets('catch game', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();

    Future<void> settle([int n = 10]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 160));
      }
    }

    Future<void> resolveFonts() async {
      await tester.runAsync(() => GoogleFonts.pendingFonts(<TextStyle>[
            flatCairo(fontWeight: FontWeight.w800),
            flatCairo(fontWeight: FontWeight.w900),
          ]));
      await settle(4);
    }

    Future<void> shot(String name, {int frames = 4}) async {
      await resolveFonts();
      await settle(frames);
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

    final entry = find.text('لمّة الأكل');
    if (entry.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        entry,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(6);
    }
    await tester.tap(entry.first, warnIfMissed: false);
    await settle(10);
    await shot('c0_open');

    final play = find.text('يلا نلعب');
    if (play.evaluate().isNotEmpty) {
      await tester.tap(play.first, warnIfMissed: false);
    }
    await settle(4);
    await shot('c1_play');

    // الطلب الحالي من النص، ومكان السلّة من الشجرة.
    String? wantName() {
      for (final e in find.byType(Text).evaluate()) {
        final t = (e.widget as Text).data ?? '';
        if (t.startsWith('عايز ')) return t.substring(5).trim();
      }
      return null;
    }

    Rect? basket() {
      for (final e in find.byType(Positioned).evaluate()) {
        final p = e.widget as Positioned;
        if (p.width == 110 && p.height == 56) {
          final box = e.renderObject! as RenderBox;
          final tl = box.localToGlobal(Offset.zero);
          return tl & box.size;
        }
      }
      return null;
    }

    var catches = 0;
    var moves = 0;
    for (var i = 0; i < 2400; i++) {
      final want = wantName();
      final bk = basket();
      if (want != null && bk != null) {
        PetFoodIcon? lowest;
        double lowY = -1;
        for (final e in find.byType(PetFoodIcon).evaluate()) {
          final icon = e.widget as PetFoodIcon;
          if (icon.food.name != want) continue;
          final box = e.renderObject! as RenderBox;
          final c = box.localToGlobal(box.size.center(Offset.zero));
          if (c.dy > lowY) {
            lowY = c.dy;
            lowest = icon;
          }
          if (c.dy > bk.top - 6) {
            // السلّة تحت الأكل: حرّكها تحته.
            final dx = c.dx;
            await tester.tapAt(Offset(dx, bk.top - 60));
            moves++;
            await tester.pump(const Duration(milliseconds: 16));
            break;
          }
        }
        if (lowest != null && lowY > 300 && lowY < bk.top - 6) {
          final box = find
              .byWidgetPredicate((w) =>
                  w is PetFoodIcon && w.food.name == want && w.size == 48)
              .evaluate();
          if (box.isNotEmpty) {
            final b = box.first.renderObject! as RenderBox;
            final c = b.localToGlobal(b.size.center(Offset.zero));
            await tester.tapAt(Offset(c.dx, bk.top - 60));
            moves++;
          }
        }
      }
      await tester.pump(const Duration(milliseconds: 16));
      if (i % 40 == 0) {
        final prefs = await SharedPreferences.getInstance();
        final v = prefs.getInt('pet_best_catch') ?? 0;
        if (v > catches) catches = v;
      }
      if (i == 700) await shot('c2_mid', frames: 2);
    }
    // ignore: avoid_print
    print('moves issued: $moves');
    for (var k = 0; k < 50; k++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await settle(8);
    for (final e in find.byType(Text).evaluate()) {
      final t = (e.widget as Text).data ?? '';
      if (t.startsWith('لقطت ')) {
        // ignore: avoid_print
        print('COUNTS $t');
      }
    }
    await shot('c3_result');
    // ignore: avoid_print
    print('best after round: ${PetBestService.best('catch')}');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
