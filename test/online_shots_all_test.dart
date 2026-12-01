import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:shella/games/online/balance_game_online.dart';
import 'package:shella/games/online/bus_complete_game_online.dart';
import 'package:shella/games/online/charades_game_online.dart';
import 'package:shella/games/online/emoji_guess_game_online.dart';
import 'package:shella/games/online/first_letter_game_online.dart';
import 'package:shella/games/online/five_seconds_game_online.dart';
import 'package:shella/games/online/gobblet_game_online.dart';
import 'package:shella/games/online/memory_game_online.dart';
import 'package:shella/games/online/most_likely_game_online.dart';
import 'package:shella/games/online/multi_touch_screen_online.dart';
import 'package:shella/games/online/odd_one_out_online.dart';
import 'package:shella/games/online/opposite_day_online.dart';
import 'package:shella/games/online/pictionary_game_online.dart';
import 'package:shella/games/online/quiz_game_online.dart';
import 'package:shella/games/online/ranking_challenge_game_online.dart';
import 'package:shella/games/online/reverse_quiz_online.dart';
import 'package:shella/games/online/seega_game_online.dart';
import 'package:shella/games/online/taboo_game_online.dart';
import 'package:shella/games/online/tick_tock_boom_online.dart';
import 'package:shella/games/online/truth_or_dare_game_online.dart';
import 'package:shella/games/online/truth_or_lie_game_online.dart';
import 'package:shella/games/online/who_am_i_game_online.dart';
import 'package:shella/games/online/word_chain_game_online.dart';
import 'package:shella/games/online/xo_game_online.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// One 360x640 screenshot per remaining online game (host seat, 5-player
/// room) so every online screen can be eyeballed for cramped layouts.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();

  final roomPlayers = <Map<String, dynamic>>[
    {'id': 'host-id', 'name': 'أحمد', 'isHost': true},
    {'id': 'g1', 'name': 'منى'},
    {'id': 'g2', 'name': 'كريم'},
    {'id': 'g3', 'name': 'سارة'},
    {'id': 'g4', 'name': 'يوسف'},
  ];

  Map<String, Widget Function()> builders() => {
    'xo': () => TicTacToeGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'seega': () => SeegaGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'gobblet': () => GobbletGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'quiz': () => QuizGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'multi_touch': () => MultiTouchScreenOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'balance_game': () => BalanceGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'five_seconds': () => FiveSecondsGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'reverse_quiz': () => ReverseQuizOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'odd_one_out': () => OddOneOutOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'first_letter': () => FirstLetterGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'opposite_game': () => OppositeDayOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'who_am_i': () => WhoAmIGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'word_chain': () => WordChainGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'truth_or_dare': () => TruthOrDareGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'pictionary': () => PictionaryGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'charades': () => CharadesGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'truth_or_lie': () => TruthOrLieGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'tick_tock_boom': () => TickTockBoomOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'ranking_challenge': () => RankingChallengeGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'bus_complete': () => BusCompleteGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'most_likely': () => MostLikelyGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'taboo': () => TabooGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'memory_match': () => MemoryGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
    'emoji_guess': () => EmojiGuessGameOnline(
      isHost: true,
      roomCode: '12345',
      roomPlayers: roomPlayers,
    ),
  };

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'current_user_name': 'عابد'});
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
    final icons = await File(
      Platform.environment['HOME']! +
          '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons)));
    await iconLoader.load();
    final emojiBytes = await File(
      'test/fonts_NotoColorEmoji.ttf',
    ).readAsBytes();
    final emojiLoader = FontLoader('Noto Color Emoji')
      ..addFont(Future.value(ByteData.sublistView(emojiBytes)));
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

  setUp(() {
    SocketService.debugSocket = sio.io('http://127.0.0.1:9', <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'reconnection': false,
      'forceNew': true,
      'multiplex': false,
    });
    SocketService.isTesting = true;
    VoiceChatService.disabled = true;
  });

  tearDown(() async {
    VoiceChatService.disabled = false;
    SocketService.debugSocket?.dispose();
    SocketService.debugSocket = null;
    SocketService.isTesting = false;
  });

  testWidgets('all online screens: 360x640 captures', (tester) async {
    final problems = <String>[];
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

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
            Text('warm', style: GoogleFonts.permanentMarker()),
          ],
        ),
      ),
    );
    await tester.runAsync(
      () => Future.delayed(const Duration(seconds: 1)),
    );
    await tester.pump();

    for (final entry in builders().entries) {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RepaintBoundary(
              key: boundaryKey,
              child: entry.value(),
            ),
          ),
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await tester.runAsync(
        () => boundary.toImage(pixelRatio: 2.0),
      );
      final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.png),
      );
      final bytes = data!.buffer.asUint8List();
      File('test/goldens/online_${entry.key}.png').writeAsBytesSync(bytes);
      if (bytes.length <= 8000) problems.add('${entry.key}: empty capture');
      final seen = <String>[];
      Object? e;
      while ((e = tester.takeException()) != null) {
        seen.add(e.toString());
      }
      final overflows = seen.where(
        (m) => m.contains('overflowed') || m.contains('RenderFlex'),
      );
      if (overflows.isNotEmpty) {
        problems.add('${entry.key}: ${overflows.join(' | ')}');
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    }
    // ignore: avoid_print
    print('ONLINE360 PROBLEMS: ${problems.length} -> $problems');
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
