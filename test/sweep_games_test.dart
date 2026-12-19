import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/games/offline/ballshoot_game.dart';
import 'package:shella/games/offline/cash_dash_game.dart';
import 'package:shella/games/offline/flappy_game.dart';
import 'package:shella/games/offline/goal_rush_game.dart';
import 'package:shella/games/offline/micro_racers_game.dart';
import 'package:shella/games/offline/orbit_game.dart';
import 'package:shella/games/offline/vanishing_floor_game.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/game_registry.dart';
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/settings_service.dart';

/// لقطات «من جوه اللعب» لألعاب الأركيد اللي كانت لقطتها شاشة انتظار أو
/// شاشة نهاية («البوتات كسبوا»). اللقطة بتتصوّر بعد ما اللعب يشتغل ثانيتين،
/// فالعناصر بتبان وهي بتتحرك.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  setUpAll(() async {
    AudioService.mutedForTests = true;
    PetSfx.mutedForTests = true;
    PetSfx.mutedForTests = true;
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    await SettingsService.savePlayersProfiles([
      {'name': 'أحمد', 'avatar': ''},
      {'name': 'منى', 'avatar': ''},
      {'name': 'كريم', 'avatar': ''},
      {'name': 'سارة', 'avatar': ''},
    ]);
    for (final n in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black',
    ]) {
      final b = await File('assets/fonts/Cairo-$n.ttf').readAsBytes();
      await (FontLoader(
        'Cairo',
      )..addFont(Future.value(ByteData.sublistView(b)))).load();
    }
    for (final e in {'Bold': 700, 'ExtraBold': 800}.entries) {
      final b = await File('assets/fonts/Tajawal-${e.key}.ttf').readAsBytes();
      await (FontLoader(
        'Tajawal',
      )..addFont(Future.value(ByteData.sublistView(b)))).load();
    }
    // فونت التيست بيرسم كل حرف مربع فاضي؛ بنحمّل خط عربي مكانه عشان
    // النصوص اللي بتترسم بـTextPainter جوه الألعاب تطلع عربي زي الموبايل.
    for (final fam in <String>['FlutterTest', 'Roboto', 'Ahem']) {
      final b = await File('assets/fonts/Cairo-Regular.ttf').readAsBytes();
      await (FontLoader(
        fam,
      )..addFont(Future.value(ByteData.sublistView(b)))).load();
    }
    final icons = await File(
      Platform.environment['HOME']! +
          '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(Future.value(ByteData.sublistView(icons)))).load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader(
      'Noto Color Emoji',
    )..addFont(Future.value(ByteData.sublistView(emoji)))).load();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(ch),
        (call) async => null,
      );
    }
  });

  Future<void> settle(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> tapIf(WidgetTester tester, Finder f) async {
    if (f.evaluate().isEmpty) return;
    await tester.ensureVisible(f.first);
    await settle(tester, 2);
    await tester.tap(f.first, warnIfMissed: false);
    await settle(tester);
  }

  Future<String?> shoot(
    WidgetTester tester,
    Widget game,
    String out,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            for (final w in [
              FontWeight.w400,
              FontWeight.w600,
              FontWeight.w700,
              FontWeight.w900,
            ])
              Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
          ],
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await tester.pump();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
          home: Directionality(textDirection: TextDirection.rtl, child: game),
        ),
      ),
    );
    await settle(tester, 6);
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await settle(tester, 3);
    // ابدأ اللعب: أي زرار بدء ظاهر، وبعدها اختيار اللاعبين لو الشاشة طلبته.
    for (final label in [
      'ابدأ اللعبة',
      'ابدأ',
      'يلا نبدأ',
      'العب',
      'بدء اللعبة',
    ]) {
      await tapIf(tester, find.text(label));
      tester.takeException();
    }
    // شاشة عدد اللاعبين: لاعب واحد أو اتنين، وبعدها زرار البدء تاني.
    for (final label in ['لاعب واحد', 'لاعبين', 'لاعب ٢']) {
      await tapIf(tester, find.text(label));
      tester.takeException();
    }
    // ديالوج البوتات: «أه» تكمّل اللعب مع بوتات.
    for (final label in ['أه', 'تمام', 'لا']) {
      await tapIf(tester, find.text(label));
      tester.takeException();
      if (find.text('لا').evaluate().isEmpty &&
          find.text('أه').evaluate().isEmpty) {
        break;
      }
    }
    for (final n in ['أحمد', 'منى']) {
      await tapIf(tester, find.text(n));
    }
    for (final label in [
      'بدء اللعبة',
      'ابدأ اللعبة',
      'يلا نبدأ',
      'يلا',
      'ابدأ',
    ]) {
      await tapIf(tester, find.text(label));
      tester.takeException();
    }
    // شاشات «دور اللاعب» بتستنى دوسة على الشاشة كلها.
    final size0 = tester.view.physicalSize / tester.view.devicePixelRatio;
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(Offset(size0.width / 2, size0.height * 0.45));
      await settle(tester, 3);
      tester.takeException();
    }
    // ثانيتين لعب حقيقية: العناصر بتبان وهي بتتحرك.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      tester.takeException();
    }
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await settle(tester, 2);
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await tester.runAsync(() => boundary.toImage(pixelRatio: 1.0));
    final data = await tester.runAsync(
      () => img!.toByteData(format: ui.ImageByteFormat.png),
    );
    File(out).writeAsBytesSync(data!.buffer.asUint8List());
    return null;
  }

  testWidgets('sweep every game screen', (tester) async {
    addTearDown(tester.view.reset);
    final dir = Directory('/tmp/gamesweep');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    dir.createSync(recursive: true);
    final bad = <String>[];
    final from = int.tryParse(Platform.environment['SWEEP_FROM'] ?? '') ?? 0;
    final to = int.tryParse(Platform.environment['SWEEP_TO'] ?? '') ?? GameRegistry.games.length;
    final games = GameRegistry.games.sublist(from, to.clamp(from, GameRegistry.games.length));
    var i = from;
    for (final g in games) {
      final out = '/tmp/gamesweep/${i.toString().padLeft(3, '0')}.png';
      String? err;
      try {
        err = await shoot(tester, g.screen, out);
      } catch (e) {
        err = e.toString().split('\n').first;
      }
      tester.takeException();
      final has = File(out).existsSync();
      // ignore: avoid_print
      print('GAME ${i.toString().padLeft(3, '0')}|${g.title}|${has ? "ok" : "NOFILE"}|${err ?? ""}');
      if (!has || err != null) bad.add(g.title);
      i++;
    }
    // ignore: avoid_print
    print('BADCOUNT ${bad.length} :: ${bad.join(" / ")}');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
