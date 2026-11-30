@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/xo_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side. Connects the app's real
/// SocketService to the live Render server, creates a real room, writes the
/// room code to /tmp/shla_live_xo/room_code.txt for the guest process, then
/// plays a full XO game through the real UI: X at 0, 3, 6 (host wins the
/// column) while the guest plays O at 1 and 4. Also sends a reaction and a
/// chat message, then closes the room.
///
/// All socket bring-up happens inside tester.runAsync: the test body runs in
/// a fake-async zone where the socket's internal timers would never fire.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live XO play-through vs real guest', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    GoogleFonts.config.allowRuntimeFetching = false;
    VoiceChatService.disabled = true;
    AudioService.mutedForTests = true;
    SharedPreferences.setMockInitialValues({'current_user_name': 'هوست'});
    await SettingsService.init();

    final socket = SocketService();
    String? roomCode;
    List<dynamic> players = [];

    addTearDown(() async {
      // Unmount the game widget and flush pending fake-zone timers (win
      // overlay callbacks etc.) so postTest's !timersPending invariant passes.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        try {
          socket.socket.emit('close_room', {'roomCode': roomCode});
          await Future.delayed(const Duration(milliseconds: 500));
          socket.disposeService();
        } catch (_) {}
      });
    });

    // Poll in short real-async slices so socket events can land, pump after
    // each slice so socket-driven setState renders, then check the tree.
    Future<bool> waitFor(bool Function() cond,
        {int timeoutMs = 90000, int stepMs = 500}) async {
      final sw = Stopwatch()..start();
      while (sw.elapsedMilliseconds < timeoutMs) {
        await tester
            .runAsync(() => Future.delayed(Duration(milliseconds: stepMs)));
        await tester.pump();
        if (cond()) return true;
      }
      return false;
    }

    // Bring the room up entirely in real-async land.
    await tester.runAsync(() async {
      socket.socket.on('room_created', (d) {
        roomCode = (d as Map)['roomCode']?.toString();
      });
      socket.socket.on('players_updated', (d) {
        players = List.from((d as Map)['players'] ?? []);
      });
      socket.initSocket();

      final sw = Stopwatch()..start();
      while (!socket.isConnected && sw.elapsedMilliseconds < 70000) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
    });
    expect(socket.isConnected, isTrue,
        reason: 'host could not connect to the live server');

    await tester.runAsync(() async {
      socket.socket.emit('create_room', {'playerName': 'هوست', 'avatar': null});
      final sw = Stopwatch()..start();
      while (roomCode == null && sw.elapsedMilliseconds < 30000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    });
    expect(roomCode, isNotNull, reason: 'no room_created from server');

    final dir = Directory('/tmp/shla_live_xo')..createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    debugPrint('HOST: guest joined, selecting xo');

    await tester.runAsync(() async {
      socket.socket.emit('select_game', {'roomCode': roomCode, 'gameName': 'xo'});
      await Future.delayed(const Duration(milliseconds: 500));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: TicTacToeGameOnline(
          isHost: true,
          roomCode: roomCode!,
          playerName: 'هوست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);

    // Barrier: never tap before the guest's game screen is live, or the
    // guest's widget misses the move (its listener registers at pump).
    File('${dir.path}/host_ready.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_ready.txt').existsSync()),
        isTrue,
        reason: 'guest never signaled readiness');

    int boardCount(String mark) => find
        .descendant(of: find.byType(GridView), matching: find.text(mark))
        .evaluate()
        .length;
    Finder cell(int i) => find
        .descendant(
            of: find.byType(GridView), matching: find.byType(GestureDetector))
        .at(i);

    // Reaction + chat through the real service, sent mid-game (the normal
    // case); endgame sends would race the room teardown under the test
    // environment's hostile drops.
    await tester.runAsync(() async {
      SocketService().emitReaction('🔥');
      SocketService().sendMessage('العب يا وحش');
      await Future.delayed(const Duration(seconds: 2));
    });

    // Host opens: X at 0.
    await tester.tap(cell(0));
    await tester.pump();
    expect(boardCount('X'), 1, reason: 'host tap did not place X');

    // Wait for O at 1, then X at 3.
    expect(await waitFor(() => boardCount('O') == 1), isTrue,
        reason: 'guest O move #1 never arrived over the live server');
    await tester.tap(cell(3));
    await tester.pump();
    expect(boardCount('X'), 2);

    // Wait for O at 4, then X at 6 -> host wins column 0,3,6.
    expect(await waitFor(() => boardCount('O') == 2), isTrue,
        reason: 'guest O move #2 never arrived');
    await tester.tap(cell(6));
    await tester.pump();

    expect(
        await waitFor(
            () => find.textContaining('الفائز: X').evaluate().isNotEmpty),
        isTrue,
        reason: 'host did not see the X win');
    expect(find.textContaining('وحش يا بطل'), findsOneWidget,
        reason: 'host win overlay missing');
    debugPrint('HOST: win confirmed');

    File('${dir.path}/host_moves_done.txt').writeAsStringSync('1');

    // Close the room; the guest asserts room_closed.
    expect(await waitFor(() => socket.isConnected, timeoutMs: 30000), isTrue,
        reason: 'host never reconnected before close_room');
    await tester.runAsync(() async {
      socket.socket.emit('close_room', {'roomCode': roomCode});
      await Future.delayed(const Duration(seconds: 1));
    });
    expect(tester.takeException(), isNull);
    debugPrint('HOST: done');
  });
}
