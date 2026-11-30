@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/charades_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side, charades. Round 1: host acts,
/// scores one word, skips one, timer expires to game_over. Round 2: the
/// actor rotates to the guest, who scores a word, then game_over again.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live charades play-through vs real guest', (tester) async {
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
    final dir = Directory('/tmp/shla_live_ch')..createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket
          .emit('select_game', {'roomCode': roomCode, 'gameName': 'charades'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: CharadesGameOnline(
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

    // ---- Round 1: host is the actor ----
    await tester.tap(find.textContaining('ابدأ الغرفة'));
    await tester.pump();
    expect(
        await waitFor(() => find.text('صح ✅').evaluate().isNotEmpty), isTrue,
        reason: 'actor controls never appeared');

    await tester.tap(find.text('صح ✅'));
    await tester.pump();
    await tester.tap(find.text('تخطي ➡️'));
    await tester.pump();

    // Let the 60s timer expire so the real game_over path fires.
    await tester.pump(const Duration(seconds: 61));
    expect(
        await waitFor(
            () => find.textContaining('انتهى الوقت').evaluate().isNotEmpty),
        isTrue,
        reason: 'game over never shown on host');
    debugPrint('HOST: round 1 over');

    expect(
        await waitFor(() => File('${dir.path}/guest_saw_over1.txt').existsSync()),
        isTrue,
        reason: 'guest never saw round 1 game over');

    // ---- Round 2: actor rotates to the guest ----
    await tester.tap(find.textContaining('ابدأ الغرفة'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('جاري التمثيل').evaluate().isNotEmpty),
        isTrue,
        reason: 'host never became a watcher in round 2');
    debugPrint('HOST: guest is acting now');

    expect(await waitFor(() => File('${dir.path}/guest_saw_r2.txt').existsSync()),
        isTrue,
        reason: 'guest never acted in round 2');

    await tester.pump(const Duration(seconds: 61));
    expect(
        await waitFor(
            () => find.textContaining('انتهى الوقت').evaluate().isNotEmpty),
        isTrue,
        reason: 'game over never shown after round 2');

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
