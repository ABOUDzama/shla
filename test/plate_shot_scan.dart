import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/pet_games_screen.dart';
import 'package:shella/services/pet_house_service.dart';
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
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black',
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader(
        'Cairo',
      )..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)))).load();
    }
    for (final f in <String>['Tajawal-Bold.ttf', 'Tajawal-ExtraBold.ttf']) {
      final tb = await File('assets/fonts/$f').readAsBytes();
      await (FontLoader(
        'Tajawal',
      )..addFont(Future<ByteData>.value(ByteData.sublistView(tb)))).load();
    }
    final icons = await File(
      '${Platform.environment['HOME']}/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(Future<ByteData>.value(ByteData.sublistView(icons)))).load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader(
      'Noto Color Emoji',
    )..addFont(Future<ByteData>.value(ByteData.sublistView(emoji)))).load();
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
      messenger.setMockMethodCallHandler(
        MethodChannel(ch),
        (call) async => null,
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  testWidgets('plate game', (tester) async {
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
      await tester.runAsync(
        () => GoogleFonts.pendingFonts(<TextStyle>[
          flatCairo(fontWeight: FontWeight.w800),
          flatCairo(fontWeight: FontWeight.w900),
        ]),
      );
      await settle(4);
    }

    Future<void> shot(String name, {int frames = 2, bool fonts = true}) async {
      if (fonts) await resolveFonts();
      await settle(frames);
      final b =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final image = await tester.runAsync(
        () => layer.toImage(b.paintBounds, pixelRatio: 2.0),
      );
      final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.png),
      );
      File(
        '${outDir.path}/$name.png',
      ).writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT $name');
    }

    int scoreNow() {
      for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
        final String d = t.data ?? '';
        if (d.startsWith('الطبق الطاير')) {
          return int.tryParse(d.split('·').last.trim()) ?? 0;
        }
      }
      return 0;
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamilyFallback: const <String>['Noto Color Emoji'],
          ),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: PetGamesScreen(),
          ),
        ),
      ),
    );
    await settle(12);

    final entry = find.text('الطبق الطاير');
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
    await shot('p0_open');

    // بنحمّل صور الأكل في الكاش الأول، وإلا أول فريم يطلع فاضي في التست
    await tester.runAsync(() async {
      for (final PetFood f in PetFood.all) {
        final stream = AssetImage(f.image).resolve(ImageConfiguration.empty);
        final done = Completer<void>();
        late ImageStreamListener l;
        l = ImageStreamListener(
          (_, __) {
            if (!done.isCompleted) done.complete();
            stream.removeListener(l);
          },
          onError: (_, __) {
            if (!done.isCompleted) done.complete();
          },
        );
        stream.addListener(l);
        await done.future;
      }
    });

    final play = find.text('يلا نلعب');
    if (play.evaluate().isNotEmpty) {
      await tester.tap(play.first, warnIfMissed: false);
    }
    final plate = find.byKey(const ValueKey('plate'));
    final food = find.byType(PetFoodIcon);

    double foodY() {
      double y = -1;
      for (final Element e in food.evaluate()) {
        final double cy = tester
            .getRect(find.byElementPredicate((x) => x == e))
            .center
            .dy;
        if (cy > y) y = cy;
      }
      return y;
    }

    // نستنى أول أكل يبان جوّه الملعب
    for (var i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      if (food.evaluate().isNotEmpty && foodY() > 300) break;
    }
    // ignore: avoid_print
    print('P1 items=${food.evaluate().length} y=${foodY()}');
    for (final Element e in food.evaluate()) {
      // ignore: avoid_print
      print(
        'P1 rect ${tester.getRect(find.byElementPredicate((x) => x == e))}',
      );
    }
    await shot('p1_play', frames: 0, fonts: false);

    // نلاحق الأكل بالطبق، وبعدين نصوّر لحظة ما الأكل قرب من الطبق
    var near = false;
    for (var i = 0; i < 700; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      if (food.evaluate().isNotEmpty && plate.evaluate().isNotEmpty) {
        final double py = tester.getCenter(plate).dy;
        if (foodY() > py - 90) {
          near = true;
          break;
        }
      }
      if (food.evaluate().isEmpty || plate.evaluate().isEmpty) continue;
      final double px = tester.getCenter(plate).dx;
      double bestY = -1;
      double bestX = px;
      for (final Element e in food.evaluate()) {
        final Rect r = tester.getRect(find.byElementPredicate((x) => x == e));
        if (r.center.dy > bestY) {
          bestY = r.center.dy;
          bestX = r.center.dx;
        }
      }
      final double dx = bestX - px;
      if (dx.abs() > 3) {
        await tester.drag(plate, Offset(dx.clamp(-60.0, 60.0), 0));
      }
    }
    // ignore: avoid_print
    print('NEAR $near');
    await shot('p2_incoming', frames: 0, fonts: false);

    var caught = false;
    for (var i = 0; i < 700; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      if (scoreNow() > 0) {
        caught = true;
        break;
      }
      if (food.evaluate().isEmpty || plate.evaluate().isEmpty) continue;
      final double px = tester.getCenter(plate).dx;
      double bestY = -1;
      double bestX = px;
      for (final Element e in food.evaluate()) {
        final Rect r = tester.getRect(find.byElementPredicate((x) => x == e));
        if (r.center.dy > bestY) {
          bestY = r.center.dy;
          bestX = r.center.dx;
        }
      }
      final double dx = bestX - px;
      if (dx.abs() > 3) {
        await tester.drag(plate, Offset(dx.clamp(-60.0, 60.0), 0));
      }
    }
    // ignore: avoid_print
    print('CAUGHT $caught score=${scoreNow()}');
    await shot('p3_catch', frames: 0, fonts: false);

    // نسيب الأكل يقع عشان حالة الفوت
    for (var i = 0; i < 400; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      if (scoreNow() < 1) break;
    }
    await shot('p4_miss', frames: 0, fonts: false);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  });
}
