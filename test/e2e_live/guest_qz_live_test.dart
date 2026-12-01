@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/quiz_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, GUEST side, quiz: question first with the
/// answer hidden, then reveal, score +1, then question 2.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live quiz play-through vs real host',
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
    var revealed = false;
    Map<String, dynamic>? scoreMsg;
    Map<String, dynamic>? nextQ;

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

    final codeFile = File('/tmp/shla_live_qz/room_code.txt');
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
        if (d is Map && d['type'] == 'start_quiz') deck = Map<String, dynamic>.from(d);
        if (d is Map && d['type'] == 'reveal_answer') revealed = true;
        if (d is Map && d['type'] == 'update_scores') scoreMsg = Map<String, dynamic>.from(d);
        if (d is Map && d['type'] == 'next_question') nextQ = Map<String, dynamic>.from(d['question'] as Map);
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
        home: QuizGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_qz/guest_ready.txt').writeAsStringSync('1');

    // ---- Q1: question visible, answer hidden ----
    expect(await waitFor(() => deck != null, timeoutMs: 120000), isTrue,
        reason: 'start_quiz never arrived');
    final q1 = Map<String, dynamic>.from(deck!['question'] as Map);
    debugPrint('GUEST: start_quiz q=${q1['question']}');
    String dumpTexts() => find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data ?? '')
        .where((t) => t.isNotEmpty)
        .join(' | ');
    if (!await waitFor(
        () => find.text(q1['question'].toString()).evaluate().isNotEmpty,
        timeoutMs: 20000)) {
      debugPrint('GUEST TEXTS: ${dumpTexts()}');
      expect(find.textContaining(q1['question'].toString().substring(0, 10)),
          findsWidgets,
          reason: 'guest never rendered question 1');
    }
    expect(find.text(q1['answer'].toString()).evaluate().isEmpty, isTrue,
        reason: 'answer visible before the reveal');
    File('/tmp/shla_live_qz/guest_saw_q1.txt').writeAsStringSync('1');

    // ---- Reveal ----
    expect(await waitFor(() => revealed), isTrue, reason: 'no reveal on wire');
    await waitFor(() => true, timeoutMs: 1500);
    debugPrint('GUEST TEXTS after reveal: ${dumpTexts()}');
    expect(await waitFor(() =>
            find.text(q1['answer'].toString()).evaluate().isNotEmpty),
        isTrue,
        reason: 'answer not shown after reveal');
    File('/tmp/shla_live_qz/guest_saw_reveal.txt').writeAsStringSync('1');

    // ---- Score ----
    expect(await waitFor(() => scoreMsg != null), isTrue,
        reason: 'score update never arrived');
    final total = (scoreMsg!['scores'] as Map)
        .values
        .fold<int>(0, (a, b) => a + (b as num).toInt());
    expect(total, 1, reason: 'score total should be exactly +1');
    File('/tmp/shla_live_qz/guest_saw_score.txt').writeAsStringSync('1');

    // ---- Q2 ----
    expect(await waitFor(() => nextQ != null), isTrue,
        reason: 'next_question never arrived');
    expect(await waitFor(() =>
            find.text(nextQ!['question'].toString()).evaluate().isNotEmpty),
        isTrue,
        reason: 'question 2 not rendered on guest');
    File('/tmp/shla_live_qz/guest_saw_q2.txt').writeAsStringSync('1');
    debugPrint('GUEST: question 2 shown');

    File('/tmp/shla_live_qz/guest_done.txt').writeAsStringSync('1');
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
