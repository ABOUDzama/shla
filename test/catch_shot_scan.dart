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

    var toastShot = 0;
    var moves = 0;
    var waits = 0;
    for (var i = 0; i < 2400; i++) {
      final want = wantName();
      final bk = basket();
      if (want != null && bk != null) {
        // كل الأكل اللي في الملعب: نوعه ومكانه على الشاشة.
        final items = <(String, Offset)>[];
        for (final e in find.byType(PetFoodIcon).evaluate()) {
          final icon = e.widget as PetFoodIcon;
          final box = e.renderObject! as RenderBox;
          items.add((
            icon.food.name,
            box.localToGlobal(box.size.center(Offset.zero)),
          ));
        }
        (String, Offset)? target;
        for (final it in items) {
          if (it.$1 != want) continue;
          if (target == null || it.$2.dy > target.$2.dy) target = it;
        }
        if (target != null) {
          final tx = target.$2.dx;
          // لو أكل غلط قريب من نفس المكان ونازل قريب من السلّة، بلاش نتحرك.
          final unsafe = items.any((it) =>
              it.$1 != want &&
              (it.$2.dx - tx).abs() < 34 &&
              it.$2.dy > bk.top - 70);
          if (unsafe) {
            // نستنى، بس نبعّد السلّة عن أي أكل غلط نازل عليها.
            waits++;
            final danger = items
                .where((it) => it.$1 != want && it.$2.dy > bk.top - 200)
                .toList();
            if (danger.isNotEmpty) {
              final fieldL = 360 * 0.19 + 26;
              final fieldR = 360 * 0.81 - 26;
              var bestX = bk.center.dx;
              var bestGap = -1.0;
              for (var k = 0; k <= 10; k++) {
                final cx = fieldL + (fieldR - fieldL) * k / 10;
                var gap = 1e9;
                for (final d in danger) {
                  final g = (d.$2.dx - cx).abs();
                  if (g < gap) gap = g;
                }
                if (gap > bestGap) {
                  bestGap = gap;
                  bestX = cx;
                }
              }
              if ((bestX - bk.center.dx).abs() > 6) {
                await tester.tapAt(Offset(bestX, bk.top - 60));
                moves++;
              }
            }
          } else {
            await tester.tapAt(Offset(tx, bk.top - 60));
            moves++;
          }
        }
      }
      await tester.pump(const Duration(milliseconds: 16));
      if (i == 700) await shot('c2_mid', frames: 2);
      if (toastShot == 0) {
        for (final e in find.byType(Text).evaluate()) {
          final t = (e.widget as Text).data ?? '';
          if (t.startsWith('غلط! المطلوب')) {
            toastShot = 1;
            // نوقف المطاردة شوية ونبعّد السلّة عن أي أكل، عشان التوست يفضل
            // على الشاشة لحد ما الصورة تتاخد.
            final bk2 = basket();
            if (bk2 != null) {
              final items2 = <Offset>[];
              for (final ic in find.byType(PetFoodIcon).evaluate()) {
                final box = ic.renderObject! as RenderBox;
                items2.add(box.localToGlobal(box.size.center(Offset.zero)));
              }
              final fieldL = 360 * 0.19 + 26;
              final fieldR = 360 * 0.81 - 26;
              var bestX = bk2.center.dx;
              var bestGap = -1.0;
              for (var k = 0; k <= 10; k++) {
                final cx = fieldL + (fieldR - fieldL) * k / 10;
                var gap = 1e9;
                for (final d in items2) {
                  final g = (d.dx - cx).abs();
                  if (g < gap) gap = g;
                }
                if (gap > bestGap) {
                  bestGap = gap;
                  bestX = cx;
                }
              }
              await tester.tapAt(Offset(bestX, bk2.top - 60));
            }
            for (var f = 0; f < 4; f++) {
              await tester.pump(const Duration(milliseconds: 16));
            }
            await shot('c_toast', frames: 1);
            break;
          }
        }
      }
    }
    // ignore: avoid_print
    print('moves issued: $moves waits: $waits');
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
