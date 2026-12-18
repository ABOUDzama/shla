import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/games/offline/coup_game.dart';
import 'package:shella/games/offline/quiz_game.dart';
import 'package:shella/games/offline/seega_game.dart';
import 'package:shella/games/offline/wink_murder_game.dart';
import 'package:shella/games/offline/emoji_guess_game.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/theme/app_themes.dart';

/// لقطات التقرير: القائمة الرئيسية (١٠ ألعاب+) وإنترو لعبتين.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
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
    for (final f
        in Directory('assets/fonts').listSync().whereType<File>().where(
          (f) => f.path.split('/').last.startsWith('Tajawal-'),
        )) {
      final bytes = await f.readAsBytes();
      final loader = FontLoader('Tajawal')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    final icons = await File(
      Platform.environment['HOME']! +
          '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons)));
    await iconLoader.load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    final emojiLoader = FontLoader('Noto Color Emoji')
      ..addFont(Future.value(ByteData.sublistView(emoji)));
    await emojiLoader.load();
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
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
  });

  Future<void> settle(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> warm(WidgetTester tester) async {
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
  }

  Future<void> capture(WidgetTester tester, String name, double ratio) async {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 500)),
    );
    await settle(tester, 2);
    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await tester.runAsync(
      () => boundary.toImage(pixelRatio: ratio),
    );
    final data = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.png),
    );
    final bytes = data!.buffer.asUint8List();
    File('test/goldens/report_$name.png').writeAsBytesSync(bytes);
    expect(bytes.length, greaterThan(8000));
  }

  Future<void> pumpScene(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(412, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await warm(tester);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(key: boundaryKey, child: child),
        ),
      ),
    );
    await settle(tester, 8);
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(Scaffold).first);
      for (final asset in const [
        'assets/icon.png',
        'assets/avatars_2d/group.jpg',
      ]) {
        try {
          await precacheImage(AssetImage(asset), ctx);
        } catch (_) {}
      }
    });
    await settle(tester, 4);
  }

  testWidgets('home list — tall render (١٠+ ألعاب)', (tester) async {
    await pumpScene(tester, const HomeScreen(), size: const Size(412, 2900));
    await capture(tester, 'home_tall', 2.0);
  });

  testWidgets('home list — phone screen', (tester) async {
    await pumpScene(tester, const HomeScreen());
    await capture(tester, 'home_phone', 2.0);
  });

  testWidgets('home list — ثيم فانكي', (tester) async {
    ThemeService.current.value = themeById('funky');
    addTearDown(() => ThemeService.current.value = kThemeCream);
    await pumpScene(tester, const HomeScreen(), size: const Size(412, 2900));
    await capture(tester, 'home_funky', 2.0);
  });

  testWidgets('home list — ثيم ورق (تكت)', (tester) async {
    ThemeService.current.value = themeById('paper');
    addTearDown(() => ThemeService.current.value = kThemeCream);
    await pumpScene(tester, const HomeScreen(), size: const Size(412, 2900));
    await capture(tester, 'home_paper', 2.0);
  });

  testWidgets('intro جديد — السيجة (لوحية)', (tester) async {
    await pumpScene(tester, const SeegaGame());
    await capture(tester, 'intro2_seega', 2.0);
  });

  testWidgets('intro جديد — الأسئلة (أسئلة)', (tester) async {
    await pumpScene(tester, const QuizGame());
    await capture(tester, 'intro2_quiz', 2.0);
  });

  testWidgets('intro جديد — الغمّاز (موبايل واحد)', (tester) async {
    await pumpScene(tester, const WinkMurderGame());
    await capture(tester, 'intro2_wink', 2.0);
  });

  testWidgets('intro — كوب', (tester) async {
    await pumpScene(tester, const CoupGame());
    await capture(tester, 'intro_coup', 2.0);
  });

  testWidgets('intro — إيموجي إيه', (tester) async {
    await pumpScene(tester, const EmojiGuessGame());
    await capture(tester, 'intro_emoji', 2.0);
  });
}
