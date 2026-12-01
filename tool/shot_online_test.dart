import 'package:shella/games/online/gobblet_game_online.dart';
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

  Future<void> shoot(WidgetTester tester, Widget w, String name) async {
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
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 120));
    final b = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await tester.runAsync(() => b.toImage(pixelRatio: 2.0));
    final data = await tester.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
    File('/downloads/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  }

  testWidgets('odd lobby', (tester) async {
    await shoot(tester, const OddOneOutOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_odd_host');
  });

  testWidgets('wc lobby', (tester) async {
    await shoot(tester, const WordChainGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_wc_host');
  });

  testWidgets('balance lobby', (tester) async {
    await shoot(tester, const BalanceGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_balance_host');
  });

  testWidgets('charades lobby', (tester) async {
    await shoot(tester, const CharadesGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_charades_host');
  });

  testWidgets('emoji lobby', (tester) async {
    await shoot(tester, const EmojiGuessGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_emoji_host');
  });

  testWidgets('ml lobby', (tester) async {
    await shoot(tester, const MostLikelyGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_ml_host');
  });

  testWidgets('od lobby', (tester) async {
    await shoot(tester, const OppositeDayOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_od_host');
  });

  testWidgets('tod lobby', (tester) async {
    await shoot(tester, const TruthOrDareGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_tod_host');
  });

  testWidgets('fs lobby', (tester) async {
    await shoot(tester, const FiveSecondsGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_fs_host');
  });

  testWidgets('mem lobby', (tester) async {
    await shoot(tester, const MemoryGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_mem_host');
  });

  testWidgets('tab lobby', (tester) async {
    await shoot(tester, const TabooGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_tab_host');
  });

  testWidgets('qz lobby', (tester) async {
    await shoot(tester, const QuizGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_qz_host');
  });

  testWidgets('rq lobby', (tester) async {
    await shoot(tester, const ReverseQuizOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_rq_host');
  });

  testWidgets('rc lobby', (tester) async {
    await shoot(tester, const RankingChallengeGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_rc_host');
  });

  testWidgets('bc lobby', (tester) async {
    await shoot(tester, const BusCompleteGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_bc_host');
  });

  testWidgets('ttb lobby', (tester) async {
    await shoot(tester, const TickTockBoomOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_ttb_host');
  });

  testWidgets('wai lobby', (tester) async {
    await shoot(tester, const WhoAmIGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_wai_host');
  });

  testWidgets('gb lobby', (tester) async {
    await shoot(tester, const GobbletGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_gb_host');
  });

  testWidgets('mt lobby', (tester) async {
    await shoot(tester, const MultiTouchScreenOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_mt_host');
  });

  testWidgets('pic lobby', (tester) async {
    await shoot(tester, const PictionaryGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_pic_host');
  });

  testWidgets('sg lobby', (tester) async {
    await shoot(tester, const SeegaGameOnline(isHost: true, roomCode: '1234', playerName: 'هوست'), 'ol_sg_host');
  });
}
