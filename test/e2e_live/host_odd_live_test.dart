@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/odd_one_out_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side, odd_one_out. Round 1: the
/// guest picks the odd item (correct). Round 2: the guest picks a wrong
/// item. Guards: question broadcast, answer relay and result states.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live odd_one_out play-through vs real guest',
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
    final dir = Directory('/tmp/shla_live_odd');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket.emit(
          'select_game', {'roomCode': roomCode, 'gameName': 'odd_one_out'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: OddOneOutOnline(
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

    // ---- Round 1: guest picks the odd item (correct) ----
    expect(await waitFor(() => find.text('ابدأ اللعبة 🚀').evaluate().isNotEmpty),
        isTrue,
        reason: 'start button never appeared');
    await tester.tap(find.text('ابدأ اللعبة 🚀'));
    await tester.pump();
    debugPrint('HOST: round 1 started');
    expect(await guestBarrier('guest_saw_q1'), isTrue,
        reason: 'guest never saw round 1');

    // The host alone knows the answer: it judges the guest's pick and
    // shows the result (either outcome; the guest asserts consistency).
    bool judged() =>
        find.textContaining('صح! 🎉').evaluate().isNotEmpty ||
        find.textContaining('غلط! 🙈').evaluate().isNotEmpty;
    expect(await waitFor(judged), isTrue,
        reason: 'guest pick never reached/was never judged by the host');
    debugPrint('HOST: round 1 judged');
    expect(await guestBarrier('guest_saw_r1'), isTrue,
        reason: 'guest never settled round 1');

    // ---- Round 2: guest picks a wrong item ----
    expect(
        await waitFor(
            () => find.text('السؤال اللي بعده ➡️').evaluate().isNotEmpty),
        isTrue,
        reason: 'next button never appeared');
    await tester.tap(find.text('السؤال اللي بعده ➡️'));
    await tester.pump();
    expect(await guestBarrier('guest_saw_q2'), isTrue,
        reason: 'guest never saw round 2');

    expect(await waitFor(judged), isTrue,
        reason: 'round 2 pick never judged by the host');
    expect(
        await waitFor(
            () => find.textContaining('الغريب هو:').evaluate().isNotEmpty),
        isTrue,
        reason: 'reveal never shown on host');
    debugPrint('HOST: round 2 judged, reveal shown');
    expect(await guestBarrier('guest_saw_r2'), isTrue,
        reason: 'guest never settled round 2');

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
