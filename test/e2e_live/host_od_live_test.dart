@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/opposite_day_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side, opposite_game. Round 1 targets
/// the host (judged إجابة صحيحة), the turn then rotates to the guest
/// (judged إجابة خاطئة). Guards: question broadcast, result broadcast and
/// turn rotation.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live opposite_game play-through vs real guest',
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
    final dir = Directory('/tmp/shla_live_od')..createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket.emit(
          'select_game', {'roomCode': roomCode, 'gameName': 'opposite_game'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: OppositeDayOnline(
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
    // last move. A rejoin flushes the client's unacked-move outbox to the
    // server, which replays to the room. join_room dedupes by socket id,
    // so rejoining while connected is a no-op roster-wise.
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

    // ---- Round 1: host's own turn ----
    expect(await waitFor(() => find.text('ابدأ السؤال 🚀').evaluate().isNotEmpty),
        isTrue,
        reason: 'start button never appeared');
    await tester.tap(find.text('ابدأ السؤال 🚀'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('جاوب بالعكس').evaluate().isNotEmpty),
        isTrue,
        reason: 'round 1 question never shown on host');
    debugPrint('HOST: round 1 question up');
    expect(await guestBarrier('guest_saw_q1'), isTrue,
        reason: 'guest never saw round 1 question');

    await tester.tap(find.text('إجابة صحيحة ✅'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('عكس العكاس').evaluate().isNotEmpty),
        isTrue,
        reason: 'lobby never came back after result');
    expect(await guestBarrier('guest_saw_r1'), isTrue,
        reason: 'guest never saw round 1 result');

    // ---- Rotate the turn to the guest ----
    expect(
        await waitFor(
            () => find.text('اللاعب التالي ➡️').evaluate().isNotEmpty),
        isTrue,
        reason: 'next-player button never appeared');
    await tester.tap(find.text('اللاعب التالي ➡️'));
    await tester.pump();
    expect(await guestBarrier('guest_saw_next'), isTrue,
        reason: 'guest never saw the rotation');

    // ---- Round 2: must target the guest ----
    await tester.tap(find.text('ابدأ السؤال 🚀'));
    await tester.pump();
    expect(
        await waitFor(() =>
            find.textContaining('اسمع إجابة جيست').evaluate().isNotEmpty),
        isTrue,
        reason: 'turn did NOT rotate to the guest on host');
    debugPrint('HOST: turn rotated to guest');
    // Pacing: hold the round so the guest's UI poll can render before the
    // result lands (burst delivery can coalesce transient states).
    await tester
        .runAsync(() => Future.delayed(const Duration(milliseconds: 2500)));
    await tester.pump();
    await tester.tap(find.text('إجابة خاطئة ❌'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('عكس العكاس').evaluate().isNotEmpty),
        isTrue,
        reason: 'lobby never came back after fail result');
    expect(await guestBarrier('guest_saw_r2'), isTrue,
        reason: 'guest never saw round 2 result');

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
