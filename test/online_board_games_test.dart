import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:shella/games/online/room_seat.dart';
import 'package:shella/games/online/xo_game_online.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final players = <Map<String, dynamic>>[
    {'id': 'host-id', 'name': 'المضيف', 'isHost': true},
    {'id': 'guest-id', 'name': 'ضيف'},
    {'id': 'third-id', 'name': 'تالت'},
  ];

  group('roomSeatFor', () {
    test('host id resolves to seat 0', () {
      expect(
        roomSeatFor(players, 'host-id', isHost: true, playerName: 'المضيف'),
        0,
      );
    });

    test('first guest id resolves to seat 1', () {
      expect(
        roomSeatFor(players, 'guest-id', isHost: false, playerName: 'ضيف'),
        1,
      );
    });

    test('third player is a spectator (seat > 1)', () {
      expect(
        roomSeatFor(players, 'third-id', isHost: false, playerName: 'تالت'),
        2,
      );
    });

    test('falls back to a unique player name when the socket id is missing', () {
      expect(
        roomSeatFor(players, null, isHost: false, playerName: 'تالت'),
        2,
      );
    });

    test('falls back to the host/guest split when nothing matches', () {
      expect(roomSeatFor(players, 'unknown', isHost: true), 0);
      expect(roomSeatFor(players, 'unknown', isHost: false), 1);
      expect(roomSeatFor(null, null, isHost: false), 1);
    });
  });

  group('XO online with 3 players', () {
    setUp(() {
      GoogleFonts.config.allowRuntimeFetching = false;
      SharedPreferences.setMockInitialValues({'current_user_name': 'عابد'});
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

    tearDown(() {
      VoiceChatService.disabled = false;
      SocketService.debugSocket?.dispose();
      SocketService.debugSocket = null;
      SocketService.isTesting = false;
    });

    Future<void> warmGoogleFonts(WidgetTester tester) async {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: [
          for (final w in [FontWeight.w400, FontWeight.w700, FontWeight.w900])
            Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
          Text('warm', style: GoogleFonts.permanentMarker()),
        ]),
      ));
      await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
      await tester.pump();
    }

    Future<void> settleDown(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 1));
    }

    Future<void> pumpGame(
      WidgetTester tester, {
      required bool isHost,
      required String playerName,
    }) async {
      await warmGoogleFonts(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
          home: TicTacToeGameOnline(
            isHost: isHost,
            roomCode: '12345',
            playerName: playerName,
            roomPlayers: players,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('spectator sees watch status and cannot move', (tester) async {
      await SettingsService.init();
      // No socket id on the fake socket -> falls back to the unique name.
      await pumpGame(tester, isHost: false, playerName: 'تالت');

      expect(find.textContaining('أنت تتفرج'), findsOneWidget);

      // Tap the center cell: nothing should change (still no X/O placed).
      final cells = find.descendant(
        of: find.byType(GridView),
        matching: find.byType(GestureDetector),
      );
      expect(cells, findsNWidgets(9));
      await tester.tap(cells.at(4));
      await tester.pump();
      final boardX = find.descendant(
        of: find.byType(GridView),
        matching: find.text('X'),
      );
      final boardO = find.descendant(
        of: find.byType(GridView),
        matching: find.text('O'),
      );
      expect(boardX, findsNothing);
      expect(boardO, findsNothing);
      expect(tester.takeException(), isNull);
      await settleDown(tester);
    });

    testWidgets('host can play the opening X move', (tester) async {
      await SettingsService.init();
      await pumpGame(tester, isHost: true, playerName: 'المضيف');

      expect(find.textContaining('دورك الحين'), findsOneWidget);
      final cells = find.descendant(
        of: find.byType(GridView),
        matching: find.byType(GestureDetector),
      );
      await tester.tap(cells.at(4));
      await tester.pump();
      final boardX = find.descendant(
        of: find.byType(GridView),
        matching: find.text('X'),
      );
      expect(boardX, findsOneWidget);
      expect(tester.takeException(), isNull);
      await settleDown(tester);
    });
  });
}
