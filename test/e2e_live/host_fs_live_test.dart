@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/five_seconds_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side, five_seconds. Two turns: the
/// question broadcasts, each side's local 5s timer reveals the answer, the
/// turn rotates to the guest.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live five_seconds play-through vs real guest',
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
    final dir = Directory('/tmp/shla_live_fs')..createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket.emit(
          'select_game', {'roomCode': roomCode, 'gameName': 'five_seconds'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: FiveSecondsGameOnline(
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

    // ---- Turn 1: host's turn ----
    await tester.tap(find.textContaining('ابدأ السؤال'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('جاوب بسرعة').evaluate().isNotEmpty),
        isTrue,
        reason: 'turn 1 never started');
    expect(await waitFor(() => File('${dir.path}/guest_saw_q1.txt').existsSync()),
        isTrue,
        reason: 'guest never saw question 1');

    // Let the local 5s timer run out so the answer reveals.
    await tester.pump(const Duration(seconds: 6));
    expect(await waitFor(() => find.textContaining('تفاح').evaluate().isNotEmpty),
        isTrue,
        reason: 'answer never revealed on host');
    debugPrint('HOST: answer revealed, moving to next turn');

    await tester.tap(find.textContaining('السؤال التالي'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('ابدأ السؤال').evaluate().isNotEmpty),
        isTrue,
        reason: 'lobby never returned after next_turn_ready');

    // ---- Turn 2: guest's turn ----
    await tester.tap(find.textContaining('ابدأ السؤال'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('بانتظار إجابة').evaluate().isNotEmpty),
        isTrue,
        reason: 'turn 2 never started');
    expect(await waitFor(() => File('${dir.path}/guest_saw_q2.txt').existsSync()),
        isTrue,
        reason: 'guest never saw question 2');
    await tester.pump(const Duration(seconds: 6));
    expect(await waitFor(() => find.textContaining('تفاح').evaluate().isNotEmpty),
        isTrue,
        reason: 'answer never revealed on turn 2');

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
