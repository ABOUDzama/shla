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

/// LIVE two-process play-through, GUEST side, odd_one_out. The guest plays
/// both rounds off the wire payloads: round 1 it taps the odd item
/// (correct), round 2 it taps a wrong one. Guards: question broadcast,
/// answer relay, both result states and the reveal.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live odd_one_out play-through vs real host',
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
    // Wire-level round capture: the flat broadcast carries items + oddOne.
    final rounds = <Map<String, dynamic>>[];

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

    final codeFile = File('/tmp/shla_live_odd/room_code.txt');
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
        // The server broadcasts the move FLAT (game/type/... at top
        // level); the {roomCode, moveData: {...}} shape is only what the
        // SENDER emits.
        if (d is Map &&
            (d['type'] == 'start_game' || d['type'] == 'next_question') &&
            d['game'] == 'odd_one_out') {
          rounds.add({
            'items': List<String>.from(
                (d['shuffledItems'] as List? ?? []).map((e) => e.toString())),
            'oddOne': d['oddOne']?.toString() ?? '',
          });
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
        home: OddOneOutOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_odd/guest_ready.txt').writeAsStringSync('1');

    // ---- Round 1: tap the odd item (correct) ----
    expect(await waitFor(() => rounds.isNotEmpty), isTrue,
        reason: 'round 1 payload never arrived');
    final odd1 = rounds[0]['oddOne'] as String;
    expect(odd1, isNotEmpty, reason: 'round 1 carried no oddOne');
    expect(await waitFor(() => find.text(odd1).evaluate().isNotEmpty), isTrue,
        reason: 'round 1 grid never rendered');
    File('/tmp/shla_live_odd/guest_saw_q1.txt').writeAsStringSync('1');

    await tester.tap(find.text(odd1).first);
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('صح! 🎉').evaluate().isNotEmpty),
        isTrue,
        reason: 'correct result never shown');
    expect(
        await waitFor(
            () => find.textContaining('الغريب هو:').evaluate().isNotEmpty),
        isTrue,
        reason: 'reveal never shown on guest');
    File('/tmp/shla_live_odd/guest_saw_r1.txt').writeAsStringSync('1');
    debugPrint('GUEST: round 1 correct');

    // ---- Round 2: tap a wrong item ----
    expect(await waitFor(() => rounds.length >= 2), isTrue,
        reason: 'round 2 payload never arrived');
    final items2 = rounds[1]['items'] as List<String>;
    final odd2 = rounds[1]['oddOne'] as String;
    final wrong2 = items2.firstWhere((i) => i != odd2, orElse: () => '');
    expect(wrong2, isNotEmpty, reason: 'round 2 has no wrong item to pick');
    expect(await waitFor(() => find.text(odd2).evaluate().isNotEmpty), isTrue,
        reason: 'round 2 grid never rendered');
    File('/tmp/shla_live_odd/guest_saw_q2.txt').writeAsStringSync('1');

    await tester.tap(find.text(wrong2).first);
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('غلط! 🙈').evaluate().isNotEmpty),
        isTrue,
        reason: 'wrong result never shown');
    File('/tmp/shla_live_odd/guest_saw_r2.txt').writeAsStringSync('1');
    debugPrint('GUEST: round 2 wrong');

    File('/tmp/shla_live_odd/guest_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived');
    expect(tester.takeException(), isNull);
    debugPrint('GUEST: done');
  });
}
