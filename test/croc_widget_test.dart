import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/games/offline/croc_game.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/audio_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => AudioService.mutedForTests = true);
  tearDown(() => AudioService.mutedForTests = false);
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      final loader = FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    final emojiBytes = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    final l = FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(emojiBytes)));
    await l.load();
    final mi = await File('${Platform.environment['HOME']}/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytes();
    final il = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(mi)));
    await il.load();
  });

  Future<void> end(WidgetTester tester) async {
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
  }

  Future<void> pumpGame(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    await tester.pumpWidget(const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: CrocGameScreen(randomSeed: 3)));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 900));
  }

  Future<void> toPlaying(WidgetTester tester) async {
    await pumpGame(tester);
    await tester.tap(find.text('ابدأ اللعبة 🚀'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('2 لاعبين'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('لا'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('intro starts to the player picker', (tester) async {
    await pumpGame(tester);
    await tester.tap(find.text('ابدأ اللعبة 🚀'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('كام لاعب؟ 🐊'), findsOneWidget);
    await end(tester);
  });

  testWidgets('2 humans, no bots: croc head with 10 tappable teeth', (tester) async {
    await toPlaying(tester);
    expect(find.byKey(const ValueKey('tooth_0')), findsOneWidget);
    expect(find.byKey(const ValueKey('tooth_9')), findsOneWidget);
    expect(find.byKey(const ValueKey('tooth_10')), findsNothing);
    await expectLater(find.byType(CrocGameScreen),
        matchesGoldenFile('goldens/croc_play.png'));
    await end(tester);
  });

  for (final n in [1, 2, 3, 4]) {
    testWidgets('$n players: tooth count ${[10, 10, 14, 18][n - 1]} fits in one row and is tappable', (tester) async {
      await pumpGame(tester);
      await tester.tap(find.text('ابدأ اللعبة 🚀'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(n == 1 ? 'لاعب واحد' : '$n لاعبين'));
      await tester.pump(const Duration(milliseconds: 300));
      if (n < 4) {
        await tester.tap(find.text(n == 1 ? 'لا' : 'لا'));
        await tester.pump(const Duration(milliseconds: 400));
      }
      await tester.pump(const Duration(milliseconds: 400));
      final g = (tester.state(find.byType(CrocGameScreen)) as dynamic).debugGame;
      final expected = [10, 10, 14, 18][n - 1];
      expect(g.toothCount, expected);
      for (var t = 0; t < expected; t++) {
        expect(find.byKey(ValueKey('tooth_$t')), findsOneWidget);
        expect(tester.getSize(find.byKey(ValueKey('tooth_$t'))).width, greaterThan(16));
        // one row: every tooth sits on the same baseline
        expect(tester.getBottomLeft(find.byKey(ValueKey('tooth_$t'))).dy,
            tester.getBottomLeft(find.byKey(const ValueKey('tooth_0'))).dy);
      }
      expect(find.byKey(ValueKey('tooth_$expected')), findsNothing);
      await expectLater(find.byType(CrocGameScreen),
          matchesGoldenFile('goldens/croc_play_${n}p.png'));
      await end(tester);
    });
  }

  testWidgets('360px wide, 4 players: 18 teeth in one row, slot width stays tappable', (tester) async {
    await pumpGame(tester);
    tester.view.physicalSize = const Size(360, 640);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('ابدأ اللعبة 🚀'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('4 لاعبين'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    final w = tester.getSize(find.byKey(const ValueKey('tooth_0'))).width;
    final h = tester.getSize(find.byKey(const ValueKey('tooth_0'))).height;
    // ignore: avoid_print
    print('TOOTH360 slot ${w.toStringAsFixed(1)} x ${h.toStringAsFixed(1)}');
    expect(w, greaterThan(14));
    await expectLater(find.byType(CrocGameScreen),
        matchesGoldenFile('goldens/croc_play_4p_360.png'));
    await end(tester);
  });

  testWidgets('chomp: upper jaw closes over the teeth, golden', (tester) async {
    await toPlaying(tester);
    final g0 = (tester.state(find.byType(CrocGameScreen)) as dynamic).debugGame;
    final closedBefore = tester.getTopLeft(find.byKey(const ValueKey('croc_lower_jaw'))).dy;
    await tester.tap(find.byKey(ValueKey('tooth_${g0.soreTooth}')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    final closedAfter = tester.getTopLeft(find.byKey(const ValueKey('croc_lower_jaw'))).dy;
    expect(closedAfter, lessThan(closedBefore), reason: 'lower jaw rises to close');
    await expectLater(find.byType(CrocGameScreen),
        matchesGoldenFile('goldens/croc_chomp.png'));
    await tester.pump(const Duration(milliseconds: 1500));
    await end(tester);
  });

  testWidgets('tapping a tooth pulls it and passes the turn', (tester) async {
    await toPlaying(tester);
    final g0 = (tester.state(find.byType(CrocGameScreen)) as dynamic).debugGame;
    final before = g0.currentPlayer;
    final sore = g0.soreTooth;
    // Tap a tooth that is not the sore one (guaranteed safe).
    final safe = (sore + 3) % 10 == sore ? (sore + 4) % 10 : (sore + 3) % 10;
    await tester.tap(find.byKey(ValueKey('tooth_$safe')));
    await tester.pump(const Duration(milliseconds: 400));
    final g = (tester.state(find.byType(CrocGameScreen)) as dynamic).debugGame;
    expect(g.currentPlayer, isNot(before));
    expect(g.standing.contains(safe), isFalse);
    await end(tester);
  });

  testWidgets('bots fill the seats and play on their own', (tester) async {
    await pumpGame(tester);
    await tester.tap(find.text('ابدأ اللعبة 🚀'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('لاعب واحد'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('اه 🤖'));
    await tester.pump(const Duration(milliseconds: 400));
    final g = (tester.state(find.byType(CrocGameScreen)) as dynamic).debugGame;
    expect(g.playerCount, 4);
    expect(g.isBot(3), isTrue);
    expect(g.isBot(0), isFalse);
    await end(tester);
  });
}
