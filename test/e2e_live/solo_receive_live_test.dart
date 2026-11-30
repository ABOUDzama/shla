@Timeout(Duration(minutes: 5))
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

/// LIVE single-process receive-path test: the app's real SocketService and
/// the real XO widget, with a Node opponent (backend/e2e_opponent.js) as the
/// second phone. Proves a pumped game widget applies a remote move over the
/// live server, and that reaction + chat arrive on the service streams.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('SOLO: pumped XO widget applies a live remote move', (tester) async {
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
    final reactions = <String>[];
    final reactionSub = SocketService().reactionStream.listen(reactions.add);
    addTearDown(reactionSub.cancel);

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
    expect(socket.isConnected, isTrue, reason: 'no live connection');

    await tester.runAsync(() async {
      socket.socket.emit('create_room', {'playerName': 'هوست', 'avatar': null});
      final sw = Stopwatch()..start();
      while (roomCode == null && sw.elapsedMilliseconds < 30000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    });
    expect(roomCode, isNotNull);
    Directory('/tmp/shla_live_solo').createSync(recursive: true);
    File('/tmp/shla_live_solo/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('SOLO: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'opponent never joined');

    await tester.runAsync(() async {
      socket.socket.emit('select_game', {'roomCode': roomCode, 'gameName': 'xo'});
      await Future.delayed(const Duration(milliseconds: 300));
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

    int boardCount(String mark) => find
        .descendant(of: find.byType(GridView), matching: find.text(mark))
        .evaluate()
        .length;

    // The opponent sends {index: 4} ~2s after game_selected: the widget must
    // place X there on its own (receive path, no local tap).
    expect(await waitFor(() => boardCount('X') == 1, timeoutMs: 30000), isTrue,
        reason: 'remote move never applied by the pumped widget');
    debugPrint('SOLO: remote move rendered');

    expect(await waitFor(() => reactions.contains('😂'), timeoutMs: 30000),
        isTrue,
        reason: 'reaction never arrived on reactionStream');
    debugPrint('SOLO: reaction received');

    expect(
        await waitFor(
            () => SocketService()
                .chatMessages
                .any((m) => (m['message'] ?? m['text']) == 'يلا بينا'),
            timeoutMs: 30000),
        isTrue,
        reason: 'chat message never arrived');
    debugPrint('SOLO: chat received');

    expect(tester.takeException(), isNull);
    debugPrint('SOLO: done');
  });
}
