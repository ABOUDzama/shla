@Timeout(Duration(minutes: 8))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/heads_up_game_online.dart';
import 'shot_util.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE play-through, HOST side, خمّنها, 2 seats (the real host screen and the
/// real guest screen in a second process), 2 rounds = 4 turns.
/// Turn 1 (host): one correct + one pass, then the TURN CLOCK ends it.
/// Turn 2 (guest): the guest answers, the clock ends it.
/// Turn 3 (host): closed by hand with the host's اقفل الدور tool.
/// Turn 4 (guest): the clock ends it, then the final screen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live heads-up play-through vs real guest',
      (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.runAsync(loadShotFonts);
    VoiceChatService.disabled = true;
    AudioService.mutedForTests = true;
    SharedPreferences.setMockInitialValues({'current_user_name': 'هوست'});
    await SettingsService.init();

    final socket = SocketService();
    String? roomCode;
    List<dynamic> players = [];

    final dir = Directory('/tmp/shla_live_hu');
    if (dir.existsSync()) {
      for (final f in dir.listSync()) {
        f.deleteSync(recursive: true);
      }
    }
    dir.createSync(recursive: true);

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
        {int timeoutMs = 90000, int stepMs = 400}) async {
      final sw = Stopwatch()..start();
      while (sw.elapsedMilliseconds < timeoutMs) {
        await tester
            .runAsync(() => Future.delayed(Duration(milliseconds: stepMs)));
        await tester.pump(const Duration(milliseconds: 100));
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
      socket.socket
          .emit('create_room', {'playerName': 'هوست', 'avatar': null});
      while (roomCode == null && sw.elapsedMilliseconds < 100000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    });
    expect(roomCode, isNotNull);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');
    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'the guest never joined');

    await tester.runAsync(() async {
      socket.socket
          .emit('select_game', {'roomCode': roomCode, 'gameName': 'heads_up'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(shotApp(HeadsUpGameOnline(
      isHost: true,
      roomCode: roomCode!,
      playerName: 'هوست',
      roomPlayers: players,
      minPlayers: 2,
      debugTurnSeconds: 3,
    )));
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);

    HeadsUpGameOnlineState stateNow() =>
        tester.state<HeadsUpGameOnlineState>(find.byType(HeadsUpGameOnline));

    await capture(tester, 'live_hu_host_setup');
    File('${dir.path}/host_ready.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_ready.txt').existsSync()),
        isTrue,
        reason: 'guest never signaled readiness');

    // 2 rounds so the rotation and the round counter are exercised.
    await tester.tap(find.byKey(const ValueKey('hu_rounds_2')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('hu_start')));
    await tester.pump();

    // ------------------------------------------------------------- turn 1
    expect(
        await waitFor(() => stateNow().debugState?['phase'] == 'pass'),
        isTrue,
        reason: 'the pass screen never came');
    expect((stateNow().debugState!['guesser'] as int), 0,
        reason: 'the host guesses first');
    expect(find.byKey(const ValueKey('hu_go')), findsOneWidget,
        reason: 'the guesser must get the start button');
    await capture(tester, 'live_hu_host_pass');
    await tester.tap(find.byKey(const ValueKey('hu_go')));
    await tester.pump();

    // 3-2-1 then the word, from the absolute stamps.
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('hu_countdown')).evaluate().isNotEmpty,
            timeoutMs: 30000),
        isTrue,
        reason: 'the countdown never showed');
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('hu_correct')).evaluate().isNotEmpty,
            timeoutMs: 30000),
        isTrue,
        reason: 'the word never showed');
    final word1 = stateNow().debugState!['word']?.toString();
    expect(word1, isNotNull);
    expect(word1, isNotEmpty);
    debugPrint('HOST: turn 1 word "$word1"');
    expect(find.byKey(const ValueKey('hu_pass')), findsOneWidget);
    await capture(tester, 'live_hu_host_play');

    await tester.tap(find.byKey(const ValueKey('hu_correct')));
    await tester.pump();
    expect((stateNow().debugState!['turnScore'] as int), 1,
        reason: 'صح must score one');
    final word2 = stateNow().debugState!['word']?.toString();
    expect(word2, isNot(word1), reason: 'the word must move on');
    // The offline game ignores an answer within 900ms of the last one.
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 1200)));
    await tester.tap(find.byKey(const ValueKey('hu_pass')));
    await tester.pump();
    final t1 = stateNow().debugState!;
    final words1 = (t1['turnWords'] as List).cast<Map>();
    expect(words1.length, 2, reason: 'two answers must be recorded');
    expect(words1[0]['correct'], true);
    expect(words1[1]['correct'], false);
    expect((t1['turnScore'] as int), 1, reason: 'a pass scores nothing');

    // The turn clock (8s from the end of the countdown) must close the turn.
    expect(
        await waitFor(() => stateNow().debugState?['phase'] == 'summary',
            timeoutMs: 40000),
        isTrue,
        reason: 'the turn clock never ended the turn');
    final sum1 = stateNow().debugState!;
    debugPrint('HOST: turn 1 closed by the clock, scores=${sum1['scores']}');
    expect((sum1['scores'] as List).cast<int>()[0], 1,
        reason: 'the turn score must land on the guesser');
    final sumText =
        (tester.widget(find.byKey(const ValueKey('hu_summary_score'))) as Text)
            .data!;
    expect(sumText, contains('1 صح'));
    await capture(tester, 'live_hu_host_summary');
    // The peer needs a moment on the summary before the next turn.
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 900)));
    await tester.tap(find.byKey(const ValueKey('hu_next')));
    await tester.pump();

    // ------------------------------------------------------------- turn 2
    // The guest guesses; the host closes the turn with its اقفل الدور tool.
    expect(
        await waitFor(() => stateNow().debugState?['phase'] == 'pass'),
        isTrue);
    expect((stateNow().debugState!['guesser'] as int), 1,
        reason: 'the turn must pass to the guest');
    expect(find.byKey(const ValueKey('hu_go')), findsNothing,
        reason: 'only the guesser may start the turn');
    debugPrint('HOST: turn 2 on the guest');
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('hu_force')).evaluate().isNotEmpty,
            timeoutMs: 60000),
        isTrue,
        reason: 'the host never got the close-turn tool');
    expect(
        await waitFor(() => File('${dir.path}/guest_turn_1.txt').existsSync()),
        isTrue,
        reason: 'the guest never answered in its turn');
    await tester.tap(find.byKey(const ValueKey('hu_force')));
    await tester.pump();
    expect(
        await waitFor(() => stateNow().debugState?['phase'] == 'summary'),
        isTrue,
        reason: 'the host tool never closed the turn');
    final sum2 = stateNow().debugState!;
    debugPrint('HOST: turn 2 closed by hand, scores=${sum2['scores']}');
    expect((sum2['scores'] as List).cast<int>(), [1, 1],
        reason: 'the guest scored once');
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 900)));
    await tester.tap(find.byKey(const ValueKey('hu_next')));
    await tester.pump();

    // ------------------------------------------------------------- turn 3
    expect(
        await waitFor(() => stateNow().debugState?['phase'] == 'pass'),
        isTrue);
    final r3 = stateNow().debugState!;
    expect((r3['guesser'] as int), 0, reason: 'round 2 starts with the host');
    expect((r3['round'] as int), 2, reason: 'the round must have advanced');
    await tester.tap(find.byKey(const ValueKey('hu_go')));
    await tester.pump();
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('hu_correct')).evaluate().isNotEmpty,
            timeoutMs: 30000),
        isTrue,
        reason: 'the word never showed in round 2');
    // No answer: the clock must close this turn with zero points.
    expect(
        await waitFor(() => stateNow().debugState?['phase'] == 'summary',
            timeoutMs: 40000),
        isTrue,
        reason: 'the clock never closed the empty turn');
    expect((stateNow().debugState!['turnScore'] as int), 0);
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 900)));
    await tester.tap(find.byKey(const ValueKey('hu_next')));
    await tester.pump();

    // ------------------------------------------------------------- turn 4
    expect(
        await waitFor(() => stateNow().debugState?['phase'] == 'pass'),
        isTrue);
    expect((stateNow().debugState!['guesser'] as int), 1);
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('hu_force')).evaluate().isNotEmpty,
            timeoutMs: 60000),
        isTrue,
        reason: 'the host never got the close-turn tool');
    expect(
        await waitFor(() => File('${dir.path}/guest_turn_2.txt').existsSync()),
        isTrue,
        reason: 'the guest never answered in its last turn');
    await tester.tap(find.byKey(const ValueKey('hu_force')));
    await tester.pump();
    expect(
        await waitFor(() => stateNow().debugState?['phase'] == 'summary'),
        isTrue,
        reason: 'the last turn never closed');
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 900)));
    await tester.tap(find.byKey(const ValueKey('hu_next')));
    await tester.pump();

    // --------------------------------------------------------------- over
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('hu_over_title')).evaluate().isNotEmpty),
        isTrue,
        reason: 'the final screen never came');
    final over = stateNow().debugState!;
    final scores = (over['scores'] as List).cast<int>();
    final title =
        (tester.widget(find.byKey(const ValueKey('hu_over_title'))) as Text)
            .data!;
    debugPrint('HOST: over "$title" scores=$scores');
    expect((over['phase'] as String), 'over');
    expect(scores[0], 1, reason: 'the host scored once in turn 1');
    expect(scores[1], 2, reason: 'the guest scored once in each of its turns');
    expect(title, contains('جيست كسب'));
    await capture(tester, 'live_hu_host_over');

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
