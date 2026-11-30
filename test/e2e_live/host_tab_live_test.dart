@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/taboo_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side, taboo. Three turns: host
/// describes (scores a card), guest describes, host describes again.
/// Exercises turn_start, card_next, score and turn rotation.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live taboo play-through vs real guest', (tester) async {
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
    final dir = Directory('/tmp/shla_live_tab')..createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket
          .emit('select_game', {'roomCode': roomCode, 'gameName': 'taboo'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: TabooGameOnline(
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

    bool describerIs(String name) =>
        find.text('الواصف: $name').evaluate().isNotEmpty;

    // ---- Turn 1: host describes, scores a guessed card ----
    await tester.tap(find.textContaining('ابدأ اللعب'));
    await tester.pump();
    expect(await waitFor(() => describerIs('هوست')), isTrue,
        reason: 'turn 1 never started');
    expect(
        find.textContaining('🙊 ممنوع تقول').evaluate().isNotEmpty, isTrue,
        reason: 'host cannot see the card');

    await tester.tap(find.textContaining('خمّنوها!'));
    await tester.pump();
    // Still in the turn with a fresh card after the score.
    expect(
        await waitFor(() =>
            find.textContaining('🙊 ممنوع تقول').evaluate().isNotEmpty &&
            describerIs('هوست')),
        isTrue,
        reason: 'next card never arrived after scoring');

    expect(await waitFor(() => File('${dir.path}/guest_saw_t1.txt').existsSync()),
        isTrue,
        reason: 'guest never saw turn 1');
    await tester.tap(find.textContaining('إنهاء الدور'));
    await tester.pump();

    // ---- Turn 2: guest describes ----
    expect(await waitFor(() => describerIs('جيست')), isTrue,
        reason: 'turn never rotated to the guest');
    debugPrint('HOST: turn rotated to guest');
    expect(await waitFor(() => File('${dir.path}/guest_saw_t2.txt').existsSync()),
        isTrue,
        reason: 'guest never saw its own turn');
    await tester.tap(find.textContaining('إنهاء الدور'));
    await tester.pump();

    // ---- Turn 3: host describes again ----
    expect(await waitFor(() => describerIs('هوست')), isTrue,
        reason: 'turn never rotated back to the host');
    debugPrint('HOST: turn rotated back');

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
