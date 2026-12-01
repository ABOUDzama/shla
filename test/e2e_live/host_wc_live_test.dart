@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/word_chain_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side, word_chain. Round 1: start,
/// score one word, timer expires to game_over, back to lobby with the turn
/// rotated. Round 2: start again and skip a word.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live word_chain play-through vs real guest',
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
    final dir = Directory('/tmp/shla_live_wc');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket.emit(
          'select_game', {'roomCode': roomCode, 'gameName': 'word_chain'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: WordChainGameOnline(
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

    // ---- Round 1: score one word, then let the timer expire ----
    await tester.tap(find.textContaining('ابدأ الجولة'));
    await tester.pump();
    expect(await waitFor(() => find.text('صح ✅').evaluate().isNotEmpty),
        isTrue,
        reason: 'round 1 never started');
    await tester.tap(find.text('صح ✅'));
    await tester.pump();
    expect(await waitFor(() => find.text('1 pt').evaluate().isNotEmpty),
        isTrue,
        reason: 'score never updated after صح');
    expect(await waitFor(() => File('${dir.path}/guest_saw_w1.txt').existsSync()),
        isTrue,
        reason: 'guest never saw the scored word');

    await tester.pump(const Duration(seconds: 61));
    // game_over lands in the same pumped second the timer hits 0, so the
    // lobby is already showing: score recap + the host's next-player button.
    expect(
        await waitFor(
            () => find.textContaining('النتيجة الأخيرة').evaluate().isNotEmpty),
        isTrue,
        reason: 'game over never arrived on host');
    debugPrint('HOST: round 1 over');

    expect(
        await waitFor(
            () => find.textContaining('اللاعب التالي').evaluate().isNotEmpty),
        isTrue,
        reason: 'next-player button never appeared');
    await tester.tap(find.textContaining('اللاعب التالي'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('اللي هيشرح الحين: جيست').evaluate().isNotEmpty),
        isTrue,
        reason: 'turn never rotated to the guest');

    // ---- Round 2: guest's turn label, host still drives ----
    await tester.tap(find.textContaining('ابدأ الجولة'));
    await tester.pump();
    expect(await waitFor(() => find.text('صح ✅').evaluate().isNotEmpty),
        isTrue,
        reason: 'round 2 never started');
    await tester.tap(find.text('تخطي ➡️'));
    await tester.pump();
    expect(await waitFor(() => File('${dir.path}/guest_saw_w2.txt').existsSync()),
        isTrue,
        reason: 'guest never saw round 2');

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
