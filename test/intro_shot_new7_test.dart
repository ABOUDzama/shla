import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/games/offline/film_charades_game.dart';
import 'package:shella/games/offline/guess_number_game.dart';
import 'package:shella/games/offline/missing_letter_game.dart';
import 'package:shella/games/offline/number_order_game.dart';
import 'package:shella/games/offline/quick_math_game.dart';
import 'package:shella/games/offline/quick_truth_game.dart';
import 'package:shella/games/offline/rock_paper_scissors_game.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/widgets/game_intro_widget.dart';

/// لقطات «من جوه اللعب» لسبع ألعاب كانت لسه من غير لقطة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  setUpAll(() async {
    AudioService.mutedForTests = true;
    PetSfx.mutedForTests = true;
    kIntroAutoStart = true;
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
    tester.view.physicalSize = const Size(390, 900);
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

  testWidgets('rock paper scissors', (tester) async {
    await shoot(tester, const RockPaperScissorsGame(), '/tmp/n7_rps.png',
        drive: (t) async {
      await pickPlayers(t);
      await tapIf(t, find.text('حجر'));
      await settle(t, 6);
      await tapIf(t, find.text('حجر'));
      await settle(t, 6);
    });
  });

  testWidgets('guess number', (tester) async {
    await shoot(tester, const GuessNumberGame(), '/tmp/n7_guess.png',
        drive: (t) async {
      await pickPlayers(t);
      await t.tap(find.byType(TextField).first);
      await settle(t, 2);
      await t.enterText(find.byType(TextField).first, '42');
      await settle(t, 2);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await settle(t, 4);
    });
  });

  testWidgets('quick math', (tester) async {
    await shoot(tester, const QuickMathGame(), '/tmp/n7_math.png',
        drive: (t) async {
      await pickPlayers(t);
    });
  });

  testWidgets('quick truth', (tester) async {
    await shoot(tester, const QuickTruthGame(), '/tmp/n7_truth.png',
        drive: (t) async {
      await pickPlayers(t);
    });
  });

  testWidgets('number order', (tester) async {
    await shoot(tester, const NumberOrderGame(), '/tmp/n7_order.png',
        drive: (t) async {
      await pickPlayers(t);
    });
  });

  testWidgets('missing letter', (tester) async {
    await shoot(tester, const MissingLetterGame(), '/tmp/n7_letter.png',
        drive: (t) async {
      await pickPlayers(t);
    });
  });

  testWidgets('film charades', (tester) async {
    await shoot(tester, const FilmCharadesGame(), '/tmp/n7_film.png',
        drive: (t) async {
      final chip = find.textContaining('أفلام مصرية');
      await t.ensureVisible(chip.first);
      await settle(t, 2);
      await t.tapAt(t.getCenter(chip.first));
      await settle(t, 4);
      final go = find.text('اختار شلتك وابدأ!');
      await t.ensureVisible(go.first);
      await settle(t, 2);
      await t.tapAt(t.getCenter(go.first));
      await settle(t, 6);
      t.takeException();
      await pickPlayers(t);
      await settle(t, 4);
      await tapIf(t, find.textContaining('ابدأ'));
    });
  });
}
