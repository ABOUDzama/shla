import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:shella/games/online/balance_game_online.dart';
import 'package:shella/games/online/blocade_online.dart';
import 'package:shella/games/online/bus_complete_game_online.dart';
import 'package:shella/games/online/charades_game_online.dart';
import 'package:shella/games/online/emoji_guess_game_online.dart';
import 'package:shella/games/online/never_have_i_online.dart';
import 'package:shella/games/online/proverb_online.dart';
import 'package:shella/games/online/who_said_online.dart';
import 'package:shella/games/online/word_story_online.dart';
import 'package:shella/games/online/travel_bag_online.dart';
import 'package:shella/games/online/pair_quiz_online.dart';
import 'package:shella/games/online/love_letter_online.dart';
import 'package:shella/games/online/password_online.dart';
import 'package:shella/games/online/fake_artist_online.dart';
import 'package:shella/games/online/reactor_quiz_online.dart';
import 'package:shella/games/online/three_rounds_online.dart';
import 'package:shella/games/online/wink_murder_online.dart';
import 'package:shella/games/online/bluff_online.dart';
import 'package:shella/games/online/ai_real_online.dart';
import 'package:shella/games/online/ghost_word_online.dart';
import 'package:shella/games/online/first_letter_game_online.dart';
import 'package:shella/games/online/five_seconds_game_online.dart';
import 'package:shella/games/online/gobblet_game_online.dart';
import 'package:shella/games/online/ludo_online.dart';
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

/// Every online game screen must construct with a 3-player room without
/// throwing (the class of bug that gray-screened the Online tab).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final roomPlayers = <Map<String, dynamic>>[
    {'id': 'host-id', 'name': 'المضيف', 'isHost': true},
    {'id': 'guest-id', 'name': 'ضيف'},
    {'id': 'third-id', 'name': 'تالت'},
  ];

  Map<String, Widget Function(bool isHost)> builders() => {
        'xo': (h) => TicTacToeGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'seega': (h) => SeegaGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'gobblet': (h) => GobbletGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'quiz': (h) => QuizGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'multi_touch': (h) => MultiTouchScreenOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'balance_game': (h) => BalanceGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'five_seconds': (h) => FiveSecondsGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'reverse_quiz': (h) => ReverseQuizOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'odd_one_out': (h) => OddOneOutOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'first_letter': (h) => FirstLetterGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'opposite_game': (h) => OppositeDayOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'who_am_i': (h) => WhoAmIGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'word_chain': (h) => WordChainGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'truth_or_dare': (h) => TruthOrDareGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'pictionary': (h) => PictionaryGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'charades': (h) => CharadesGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'truth_or_lie': (h) => TruthOrLieGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'tick_tock_boom': (h) => TickTockBoomOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'ranking_challenge': (h) => RankingChallengeGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'bus_complete': (h) => BusCompleteGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'most_likely': (h) => MostLikelyGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'taboo': (h) => TabooGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'memory_match': (h) => MemoryGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'emoji_guess': (h) => EmojiGuessGameOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'never_have_i': (h) => NeverHaveIOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'proverb': (h) => ProverbOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'who_said': (h) => WhoSaidOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'word_story': (h) => WordStoryOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'travel_bag': (h) => TravelBagOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'password': (h) => PasswordOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'bluff': (h) => BluffOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'ai_real': (h) => AiRealOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'ghost_word': (h) => GhostWordOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'pair_quiz': (h) => PairQuizOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'wink_murder': (h) => WinkMurderOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'three_rounds': (h) => ThreeRoundsOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'fake_artist': (h) => FakeArtistOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'reactor_quiz': (h) => ReactorQuizOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'love_letter': (h) => LoveLetterOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'blocade': (h) => BlocadeOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
        'ludo': (h) => LudoOnline(
            isHost: h, roomCode: '12345', roomPlayers: roomPlayers),
      };

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'current_user_name': 'عابد'});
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

  for (final isHost in [true, false]) {
    for (final entry in builders().entries) {
      testWidgets(
        '${entry.key} constructs as ${isHost ? 'host' : 'guest'} in a 3-player room',
        (tester) async {
          tester.view.physicalSize = const Size(412, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          await SettingsService.init();
          // Warm the fonts the games use so no system-font callback
          // outlives the widget tree.
          await tester.pumpWidget(Directionality(
            textDirection: TextDirection.ltr,
            child: Column(children: [
              for (final w in [FontWeight.w400, FontWeight.w500, FontWeight.w600, FontWeight.w700, FontWeight.w800, FontWeight.w900])
                Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
              Text('warm', style: GoogleFonts.permanentMarker()),
            ]),
          ));
          await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
          await tester.pump();
          await tester.pumpWidget(
            MaterialApp(
              theme:
                  ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
              home: entry.value(isHost),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull,
              reason: '${entry.key} isHost=$isHost threw during build');
          // Unmount so any game timers die with the tree.
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 1));
        },
      );
    }
  }
}
