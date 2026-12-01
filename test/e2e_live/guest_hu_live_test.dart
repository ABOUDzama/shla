@Timeout(Duration(minutes: 8))
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/heads_up_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, GUEST side, خمّنها.
/// The guest plays its own turns (the word is public, the answer is its own
/// tap) and watches the other turn without an answer button.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live heads-up play-through vs real host', (tester) async {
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
    Map<String, dynamic>? lastState;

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
        {int timeoutMs = 90000, int stepMs = 250}) async {
      final sw = Stopwatch()..start();
      while (sw.elapsedMilliseconds < timeoutMs) {
        await tester
            .runAsync(() => Future.delayed(Duration(milliseconds: stepMs)));
        // A zero-duration pump never advances the fake clock, so the screen's
        // 250ms ticker (the turn clock) would never fire.
        await tester.pump(const Duration(milliseconds: 100));
        if (cond()) return true;
      }
      return false;
    }

    final codeFile = File('/tmp/shla_live_hu/room_code.txt');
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
      socket.socket.on('game_move', (d) {
        if (d is! Map) return;
        final m = d['moveData'] is Map ? d['moveData'] as Map : d;
        if (m['type'] == 'state') lastState = Map<String, dynamic>.from(m);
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
    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'the room never reached 2 seats');
    expect(await waitFor(() => gameSelected), isTrue,
        reason: 'host never selected the game');

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: HeadsUpGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
          minPlayers: 2,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_hu/guest_ready.txt').writeAsStringSync('1');

    int mySeat() {
      final names =
          (lastState?['names'] as List?)?.map((e) => e.toString()).toList();
      if (names == null) return -1;
      return names.indexOf('جيست');
    }

    var myTurns = 0;
    for (var i = 0; i < 8; i++) {
      expect(
          await waitFor(() => lastState?['phase'] == 'pass' ||
              lastState?['phase'] == 'over'),
          isTrue,
          reason: 'the turn never started');
      if (lastState?['phase'] == 'over') break;
      final s = lastState!;
      final mine = mySeat();
      final guesser = s['guesser'] as int;
      debugPrint('GUEST: round ${s['round']} guesser=$guesser mine=$mine '
          'turnSeconds=${s['turnSeconds']}');
      if (guesser == mine) {
        expect(find.byKey(const ValueKey('hu_go')), findsOneWidget,
            reason: 'the guesser must get the start button');
        await tester.tap(find.byKey(const ValueKey('hu_go')));
        await tester.pump();
        expect(
            await waitFor(
                () => find
                    .byKey(const ValueKey('hu_correct'))
                    .evaluate()
                    .isNotEmpty,
                timeoutMs: 40000),
            isTrue,
            reason: 'the word never showed');
        final word = lastState!['word']?.toString();
        expect(word, isNotNull, reason: 'the word is public state');
        expect(find.byKey(const ValueKey('hu_pass')), findsOneWidget);
        debugPrint('GUEST: my word "$word"');
        await tester.tap(find.byKey(const ValueKey('hu_correct')));
        await tester.pump();
        expect(
            await waitFor(() => (lastState!['turnScore'] as int? ?? 0) >= 1),
            isTrue,
            reason: 'my صح never scored');
        myTurns++;
        File('/tmp/shla_live_hu/guest_turn_$myTurns.txt')
            .writeAsStringSync('$word');
      } else {
        expect(find.byKey(const ValueKey('hu_correct')), findsNothing,
            reason: 'only the guesser may answer');
        expect(find.byKey(const ValueKey('hu_go')), findsNothing);
      }
      expect(
          await waitFor(() => lastState?['phase'] == 'summary',
              timeoutMs: 60000),
          isTrue,
          reason: 'the turn never ended');
      final sum = lastState!;
      expect(
          find.byKey(const ValueKey('hu_summary_title')), findsOneWidget);
      debugPrint('GUEST: summary scores=${sum['scores']} '
          'turnScore=${sum['turnScore']}');
      expect((sum['scores'] as List).cast<int>()[mine],
          greaterThanOrEqualTo(guesser == mine ? 1 : 0));
    }

    expect(myTurns, 2, reason: 'the guest should have guessed twice');

    expect(
        await waitFor(() => lastState?['phase'] == 'over', timeoutMs: 90000),
        isTrue,
        reason: 'the final screen never came');
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('hu_over_title')).evaluate().isNotEmpty),
        isTrue,
        reason: 'the guest never rendered the final screen');
    final title =
        (tester.widget(find.byKey(const ValueKey('hu_over_title'))) as Text)
            .data!;
    final scores = (lastState!['scores'] as List).cast<int>();
    debugPrint('GUEST: over "$title" scores=$scores');
    expect(title, contains('جيست كسب'));
    expect(scores[1], 2, reason: 'one point in each of my two turns');
    expect(tester.takeException(), isNull);

    File('/tmp/shla_live_hu/guest_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived');
    debugPrint('GUEST: done');
  });
}
