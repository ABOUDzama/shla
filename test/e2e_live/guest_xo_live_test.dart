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

/// LIVE two-process play-through, GUEST side. Polls for the room code the
/// host process wrote, joins the real room on the live Render server, plays
/// O at 1 and 4 through the real UI, then verifies: loss overlay, the host's
/// reaction arriving on reactionStream, the host's chat message, and
/// room_closed when the host closes.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live XO play-through vs real host', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    GoogleFonts.config.allowRuntimeFetching = false;
    VoiceChatService.disabled = true;
    AudioService.mutedForTests = true;
    SharedPreferences.setMockInitialValues({'current_user_name': 'جيست'});
    await SettingsService.init();

    final socket = SocketService();
    var gameSelected = false;
    var roomClosed = false;
    var joined = false;
    List<dynamic> players = [];
    final reactions = <String>[];

    addTearDown(() async {
      // Unmount the game widget and flush pending fake-zone timers (win
      // overlay callbacks etc.) so postTest's !timersPending invariant passes.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        try {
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

    // Wait for the host process to create the room.
    final codeFile = File('/tmp/shla_live_xo/room_code.txt');
    expect(
      await waitFor(() => codeFile.existsSync(), timeoutMs: 120000),
      isTrue,
      reason: 'host never wrote the room code',
    );
    final roomCode = codeFile.readAsStringSync().trim();
    debugPrint('GUEST: joining room $roomCode');

    final streamSub = SocketService().reactionStream.listen(reactions.add);
    addTearDown(streamSub.cancel);

    // Bring the connection up entirely in real-async land.
    await tester.runAsync(() async {
      socket.socket.on('game_selected', (_) => gameSelected = true);
      socket.socket.on('room_closed', (_) => roomClosed = true);
      socket.socket.on('join_success', (_) => joined = true);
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
        reason: 'guest could not connect to the live server');

    await tester.runAsync(() async {
      socket.socket.emit('join_room', {
        'roomCode': roomCode,
        'playerName': 'جيست',
        'avatar': null,
      });
      final sw = Stopwatch()..start();
      while (!joined && sw.elapsedMilliseconds < 30000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    });
    expect(joined, isTrue, reason: 'join_success never came');
    await tester.runAsync(() => socket.setRoomContext(roomCode, 'جيست'));
    expect(await waitFor(() => players.length == 2), isTrue);

    expect(await waitFor(() => gameSelected), isTrue,
        reason: 'host never selected the game');

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: TicTacToeGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);

    // Signal the host that our game screen (and its socket listeners) is up.
    File('/tmp/shla_live_xo/guest_ready.txt').writeAsStringSync('1');

    int boardCount(String mark) => find
        .descendant(of: find.byType(GridView), matching: find.text(mark))
        .evaluate()
        .length;
    Finder cell(int i) => find
        .descendant(
            of: find.byType(GridView), matching: find.byType(GestureDetector))
        .at(i);

    // Wait for the host's X at 0, answer O at 1.
    expect(await waitFor(() => boardCount('X') == 1), isTrue,
        reason: 'host X move #1 never arrived over the live server');
    await tester.tap(cell(1));
    await tester.pump();
    expect(boardCount('O'), 1, reason: 'guest tap did not place O');

    // Wait for X at 3, answer O at 4.
    expect(await waitFor(() => boardCount('X') == 2), isTrue,
        reason: 'host X move #2 never arrived');
    await tester.tap(cell(4));
    await tester.pump();
    expect(boardCount('O'), 2);

    // Host wins with X at 6.
    expect(
      await waitFor(() => find.textContaining('الفائز: X').evaluate().isNotEmpty),
      isTrue,
      reason: 'guest did not see the X win',
    );
    expect(find.textContaining('حظ أوفر'), findsOneWidget,
        reason: 'guest loss overlay missing');
    debugPrint('GUEST: loss side confirmed');

    // The host's reaction and chat arrive through the real service.
    expect(await waitFor(() => reactions.contains('🔥')), isTrue,
        reason: 'host reaction never arrived on reactionStream');
    expect(
      await waitFor(() => SocketService()
          .chatMessages
          .any((m) => (m['message'] ?? m['text']) == 'العب يا وحش')),
      isTrue,
      reason: 'host chat message never arrived',
    );

    // Host closes the room.
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived after host close_room');

    expect(tester.takeException(), isNull);
    debugPrint('GUEST: done');
  });
}
