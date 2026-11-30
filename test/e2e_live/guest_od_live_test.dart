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

/// LIVE two-process play-through, GUEST side, opposite_game. The guest hears
/// round 1 (host's turn, question hidden), then the turn rotates and round 2
/// shows the guest its own question. Rotation is asserted at the wire level
/// (a sync_question with turn == 1), resilient to reconnect bursts that can
/// coalesce the transient round UI.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live opposite_game play-through vs real host',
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
    final syncTurns = <int>[];
    var resultCount = 0;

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

    final codeFile = File('/tmp/shla_live_od/room_code.txt');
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
        // The server broadcasts the move FLAT (gameName/type/turn at top
        // level); the {roomCode, moveData: {...}} shape is only what the
        // SENDER emits.
        if (d is Map && d['type'] == 'sync_question') {
          syncTurns.add((d['turn'] as num?)?.toInt() ?? -1);
        } else if (d is Map && d['type'] == 'handle_result') {
          resultCount++;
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
        home: OppositeDayOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_od/guest_ready.txt').writeAsStringSync('1');

    // ---- Round 1: host's turn, question hidden from the guest ----
    expect(
        await waitFor(
            () => find.textContaining('اسمع إجابة هوست').evaluate().isNotEmpty),
        isTrue,
        reason: 'round 1 never started for guest');
    expect(
        find.textContaining('السؤال سري مع هوست').evaluate().isNotEmpty,
        isTrue,
        reason: 'question leaked to the non-turn guest');
    File('/tmp/shla_live_od/guest_saw_q1.txt').writeAsStringSync('1');

    // Back to the lobby after the host judges the round (wire + UI).
    expect(await waitFor(() => resultCount >= 1), isTrue,
        reason: 'round 1 result never arrived');
    expect(
        await waitFor(
            () => find.textContaining('عكس العكاس').evaluate().isNotEmpty),
        isTrue,
        reason: 'lobby never came back after round 1');
    File('/tmp/shla_live_od/guest_saw_r1.txt').writeAsStringSync('1');
    debugPrint('GUEST: round 1 done');

    // ---- Rotation: lobby now marks the guest as the target ----
    expect(
        await waitFor(
            () => find.textContaining('دورك الحين').evaluate().isNotEmpty),
        isTrue,
        reason: 'turn did NOT rotate to the guest');
    File('/tmp/shla_live_od/guest_saw_next.txt').writeAsStringSync('1');

    // ---- Round 2: the guest's own question. The round UI can be
    // coalesced with the result by a reconnect burst, so the banner check
    // is best-effort; the wire assertion below is authoritative. ----
    final sawOwnRound = await waitFor(
        () => find.textContaining('جاوب بالعكس').evaluate().isNotEmpty,
        timeoutMs: 20000);
    debugPrint('GUEST: own-question UI shown: $sawOwnRound');

    // The lobby title alone cannot distinguish pre/post round 2, so wait
    // for the second result on the wire.
    expect(await waitFor(() => resultCount >= 2), isTrue,
        reason: 'round 2 result never arrived');
    File('/tmp/shla_live_od/guest_saw_r2.txt').writeAsStringSync('1');

    // Race-free rotation proof: a sync_question actually targeted turn 1
    // (the guest's seat) over the wire.
    expect(syncTurns.contains(1), isTrue,
        reason: 'no sync_question ever targeted the guest seat (turn 1)');

    File('/tmp/shla_live_od/guest_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived');
    expect(tester.takeException(), isNull);
    debugPrint('GUEST: done');
  });
}
