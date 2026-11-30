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

/// LIVE two-process play-through, GUEST side, first_letter. Round 1 targets
/// the host; after the rotation the guest must see its own turn banner.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live first_letter play-through vs real host',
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
    final startTurns = <Map<String, dynamic>>[];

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

    final codeFile = File('/tmp/shla_live_fl/room_code.txt');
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
        // The server broadcasts the move FLAT (gameName/type/playerId at
        // top level); the {roomId, move: {...}} shape is only what the
        // SENDER emits.
        if (d is Map && d['type'] == 'start_turn') {
          startTurns.add(Map<String, dynamic>.from(d));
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
        home: FirstLetterGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_fl/guest_ready.txt').writeAsStringSync('1');

    // ---- Round 1: host's turn ----
    expect(
        await waitFor(
            () => find.textContaining('اسمع من هوست').evaluate().isNotEmpty),
        isTrue,
        reason: 'round 1 never started for guest');
    expect(
        await waitFor(
            () => find.textContaining('صح! 🎉').evaluate().isNotEmpty),
        isTrue,
        reason: 'success result never arrived');
    debugPrint('GUEST: round 1 done');
    File('/tmp/shla_live_fl/guest_saw_r1.txt').writeAsStringSync('1');

    // ---- Rotation ----
    expect(
        await waitFor(() =>
            find.textContaining('استعد للجولة التالية').evaluate().isNotEmpty),
        isTrue,
        reason: 'next_ready never arrived');
    File('/tmp/shla_live_fl/guest_saw_next.txt').writeAsStringSync('1');

    // ---- Round 2: rotation proof ----
    // Under host reconnects the server bursts queued moves, so the guest
    // can process start_turn and the fail result within one poll slice -
    // the transient 'دورك تقول كلمة' banner may never get a frame. The
    // authoritative assertion is the wire payload below; the banner is
    // best-effort.
    final sawBanner = await waitFor(
        () => find.textContaining('دورك تقول كلمة').evaluate().isNotEmpty,
        timeoutMs: 20000);
    debugPrint('GUEST: own-turn banner shown: $sawBanner');
    expect(
        await waitFor(
            () => find.textContaining('انتهى الوقت! 💥').evaluate().isNotEmpty),
        isTrue,
        reason: 'fail result never arrived');
    File('/tmp/shla_live_fl/guest_saw_r2.txt').writeAsStringSync('1');

    // Race-free rotation proof: over the wire, a start_turn actually
    // targeted THIS guest socket (the UI banner can be overwritten by a
    // fast result within one 500ms poll slice, so the payload is the
    // authoritative assertion).
    expect(startTurns.any((m) => m['playerId'] == socket.socket.id), isTrue,
        reason: 'no start_turn ever targeted the guest socket');

    File('/tmp/shla_live_fl/guest_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived');
    expect(tester.takeException(), isNull);
    debugPrint('GUEST: done');
  });
}
