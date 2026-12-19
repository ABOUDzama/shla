import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/games/offline/air_hockey_game.dart';
import 'package:shella/games/offline/backgammon_game.dart';
import 'package:shella/games/offline/balance_game.dart';
import 'package:shella/games/offline/code_names_game.dart';
import 'package:shella/games/offline/codenames_game.dart';
import 'package:shella/games/offline/coup_game.dart';
import 'package:shella/games/offline/domino_game.dart';
import 'package:shella/games/offline/five_seconds_game.dart';
import 'package:shella/games/offline/seega_game.dart';
import 'package:shella/games/offline/soccer_game.dart';
import 'package:shella/games/offline/word_match_game.dart';
import 'package:shella/games/offline/word_story_game.dart';
import 'package:shella/games/offline/wink_murder_game.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/settings_service.dart';

/// مسح مراحل اللعب لاختيار أفضل لقطة إنترو: بيصوّر شاشة بعد كل خطوة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  setUpAll(() async {
    AudioService.mutedForTests = true;
    PetSfx.mutedForTests = true;
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'sound_enabled': false});
    await SettingsService.init();
    await SettingsService.savePlayersProfiles([
      {'name': 'أحمد', 'avatar': ''},
      {'name': 'منى', 'avatar': ''},
      {'name': 'كريم', 'avatar': ''},
      {'name': 'سارة', 'avatar': ''},
      {'name': 'عمر', 'avatar': ''},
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
      await (FontLoader('Cairo')
            ..addFont(Future.value(ByteData.sublistView(b))))
          .load();
    }
    for (final n in ['Bold', 'ExtraBold']) {
      final b = await File('assets/fonts/Tajawal-$n.ttf').readAsBytes();
      await (FontLoader('Tajawal')
            ..addFont(Future.value(ByteData.sublistView(b))))
          .load();
    }
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emoji))))
        .load();
    final icons = await File(
      Platform.environment['HOME']! +
          '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons))))
        .load();
  });

  Future<void> settle(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> snap(WidgetTester t, String out) async {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 250)));
    await settle(t, 2);
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await t.runAsync(() => b.toImage(pixelRatio: 1.0));
    final data = await t.runAsync(
      () => img!.toByteData(format: ui.ImageByteFormat.png),
    );
    File(out).writeAsBytesSync(data!.buffer.asUint8List());
    t.takeException();
  }

  Future<void> tapIf(WidgetTester t, Finder f) async {
    if (f.evaluate().isEmpty) return;
    await t.tap(f.first, warnIfMissed: false);
    await settle(t, 3);
    t.takeException();
  }

  Future<void> boot(WidgetTester t, Widget game) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
          home: Directionality(textDirection: TextDirection.rtl, child: game),
        ),
      ),
    );
    await settle(t, 6);
    await t.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await settle(t, 3);
  }

  testWidgets('wink stages', (t) async {
    await boot(t, const WinkMurderGame());
    await tapIf(t, find.text('ابدأ اللعبة'));
    for (final n in ['أحمد', 'منى', 'كريم', 'سارة']) {
      await tapIf(t, find.text(n));
    }
    await tapIf(t, find.text('بدء اللعبة'));
    for (var i = 0; i < 10; i++) {
      await snap(t, '/tmp/stage_wink_$i.png');
      await tapIf(t, find.textContaining('تمام'));
      await tapIf(t, find.textContaining('عديها'));
      await tapIf(t, find.textContaining('فهمت'));
      await tapIf(t, find.textContaining('يلا نبدأ'));
      await tapIf(t, find.textContaining('التالي'));
      await tapIf(t, find.textContaining('ابدأ'));
    }
  });

  testWidgets('seega stages', (t) async {
    await boot(t, const SeegaGame());
    await tapIf(t, find.text('ابدأ اللعبة'));
    for (final n in ['أحمد', 'منى', 'كريم', 'سارة']) {
      await tapIf(t, find.text(n));
    }
    await tapIf(t, find.text('بدء اللعبة'));
    final size = t.view.physicalSize / t.view.devicePixelRatio;
    final cells = [
      Offset(size.width * 0.26, size.height * 0.50),
      Offset(size.width * 0.50, size.height * 0.50),
      Offset(size.width * 0.74, size.height * 0.50),
      Offset(size.width * 0.26, size.height * 0.63),
      Offset(size.width * 0.50, size.height * 0.63),
    ];
    for (var i = 0; i < cells.length; i++) {
      await t.tapAt(cells[i]);
      await settle(t, 2);
      t.takeException();
      await snap(t, '/tmp/stage_seega_$i.png');
    }
  });

  Future<void> probe(WidgetTester t, Widget game, String tag) async {
    await boot(t, game);
    await tapIf(t, find.text('ابدأ اللعبة'));
    for (final n in ['أحمد', 'منى', 'كريم', 'سارة']) {
      await tapIf(t, find.text(n));
    }
    await tapIf(t, find.text('بدء اللعبة'));
    await tapIf(t, find.textContaining('اختار'));
    await tapIf(t, find.textContaining('يلا'));
    await snap(t, '/tmp/px_${tag}_0.png');
    final size = t.view.physicalSize / t.view.devicePixelRatio;
    for (var i = 1; i <= 5; i++) {
      await t.tapAt(Offset(size.width * 0.5, size.height * 0.62));
      await settle(t, 3);
      t.takeException();
      await t.tapAt(Offset(size.width * 0.3, size.height * 0.45));
      await settle(t, 3);
      t.takeException();
      await snap(t, '/tmp/px_${tag}_$i.png');
    }
  }

  testWidgets('probe code names', (t) async {
    await probe(t, const CodeNamesGame(), 'code');
  });

  testWidgets('probe word story', (t) async {
    await boot(t, const WordStoryGame());
    await tapIf(t, find.text('ابدأ اللعبة'));
    for (final n in ['أحمد', 'منى']) {
      await tapIf(t, find.text(n));
    }
    await tapIf(t, find.text('بدء اللعبة'));
    for (final w in [
      'بيت',
      'صغير',
      'على',
      'طرف',
      'الشارع',
      'كان',
      'فيه',
      'قطة',
    ]) {
      final f = find.byType(TextField);
      if (f.evaluate().isEmpty) break;
      await t.enterText(f.first, w);
      await settle(t, 2);
      await tapIf(t, find.textContaining('ضيف الكلمة'));
      await snap(t, '/tmp/px_storyw_${w.hashCode}.png');
    }
  });

  testWidgets('probe word match', (t) async {
    await probe(t, const WordMatchGame(), 'match');
  });

  testWidgets('probe soccer', (t) async {
    await probe(t, const SoccerGame(), 'soccer');
  });

  Future<void> introShot(WidgetTester t, Widget game, String tag) async {
    await boot(t, game);
    await snap(t, '/tmp/int_${tag}.png');
  }

  testWidgets('intro render — الأربعة', (t) async {
    await introShot(t, const CodeNamesGame(), 'code');
    await introShot(t, const WordStoryGame(), 'story');
    await introShot(t, const WordMatchGame(), 'match');
    await introShot(t, const SoccerGame(), 'soccer');
  });

  testWidgets('intro render — عيّنة واسعة', (t) async {
    await introShot(t, const CoupGame(), 'coup');
    await introShot(t, const DominoGame(), 'domino');
    await introShot(t, const BackgammonGame(), 'backgammon');
    await introShot(t, const AirHockeyGame(), 'hockey');
    await introShot(t, const BalanceGame(), 'balance');
    await introShot(t, const CodenamesGame(), 'codenames');
    await introShot(t, const FiveSecondsGame(), 'five');
  });
}
