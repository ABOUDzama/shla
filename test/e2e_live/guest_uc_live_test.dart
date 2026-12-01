@Timeout(Duration(minutes: 7))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/undercover_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, GUEST side, أندر كافر.
/// Game 1: my secret word, my secret vote, then the score must match my role.
/// Game 2: I am Mr. White, type the civilians' word and win the +6.
/// Also verifies live that no public broadcast ever carries a word or role.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live undercover play-through vs real host',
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
    final leaks = <String>[];
    var statesSeen = 0;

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

    final codeFile = File('/tmp/shla_live_uc/room_code.txt');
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
      // Watch the raw broadcast: no word and no role may ride a public state
      // while the game is running.
      socket.socket.on('game_move', (d) {
        if (d is! Map) return;
        final m = d['moveData'] is Map ? d['moveData'] as Map : d;
        if (m['type'] == 'state') {
          statesSeen++;
          final phase = m['phase'];
          if (phase == 'deal' || phase == 'play' || phase == 'vote') {
            if (m.containsKey('civWord') ||
                m.containsKey('roles') ||
                m.containsKey('word') ||
                m.containsKey('reveal')) {
              leaks.add('$phase state leaked: ${m.keys.toList()}');
            }
          }
          if (phase == 'mrwhite' && m.containsKey('civWord')) {
            leaks.add('mrwhite state leaked the word');
          }
        }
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
        home: UndercoverGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
          minPlayers: 2,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_uc/guest_ready.txt').writeAsStringSync('1');

    UndercoverGameOnlineState stateNow() => tester
        .state<UndercoverGameOnlineState>(find.byType(UndercoverGameOnline));

    // ---------------------------------------------------------- game 1
    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('uc_peek')).evaluate().isNotEmpty),
        isTrue,
        reason: 'guest card never arrived');
    await tester.tap(find.byKey(const ValueKey('uc_peek')));
    await tester.pump();
    final myWord =
        (tester.widget(find.byKey(const ValueKey('uc_card_text'))) as Text).data!;
    debugPrint('GUEST: my word=$myWord');
    File('/tmp/shla_live_uc/guest_word_g1.txt').writeAsStringSync(myWord);
    await tester.tap(find.byKey(const ValueKey('uc_ready')));
    await tester.pump();

    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('uc_vote_0')).evaluate().isNotEmpty),
        isTrue,
        reason: 'voting never opened');
    await tester.tap(find.byKey(const ValueKey('uc_vote_0')));
    await tester.pump();
    expect(await waitFor(() => find.byKey(const ValueKey('uc_voted')).evaluate().isNotEmpty),
        isTrue,
        reason: 'my vote was not recorded');

    expect(
        await waitFor(
            () => find.byKey(const ValueKey('uc_over_title')).evaluate().isNotEmpty),
        isTrue,
        reason: 'game 1 never finished');
    final title1 =
        (tester.widget(find.byKey(const ValueKey('uc_over_title'))) as Text).data!;
    final over1 = stateNow().debugState!;
    final civ1 = (over1['civWord'] as String);
    final scores1 = (over1['scores'] as List).cast<int>();
    final iAmCiv = myWord == civ1;
    final side = over1['winnerSide']?.toString();
    debugPrint('GUEST: game1 $title1 civ=$civ1 scores=$scores1 '
        'civilian=$iAmCiv side=$side');
    expect(side, anyOf('civilians', 'infiltrators'));
    if (side == 'civilians') {
      expect(title1, contains('المدنيون'));
      expect(scores1[0] + scores1[1], 2, reason: 'only civilians score, +2');
      expect(scores1[1], iAmCiv ? 2 : 0);
    } else {
      expect(title1, contains('المتسللون'));
      expect(scores1[0] + scores1[1], 10, reason: 'only the undercover scores, +10');
      expect(scores1[1], iAmCiv ? 0 : 10);
    }
    File('/tmp/shla_live_uc/guest_saw_g1.txt').writeAsStringSync('1');

    // ---------------------------------------------------------- game 2
    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('uc_peek')).evaluate().isNotEmpty),
        isTrue,
        reason: 'game 2 card never arrived');
    await tester.tap(find.byKey(const ValueKey('uc_peek')));
    await tester.pump();
    final card2 =
        (tester.widget(find.byKey(const ValueKey('uc_card_text'))) as Text).data!;
    expect(card2, contains('مستر وايت'),
        reason: 'the forced Mr. White must get no word, got "$card2"');
    File('/tmp/shla_live_uc/guest_word_g2.txt').writeAsStringSync('WHITE');
    await tester.tap(find.byKey(const ValueKey('uc_ready')));
    await tester.pump();

    expect(
        await waitFor(
            () => find.byKey(const ValueKey('uc_white_title')).evaluate().isNotEmpty,
            timeoutMs: 120000),
        isTrue,
        reason: 'Mr. White was never revealed');
    expect(find.byKey(const ValueKey('uc_guess_field')), findsOneWidget,
        reason: 'the ousted Mr. White must get the guess box');
    final civFile = File('/tmp/shla_live_uc/civ_word.txt');
    expect(await waitFor(() => civFile.existsSync(), timeoutMs: 120000), isTrue,
        reason: 'host never wrote the civilian word');
    final civWord = civFile.readAsStringSync().trim();
    await tester.enterText(
        find.byKey(const ValueKey('uc_guess_field')), civWord);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('uc_guess_btn')));
    await tester.pump();

    expect(
        await waitFor(
            () => find.byKey(const ValueKey('uc_over_title')).evaluate().isNotEmpty),
        isTrue,
        reason: 'game 2 never finished');
    final title2 =
        (tester.widget(find.byKey(const ValueKey('uc_over_title'))) as Text).data!;
    final over2 = stateNow().debugState!;
    final scores2 = (over2['scores'] as List).cast<int>();
    debugPrint('GUEST: game2 $title2 scores=$scores2');
    expect(title2, contains('مستر وايت خمّن الكلمة'));
    expect(scores2[1], 6, reason: 'cracking the word scores Mr. White +6');
    expect(scores2[0], 0);

    File('/tmp/shla_live_uc/guest_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived');
    expect(tester.takeException(), isNull);

    expect(statesSeen, greaterThan(0), reason: 'never observed a public state');
    expect(leaks, isEmpty, reason: leaks.join('; '));
    debugPrint('GUEST: done');
  });
}
