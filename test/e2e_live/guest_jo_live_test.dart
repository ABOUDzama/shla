@Timeout(Duration(minutes: 8))
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/just_one_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE كلمة واحدة, GUEST side, 4 seats (real host + this real guest screen +
/// two bots in the host process).
///   turn 1 - the guest gives a clue and never sees a guess box.
///   turn 2 - the guest guesses: it must NOT be sent the mystery, and it types
///            the word the host wrote out (the host process is the oracle).
///   turn 3 - the guest gives a clue again, then the final screen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live just-one play-through vs real host', (tester) async {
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
    String? mySecret;
    final secretTurns = <int>{};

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
        // A zero-duration pump never advances the fake clock.
        await tester.pump(const Duration(milliseconds: 100));
        if (cond()) return true;
      }
      return false;
    }

    final codeFile = File('/tmp/shla_live_jo/room_code.txt');
    expect(await waitFor(() => codeFile.existsSync(), timeoutMs: 120000), isTrue,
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
        if (m['type'] == 'secret') {
          secretTurns.add(m['turn'] as int? ?? -1);
          mySecret = m['mystery']?.toString();
        }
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
    expect(await waitFor(() => players.length == 4), isTrue,
        reason: 'the room never reached 4 seats');
    expect(await waitFor(() => gameSelected), isTrue,
        reason: 'host never selected the game');

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: JustOneGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
          debugCards: 3,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_jo/guest_ready.txt').writeAsStringSync('1');

    Map<String, dynamic> st() => lastState!;
    int mySeat() {
      final names =
          (lastState?['names'] as List?)?.map((e) => e.toString()).toList();
      if (names == null) return -1;
      return names.indexOf('جيست');
    }

    Future<void> sendClue(String text) async {
      await tester.enterText(find.byKey(const ValueKey('jo_clue_field')), text);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('jo_clue_send')));
      await tester.pump();
    }

    // ------------------------------------------------------------- turn 1
    expect(await waitFor(() => lastState?['phase'] == 'clue'), isTrue,
        reason: 'the clue phase never started');
    expect(mySeat(), 1, reason: 'the guest must hold seat 1');
    expect((st()['guesser'] as int), 0, reason: 'the host guesses first');
    expect(
        await waitFor(() => find.byKey(const ValueKey('jo_mystery')).evaluate().isNotEmpty),
        isTrue,
        reason: 'the clue-giver must be sent the mystery');
    expect(mySecret, isNotNull);
    debugPrint('GUEST: turn 1 mystery "$mySecret"');

    // A two-word clue is refused on this phone, before the wire.
    await sendClue('صوت عالي');
    expect(find.byKey(const ValueKey('jo_clue_error')), findsOneWidget,
        reason: 'a two-word clue must be refused');
    await sendClue('صوت');
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('jo_submitted')).evaluate().isNotEmpty),
        isTrue,
        reason: 'the guest clue never landed');

    expect(await waitFor(() => lastState?['phase'] == 'compare'), isTrue,
        reason: 'the comparison never ran');
    expect(find.byKey(const ValueKey('jo_compare_title')), findsOneWidget);
    expect(find.byKey(const ValueKey('jo_to_guess')), findsNothing,
        reason: 'only the host moves the table to guessing');
    final canc = (st()['cancelled'] as List).map((e) => Map.from(e as Map)).toList();
    debugPrint('GUEST: turn 1 kept=${st()['kept']} cancelled=$canc');
    expect(canc.any((c) => c['seat'] == '${mySeat()}'), isTrue,
        reason: 'my duplicate clue must be cancelled');

    expect(await waitFor(() => lastState?['phase'] == 'guess'), isTrue);
    expect(find.byKey(const ValueKey('jo_guess_field')), findsNothing,
        reason: 'only the guesser types the guess');
    expect(await waitFor(() => lastState?['phase'] == 'turnEnd'), isTrue,
        reason: 'the host never guessed');
    expect(st()['lastResult'], 'correct');
    expect((st()['won'] as int), 1);

    // ------------------------------------------------------------- turn 2
    expect(
        await waitFor(() => lastState?['phase'] == 'clue' && (lastState?['turn'] as int? ?? -1) == 1),
        isTrue,
        reason: 'turn 2 never started');
    expect((st()['guesser'] as int), 1, reason: 'the guest guesses turn 2');
    expect(find.byKey(const ValueKey('jo_blind')), findsOneWidget,
        reason: 'the guesser is told to look away');
    expect(find.byKey(const ValueKey('jo_mystery')), findsNothing,
        reason: 'the guesser must never see the word');
    expect(secretTurns.contains(0), isTrue,
        reason: 'turn 1 sent this seat its mystery');
    expect(secretTurns.contains(1), isFalse,
        reason: 'the guesser is never sent the mystery');

    expect(await waitFor(() => lastState?['phase'] == 'compare'), isTrue);
    expect(await waitFor(() => lastState?['phase'] == 'guess', timeoutMs: 60000), isTrue,
        reason: 'the host never opened guessing');
    final kept = (st()['kept'] as List).map((e) => Map.from(e as Map)).toList();
    debugPrint('GUEST: turn 2 clues $kept');
    expect(kept.length, 1);
    expect(kept.first['text'], 'ليل');

    final mysteryFile = File('/tmp/shla_live_jo/mystery_1.txt');
    expect(await waitFor(() => mysteryFile.existsSync(), timeoutMs: 60000), isTrue,
        reason: 'the host never wrote the turn 2 word');
    final mystery = mysteryFile.readAsStringSync().trim();
    debugPrint('GUEST: guessing "$mystery"');
    await tester.enterText(
        find.byKey(const ValueKey('jo_guess_field')), mystery);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('jo_guess_send')));
    await tester.pump();
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('jo_result')).evaluate().isNotEmpty),
        isTrue,
        reason: 'the result screen never came');
    expect(st()['lastResult'], 'correct', reason: 'my guess must score');
    expect((st()['won'] as int), 2);

    // ------------------------------------------------------------- turn 3
    expect(
        await waitFor(() => lastState?['phase'] == 'clue' && (lastState?['turn'] as int? ?? -1) == 2),
        isTrue,
        reason: 'turn 3 never started');
    expect((st()['guesser'] as int), 2, reason: 'bot1 guesses turn 3');
    expect(
        await waitFor(() => find.byKey(const ValueKey('jo_mystery')).evaluate().isNotEmpty),
        isTrue,
        reason: 'the clue-giver must get turn 3\'s mystery');
    await sendClue('ظل');
    expect(await waitFor(() => lastState?['phase'] == 'compare'), isTrue);
    expect(await waitFor(() => lastState?['phase'] == 'turnEnd', timeoutMs: 60000), isTrue,
        reason: 'the bot never skipped');
    expect(st()['lastResult'], 'skip');

    // --------------------------------------------------------------- over
    expect(await waitFor(() => lastState?['phase'] == 'over', timeoutMs: 60000), isTrue,
        reason: 'the final screen never came');
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('jo_over_score')).evaluate().isNotEmpty),
        isTrue,
        reason: 'the guest never rendered the final screen');
    final scoreText =
        (tester.widget(find.byKey(const ValueKey('jo_over_score'))) as Text).data!;
    final ratingText =
        (tester.widget(find.byKey(const ValueKey('jo_over_title'))) as Text).data!;
    final personal = Map<String, dynamic>.from(st()['personalWins'] as Map);
    debugPrint('GUEST: over "$scoreText" rating="$ratingText" personal=$personal');
    expect(scoreText, '2 / 3');
    expect(ratingText, 'جربوا تاني.. وتاني! 😅');
    expect(personal['جيست'], 1);
    expect(personal['هوست'], 1);
    expect(secretTurns.contains(2), isTrue,
        reason: 'turn 3 sent this seat its mystery');
    expect(secretTurns.contains(1), isFalse,
        reason: 'the guesser was never sent the mystery');
    expect(tester.takeException(), isNull);

    File('/tmp/shla_live_jo/guest_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived');
    debugPrint('GUEST: done');
  });
}
