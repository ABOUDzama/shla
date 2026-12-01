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

/// LIVE two-process play-through, HOST side, tick_tock_boom. The bomb gets
/// passed (up to two passes total, wire-counted) and then explodes on
/// whoever holds it. The fuse is a random 10-25s, so pass count is a floor
/// assertion, not an exact script. Guards: start broadcast, pass relay,
/// host-driven explosion and the loser reveal.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live tick_tock_boom play-through vs real guest',
      (tester) async {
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

    await tester.runAsync(() async {
      socket.socket.on('room_created', (d) {
        roomCode = (d as Map)['roomCode']?.toString();
      });
      socket.socket.on('players_updated', (d) {
        players = List.from((d as Map)['players'] ?? []);
      });
      socket.socket.on('game_move', (d) {
        // The server broadcasts the move FLAT; the {roomCode, moveData}
        // shape is only what the SENDER emits.
        if (d is Map && d['gameName'] == 'tick_tock_boom') {
          if (d['action'] == 'next_player') passes++;
          if (d['action'] == 'explode') exploded = true;
        }
      });
      socket.initSocket();
      final sw = Stopwatch()..start();
      while (!socket.isConnected && sw.elapsedMilliseconds < 70000) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
    });
    expect(socket.isConnected, isTrue, reason: 'no live connection');

    await tester.runAsync(() async {
      socket.socket
          .emit('create_room', {'playerName': 'هوست', 'avatar': null});
      final sw = Stopwatch()..start();
      while (roomCode == null && sw.elapsedMilliseconds < 30000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    });
    expect(roomCode, isNotNull);
    final dir = Directory('/tmp/shla_live_ttb')..createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket.emit(
          'select_game', {'roomCode': roomCode, 'gameName': 'tick_tock_boom'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: TickTockBoomOnline(
          isHost: true,
          roomCode: roomCode!,
          playerName: 'هوست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);

    File('${dir.path}/host_ready.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_ready.txt').existsSync()),
        isTrue,
        reason: 'guest never ready');

    // Barrier with self-healing: if the guest never confirms, the likely
    // cause is host socket churn (Render ping timeouts) swallowing the
    // last move. A rejoin flushes the client's unacked-move outbox and
    // asks the server to replay what this client missed.
    Future<bool> guestBarrier(String name) async {
      for (var i = 0; i < 4; i++) {
        if (await waitFor(() => File('${dir.path}/$name.txt').existsSync(),
            timeoutMs: 25000)) {
          return true;
        }
        debugPrint('HOST: barrier $name missing, forcing rejoin+flush');
        await tester.runAsync(() async {
          final sw = Stopwatch()..start();
          while (!socket.isConnected && sw.elapsedMilliseconds < 20000) {
            await Future.delayed(const Duration(milliseconds: 500));
          }
          // Hard reconnect: a soft rejoin writes into a stalled pipe and is
          // silently lost; a fresh transport reclaims the seat via the
          // resume token and flushes the unacked-move outbox.
          socket.forceReconnect();
          await Future.delayed(const Duration(seconds: 3));
        });
      }
      return waitFor(() => File('${dir.path}/$name.txt').existsSync(),
          timeoutMs: 20000);
    }

    // ---- Start the round ----
    expect(
        await waitFor(
            () => find.text('ابدأ الغرفة 🚀').evaluate().isNotEmpty),
        isTrue,
        reason: 'start button never appeared');
    await tester.tap(find.text('ابدأ الغرفة 🚀'));
    await tester.pump();
    debugPrint('HOST: round started');
    expect(await guestBarrier('guest_saw_start'), isTrue,
        reason: 'guest never saw the round start');

    // ---- Pass loop: pass when holding the bomb, max 2 passes overall,
    // then let the fuse run out. ----
    var hostPasses = 0;
    final swBoom = Stopwatch()..start();
    // The host emits its own explosion locally (no wire echo to itself), so
    // detect it from the UI as well as the wire.
    bool boomShown() =>
        exploded || find.textContaining('صارت رماد! 🔥').evaluate().isNotEmpty;
    while (!boomShown() && swBoom.elapsedMilliseconds < 150000) {
      await tester
          .runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
      // The host's bomb timer was started from a button TAP, so it lives
      // in the test's fake-async zone: only an explicit pump(duration)
      // advances it. Socket-driven timers (guest side) tick in real time.
      await tester.pump(const Duration(seconds: 1));
      if (boomShown()) break;
      final holding =
          find.text('مرر القنبلة! 🏃').evaluate().isNotEmpty;
      if (holding && passes < 2 && hostPasses < 1) {
        await tester.tap(find.text('مرر القنبلة! 🏃'));
        await tester.pump();
        hostPasses++;
        debugPrint('HOST: bomb passed');
      }
    }
    expect(boomShown(), isTrue, reason: 'bomb never exploded');
    expect(passes >= 1, isTrue, reason: 'bomb was never passed');

    expect(
        await waitFor(
            () => find.textContaining('صارت رماد! 🔥').evaluate().isNotEmpty),
        isTrue,
        reason: 'explosion UI never shown on host');
    expect(
        await waitFor(() =>
            find.textContaining('الخاسر في هذه الجولة').evaluate().isNotEmpty),
        isTrue,
        reason: 'loser reveal never shown on host');
    debugPrint('HOST: explosion + loser shown');
    expect(await guestBarrier('guest_saw_boom'), isTrue,
        reason: 'guest never saw the explosion');

    File('${dir.path}/host_done.txt').writeAsStringSync('1');
    expect(await guestBarrier('guest_done'), isTrue,
        reason: 'guest never finished');

    expect(await waitFor(() => socket.isConnected, timeoutMs: 30000), isTrue,
        reason: 'host never reconnected before close_room');
    await tester.runAsync(() async {
      socket.socket.emit('close_room', {'roomCode': roomCode});
      await Future.delayed(const Duration(seconds: 1));
    });
    debugPrint('HOST: done');
  });
}
