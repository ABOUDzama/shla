@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/reverse_quiz_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, GUEST side, reverse_quiz. The guest must
/// see the answer with the question hidden, then the reveal after the host
/// flips the card, then card 2. Guards: no question before the reveal and
/// the session-end notice when the host closes.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live reverse_quiz play-through vs real host',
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
    var hostGone = false;
    var joined = false;
    List<dynamic> players = [];
    Map<String, dynamic>? deck;
    var nextIdx = -1;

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

    final codeFile = File('/tmp/shla_live_rq/room_code.txt');
    expect(await waitFor(() => codeFile.existsSync(), timeoutMs: 120000),
        isTrue,
        reason: 'host never wrote the room code');
    final roomCode = codeFile.readAsStringSync().trim();
    debugPrint('GUEST: joining room $roomCode');

    await tester.runAsync(() async {
      socket.socket.on('game_selected', (_) => gameSelected = true);
      socket.socket.on('room_closed', (_) => roomClosed = true);
      socket.socket.on('host_disconnected', (_) => hostGone = true);
      socket.socket.on('join_success', (_) => joined = true);
      socket.socket.on('game_move', (d) {
        // Flat broadcast; {roomCode, moveData} is only the sender's shape.
        if (d is Map && d['type'] == 'start_game') deck = Map<String, dynamic>.from(d);
        if (d is Map && d['type'] == 'next_question') nextIdx = (d['index'] as num).toInt();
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
        home: ReverseQuizOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_rq/guest_ready.txt').writeAsStringSync('1');

    // ---- Card 1: answer shown, question hidden ----
    expect(await waitFor(() => deck != null), isTrue,
        reason: 'start_game never arrived');
    expect(await waitFor(() => find.text('خمن السؤال!').evaluate().isNotEmpty),
        isTrue,
        reason: 'guest never saw the guessing state');
    final qs = (deck!['questions'] as List).cast<Map>();
    expect(find.text(qs[0]['answer'].toString()).evaluate().isNotEmpty, isTrue,
        reason: 'card 1 answer not shown on guest');
    expect(find.text(qs[0]['question'].toString()).evaluate().isEmpty, isTrue,
        reason: 'card 1 question visible before the reveal');
    File('/tmp/shla_live_rq/guest_saw_q1.txt').writeAsStringSync('1');

    // ---- Reveal ----
    expect(await waitFor(() => find.text('تم الكشف! 👀').evaluate().isNotEmpty),
        isTrue,
        reason: 'reveal never arrived on guest');
    expect(await waitFor(() =>
            find.text(qs[0]['question'].toString()).evaluate().isNotEmpty),
        isTrue,
        reason: 'revealed question not shown on guest');
    File('/tmp/shla_live_rq/guest_saw_flip.txt').writeAsStringSync('1');
    debugPrint('GUEST: card 1 revealed');

    // ---- Card 2 ----
    expect(await waitFor(() => nextIdx == 1), isTrue,
        reason: 'next_question never arrived');
    expect(await waitFor(() =>
            find.text(qs[1]['answer'].toString()).evaluate().isNotEmpty),
        isTrue,
        reason: 'card 2 answer not shown on guest');
    File('/tmp/shla_live_rq/guest_saw_q2.txt').writeAsStringSync('1');
    debugPrint('GUEST: card 2 shown');

    File('/tmp/shla_live_rq/guest_done.txt').writeAsStringSync('1');
    // The host closes only after its own barrier chain. A host socket that
    // churns mid-close shows up here as host_disconnected instead; either
    // way the guest is told the session is over.
    final ended = await waitFor(() => roomClosed || hostGone, timeoutMs: 60000);
    debugPrint('GUEST: session end -> roomClosed=$roomClosed '
        'hostGone=$hostGone');
    expect(ended, isTrue, reason: 'guest was never told the session ended');
    expect(tester.takeException(), isNull);
    debugPrint('GUEST: done');
  });
}
