import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/games/offline/quiz_game.dart';
import 'package:shella/games/offline/seega_game.dart';
import 'package:shella/games/offline/wink_murder_game.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/settings_service.dart';

/// يعيد تصوير لقطة «من جوه اللعب» لثلاث ألعاب في لحظة فيها عناصر حقيقية
/// (لوحة/سؤال مفتوح/شاشة دور) بدل ديالوج أو شاشة سادة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  setUpAll(() async {
    AudioService.mutedForTests = true;
    PetSfx.mutedForTests = true;
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    // لاعبين مسجّلين عشان شاشة اختيار الشلة تعرض أسماء تتضغط.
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
    for (final f
        in Directory('assets/fonts').listSync().whereType<File>().where(
          (f) => f.path.split('/').last.startsWith('Tajawal-'),
        )) {
      final b = await f.readAsBytes();
      await (FontLoader(
        'Tajawal',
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

  Future<void> shoot(
    WidgetTester tester,
    Widget game,
    String out, {
    Future<void> Function(WidgetTester)? drive,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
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
    // الحدود فوق MaterialApp عشان تفضل موجودة بعد التنقل بين الشاشات.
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
    if (drive != null) {
      await drive(tester);
      tester.takeException();
      await settle(tester, 4);
      await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
      await settle(tester, 2);
    }
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await tester.runAsync(() => boundary.toImage(pixelRatio: 1.0));
    final data = await tester.runAsync(
      () => img!.toByteData(format: ui.ImageByteFormat.png),
    );
    File(out).writeAsBytesSync(data!.buffer.asUint8List());
    expect(File(out).lengthSync(), greaterThan(10000));
  }

  Future<void> pickPlayers(WidgetTester tester) async {
    for (final n in ['أحمد', 'منى', 'كريم', 'سارة']) {
      await tapIf(tester, find.text(n));
    }
    await tapIf(tester, find.text('بدء اللعبة'));
    tester.takeException();
  }

  testWidgets('seega mid-play', (tester) async {
    await shoot(
      tester,
      const SeegaGame(),
      '/tmp/shot_seega.png',
      drive: (t) async {
        await tapIf(t, find.text('ابدأ اللعبة'));
        await pickPlayers(t);
        // حط ٣ حصوات على اللوحة عشان اللقطة تبقى فيها قطع حقيقية.
        final size = t.view.physicalSize / t.view.devicePixelRatio;
        for (final p in [
          Offset(size.width * 0.26, size.height * 0.635),
          Offset(size.width * 0.74, size.height * 0.635),
          Offset(size.width * 0.5, size.height * 0.50),
        ]) {
          await t.tapAt(p);
          await settle(t, 2);
          t.takeException();
        }
      },
    );
  });

  testWidgets('wink mid-play', (tester) async {
    await shoot(
      tester,
      const WinkMurderGame(),
      '/tmp/shot_wink.png',
      drive: (t) async {
        await tapIf(t, find.text('ابدأ اللعبة'));
        await pickPlayers(t);
        await tapIf(t, find.textContaining('يلا نبدأ'));
        await tapIf(t, find.textContaining('شوف دورك'));
        await tapIf(t, find.textContaining('أنا'));
      },
    );
  });

  testWidgets('quiz question', (tester) async {
    await shoot(
      tester,
      const QuizGame(),
      '/tmp/shot_quiz.png',
      drive: (t) async {
        await tapIf(t, find.text('ابدأ اللعبة'));
        await tapIf(t, find.text('ثقافة عامة'));
        await tapIf(t, find.text('اختار الشلة وابدأ >'));
        await pickPlayers(t);
        await tapIf(t, find.textContaining('انقر لرؤية الإجابة'));
      },
    );
  });
}
