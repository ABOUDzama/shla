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

/// LIVE two-process play-through, GUEST side, charades. Watches the host act
/// in round 1, becomes the actor in round 2 and scores a word.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live charades play-through vs real host', (tester) async {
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

    final codeFile = File('/tmp/shla_live_ch/room_code.txt');
    expect(await waitFor(() => codeFile.existsSync(), timeoutMs: 120000),
        isTrue,
        reason: 'host never wrote the room code');
    final roomCode = codeFile.readAsStringSync().trim();
    debugPrint('GUEST: joining room $roomCode');

    await tester.runAsync(() async {
      socket.socket.on('game_selected', (_) => gameSelected = true);
      socket.socket.on('room_closed', (_) => roomClosed = true);
      socket.socket.on('join_success', (_) => joined = true);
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
        home: CharadesGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_ch/guest_ready.txt').writeAsStringSync('1');

    // ---- Round 1: host acts, guest watches ----
    expect(
        await waitFor(
            () => find.textContaining('جاري التمثيل').evaluate().isNotEmpty),
        isTrue,
        reason: 'round 1 never started for guest');
    debugPrint('GUEST: watching host act');
    expect(
        await waitFor(
            () => find.textContaining('انتهى الوقت').evaluate().isNotEmpty),
        isTrue,
        reason: 'game over never arrived on round 1');
    File('/tmp/shla_live_ch/guest_saw_over1.txt').writeAsStringSync('1');

    // ---- Round 2: guest is the actor ----
    expect(
        await waitFor(() => find.text('صح ✅').evaluate().isNotEmpty), isTrue,
        reason: 'actor controls never appeared for guest');
    debugPrint('GUEST: I am the actor now');
    await tester.tap(find.text('صح ✅'));
    await tester.pump();
    File('/tmp/shla_live_ch/guest_saw_r2.txt').writeAsStringSync('1');

    expect(
        await waitFor(
            () => find.textContaining('انتهى الوقت').evaluate().isNotEmpty),
        isTrue,
        reason: 'game over never arrived on round 2');

    File('/tmp/shla_live_ch/guest_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived');
    expect(tester.takeException(), isNull);
    debugPrint('GUEST: done');
  });
}
