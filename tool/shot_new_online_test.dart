import 'package:shella/games/online/ai_real_online.dart';
import 'package:shella/games/online/pair_quiz_online.dart';
import 'package:shella/games/online/fake_artist_online.dart';
import 'package:shella/games/online/blocade_online.dart';
import 'package:shella/games/online/ludo_online.dart';
import 'package:shella/games/online/love_letter_online.dart';
import 'package:shella/games/online/reactor_quiz_online.dart';
import 'package:shella/games/online/three_rounds_online.dart';
import 'package:shella/games/online/wink_murder_online.dart';
import 'package:shella/games/online/ghost_word_online.dart';
import 'package:shella/games/online/multi_touch_screen_online.dart';
import 'package:shella/games/online/pictionary_game_online.dart';
import 'package:shella/games/online/seega_game_online.dart';
import 'package:shella/games/online/bus_complete_game_online.dart';
import 'package:shella/games/online/tick_tock_boom_online.dart';
import 'package:shella/games/online/who_am_i_game_online.dart';
import 'package:shella/games/online/quiz_game_online.dart';
import 'package:shella/games/online/reverse_quiz_online.dart';
import 'package:shella/games/online/ranking_challenge_game_online.dart';
import 'package:shella/games/online/five_seconds_game_online.dart';
import 'package:shella/games/online/memory_game_online.dart';
import 'package:shella/games/online/taboo_game_online.dart';
import 'package:shella/games/online/most_likely_game_online.dart';
import 'package:shella/games/online/opposite_day_online.dart';
import 'package:shella/games/online/truth_or_dare_game_online.dart';
import 'package:shella/games/online/balance_game_online.dart';
import 'package:shella/games/online/charades_game_online.dart';
import 'package:shella/games/online/emoji_guess_game_online.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/first_letter_game_online.dart';
import 'package:shella/games/online/truth_or_lie_game_online.dart';
import 'package:shella/games/online/odd_one_out_online.dart';
import 'package:shella/games/online/word_chain_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/theme/funky_theme.dart';
import 'package:shella/services/settings_service.dart';

