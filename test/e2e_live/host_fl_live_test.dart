@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/first_letter_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side, first_letter. Round 1 targets
/// the host (judged صح), then the turn must ROTATE to the guest (judged
/// خطأ). The rotation is the regression this pair guards.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live first_letter play-through vs real guest',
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
    // Stale sync files from an earlier run let the host race past the
    // guest's ack, so the guest never renders the intermediate state.
    final dir = Directory('/tmp/shla_live_fl');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket.emit(
          'select_game', {'roomCode': roomCode, 'gameName': 'first_letter'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: FirstLetterGameOnline(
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
        reason: 'guest never signaled readiness');

    // ---- Round 1: host's turn, judged correct ----
    await tester.tap(find.textContaining('ابدأ كرت جديد'));
    await tester.pump();
    expect(await waitFor(() => find.text('صح ✅').evaluate().isNotEmpty),
        isTrue,
        reason: 'host controls never appeared');
    expect(
        find.textContaining('دورك تقول كلمة').evaluate().isNotEmpty, isTrue,
        reason: 'round 1 should target the host');
    await tester.tap(find.text('صح ✅'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('صح! 🎉').evaluate().isNotEmpty),
        isTrue,
        reason: 'success result never shown');
    expect(await waitFor(() => File('${dir.path}/guest_saw_r1.txt').existsSync()),
        isTrue,
        reason: 'guest never saw round 1 result');

    // ---- Rotate the turn ----
    expect(
        await waitFor(
            () => find.textContaining('الجولة التالية').evaluate().isNotEmpty),
        isTrue,
        reason: 'next-round button never appeared');
    await tester.tap(find.textContaining('الجولة التالية'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('استعد للجولة التالية').evaluate().isNotEmpty),
        isTrue,
        reason: 'next_ready never applied on host');
    expect(await waitFor(() => File('${dir.path}/guest_saw_next.txt').existsSync()),
        isTrue,
        reason: 'guest never saw next_ready');

    // ---- Round 2: must target the guest ----
    await tester.tap(find.textContaining('ابدأ كرت جديد'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('اسمع من جيست').evaluate().isNotEmpty),
        isTrue,
        reason: 'turn did NOT rotate to the guest');
    debugPrint('HOST: turn rotated to guest');
    // Pacing: hold the turn so the guest's 500ms UI poll can render its
    // own-turn banner before the fail result overwrites it (race discipline).
    await tester
        .runAsync(() => Future.delayed(const Duration(milliseconds: 2500)));
    await tester.pump();
    await tester.tap(find.text('خطأ ❌'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('انتهى الوقت! 💥').evaluate().isNotEmpty),
        isTrue,
        reason: 'fail result never shown');
    expect(await waitFor(() => File('${dir.path}/guest_saw_r2.txt').existsSync()),
        isTrue,
        reason: 'guest never saw round 2 result');

    File('${dir.path}/host_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_done.txt').existsSync()),
        isTrue,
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
