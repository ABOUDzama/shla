@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/tick_tock_boom_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, GUEST side, tick_tock_boom. Passes the
/// bomb once when it lands on the guest (max two passes overall), then
/// waits for the explosion and the loser reveal. The fuse is random, so
/// assertions are floors, not an exact script.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live tick_tock_boom play-through vs real host',
      (tester) async {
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
    var passes = 0;
    var exploded = false;

    addTearDown(() async {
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

    final codeFile = File('/tmp/shla_live_ttb/room_code.txt');
    expect(await waitFor(() => codeFile.existsSync(), timeoutMs: 120000),
        isTrue,
        reason: 'host never wrote the room code');
    final roomCode = codeFile.readAsStringSync().trim();
    debugPrint('GUEST: joining room $roomCode');

    await tester.runAsync(() async {
      socket.socket.on('game_selected', (_) => gameSelected = true);
      socket.socket.on('room_closed', (_) => roomClosed = true);
      socket.socket.on('join_success', (_) => joined = true);
      socket.socket.on('game_move', (d) {
        // The server broadcasts the move FLAT; the {roomCode, moveData}
        // shape is only what the SENDER emits.
        if (d is Map && d['gameName'] == 'tick_tock_boom') {
          if (d['action'] == 'next_player') passes++;
          if (d['action'] == 'explode') exploded = true;
        }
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
    expect(socket.isConnected, isTrue, reason: 'guest could not connect');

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
        home: TickTockBoomOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_ttb/guest_ready.txt').writeAsStringSync('1');

    // ---- Round starts: either the bomb is with the guest or the host ----
    expect(
        await waitFor(() =>
            find.textContaining('القنبلة').evaluate().isNotEmpty),
        isTrue,
        reason: 'round never started for guest');
    File('/tmp/shla_live_ttb/guest_saw_start.txt').writeAsStringSync('1');

    // ---- Pass once when holding the bomb, then let the fuse run ----
    var guestPasses = 0;
    final swBoom = Stopwatch()..start();
    while (!exploded && swBoom.elapsedMilliseconds < 120000) {
      await tester
          .runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
      await tester.pump();
      if (exploded) break;
      final holding = find.text('مرر القنبلة! 🏃').evaluate().isNotEmpty;
      if (holding && passes < 2 && guestPasses < 1) {
        await tester.tap(find.text('مرر القنبلة! 🏃'));
        await tester.pump();
        guestPasses++;
        debugPrint('GUEST: bomb passed');
      }
    }
    expect(exploded, isTrue, reason: 'bomb never exploded');

    expect(
        await waitFor(
            () => find.textContaining('صارت رماد! 🔥').evaluate().isNotEmpty),
        isTrue,
        reason: 'explosion UI never shown on guest');
    expect(
        await waitFor(() =>
            find.textContaining('الخاسر في هذه الجولة').evaluate().isNotEmpty),
        isTrue,
        reason: 'loser reveal never shown on guest');
    File('/tmp/shla_live_ttb/guest_saw_boom.txt').writeAsStringSync('1');
    debugPrint('GUEST: explosion + loser shown, passes=$passes');

    File('/tmp/shla_live_ttb/guest_done.txt').writeAsStringSync('1');
    // The host closes only after its own barrier chain, which can lag
    // badly under socket churn - give it a wide window.
    expect(await waitFor(() => roomClosed, timeoutMs: 240000), isTrue,
        reason: 'room_closed never arrived');
    expect(tester.takeException(), isNull);
    debugPrint('GUEST: done');
  });
}