/// Screenshots of converted online screens (lobby state) for eyeballing.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  setUp(() => AudioService.mutedForTests = true);

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final icons = await File(Platform.environment['HOME']! +
            '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
    final emoji = await File('test/fonts_NotoEmoji_mono.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(emoji)))).load();
  });

  Future<void> shoot(WidgetTester tester, Widget w, String name,
      {Future<void> Function(WidgetTester)? after}) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo').copyWith(
        textTheme: ThemeData(fontFamily: 'Cairo').textTheme.apply(fontFamilyFallback: const ['Noto Color Emoji'])),
      builder: (context, child) => DefaultTextStyle(
        style: DefaultTextStyle.of(context)
            .style
            .copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
        child: child!,
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(key: boundaryKey, child: w),
      ),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    if (after != null) {
      await after(tester);
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 120));
    final b = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await tester.runAsync(() => b.toImage(pixelRatio: 2.0));
    final data = await tester.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
    File('/downloads/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  }

  testWidgets('ai_real lobby', (tester) async {
    await shoot(tester, const AiRealOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_ai_real_host');
  });

  testWidgets('pair lobby', (tester) async {
    await shoot(tester, const PairQuizOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_pair_host');
  });

  testWidgets('pair asking', (tester) async {
    await shoot(
        tester,
        const PairQuizOnline(
            isHost: true,
            roomCode: '1234',
            playerName: 'هوست',
            roomPlayers: [
              {'id': 'h', 'name': 'هوست', 'isHost': true},
              {'id': 'g1', 'name': 'كريم'},
              {'id': 'g2', 'name': 'سارة'},
            ]),
        'ol_pair_asking',
        after: (t) async {
          await t.tap(find.text('ابدأ اللعبة'));
        });
  });

  testWidgets('wink lobby', (tester) async {
    await shoot(tester, const WinkMurderOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_wink_host');
  });

  testWidgets('wink role', (tester) async {
    await shoot(
        tester,
        const WinkMurderOnline(
            isHost: true,
            roomCode: '1234',
            playerName: 'هوست',
            roomPlayers: [
              {'id': 'h', 'name': 'هوست', 'isHost': true},
              {'id': 'g1', 'name': 'كريم'},
              {'id': 'g2', 'name': 'سارة'},
              {'id': 'g3', 'name': 'منة'},
            ]),
        'ol_wink_role',
        after: (t) async {
          await t.tap(find.text('ابدأ اللعبة'));
        });
  });

  testWidgets('three rounds lobby', (tester) async {
    await shoot(tester, const ThreeRoundsOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_three_host');
  });

  testWidgets('three rounds play', (tester) async {
    await shoot(
        tester,
        const ThreeRoundsOnline(
            isHost: true,
            roomCode: '1234',
            playerName: 'هوست',
            roomPlayers: [
              {'id': 'h', 'name': 'هوست', 'isHost': true},
              {'id': 'g1', 'name': 'كريم'},
              {'id': 'g2', 'name': 'سارة'},
              {'id': 'g3', 'name': 'منة'},
            ]),
        'ol_three_play',
        after: (t) async {
          await t.tap(find.text('ابدأ اللعبة'));
        });
  });

  testWidgets('three rounds clock 9', (tester) async {
    await shoot(
        tester,
        const ThreeRoundsOnline(
            isHost: true,
            roomCode: '1234',
            playerName: 'هوست',
            roomPlayers: [
              {'id': 'h', 'name': 'هوست', 'isHost': true},
              {'id': 'g1', 'name': 'كريم'},
              {'id': 'g2', 'name': 'سارة'},
              {'id': 'g3', 'name': 'منة'},
            ]),
        'ol_three_clock9',
        after: (t) async {
          await t.tap(find.text('ابدأ اللعبة'));
          await t.pump(const Duration(seconds: 21));
        });
  });

  testWidgets('fake artist lobby', (tester) async {
    await shoot(tester, const FakeArtistOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_fake_host');
  });

  testWidgets('fake artist draw', (tester) async {
    await shoot(
        tester,
        const FakeArtistOnline(
            isHost: true,
            roomCode: '1234',
            playerName: 'هوست',
            roomPlayers: [
              {'id': 'h', 'name': 'هوست', 'isHost': true},
              {'id': 'g1', 'name': 'كريم'},
              {'id': 'g2', 'name': 'سارة'},
            ]),
        'ol_fake_draw',
        after: (t) async {
          await t.tap(find.text('ابدأ اللعبة'));
          await t.pump(const Duration(milliseconds: 200));
          await t.tap(find.byType(FunkyButton).first);
        });
  });

  testWidgets('reactor quiz play', (tester) async {
    await shoot(
        tester,
        const ReactorQuizOnline(
            isHost: true,
            roomCode: '1234',
            playerName: 'هوست',
            roomPlayers: [
              {'id': 'h', 'name': 'هوست', 'isHost': true},
              {'id': 'g1', 'name': 'كريم'},
            ]),
        'ol_reactor_play',
        after: (t) async {
          await t.tap(find.text('ابدأ اللعبة'));
        });
  });

  testWidgets('love letter play', (tester) async {
    await shoot(
        tester,
        const LoveLetterOnline(
            isHost: true,
            roomCode: '1234',
            playerName: 'هوست',
            roomPlayers: [
              {'id': 'h', 'name': 'هوست', 'isHost': true},
              {'id': 'g1', 'name': 'كريم'},
              {'id': 'g2', 'name': 'سارة'},
            ]),
        'ol_love_play',
        after: (t) async {
          await t.tap(find.text('ابدأ اللعبة'));
        });
  });

  testWidgets('blocade play', (tester) async {
    await shoot(
        tester,
        const BlocadeOnline(
            isHost: true,
            roomCode: '1234',
            playerName: 'هوست',
            roomPlayers: [
              {'id': 'h', 'name': 'هوست', 'isHost': true},
              {'id': 'g1', 'name': 'كريم'},
            ]),
        'ol_blocade_play',
        after: (t) async {
          await t.tap(find.text('ابدأ اللعبة'));
        });
  });

  testWidgets('ludo play', (tester) async {
    await shoot(
        tester,
        const LudoOnline(
            isHost: true,
            roomCode: '1234',
            playerName: 'هوست',
            roomPlayers: [
              {'id': 'h', 'name': 'هوست', 'isHost': true},
              {'id': 'g1', 'name': 'كريم'},
            ]),
        'ol_ludo_play',
        after: (t) async {
          await t.tap(find.text('ابدأ اللعبة'));
          await t.pump(const Duration(milliseconds: 300));
        });
  });

  testWidgets('ghost lobby', (tester) async {
    await shoot(tester, const GhostWordOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_ghost_host');
  });
}
