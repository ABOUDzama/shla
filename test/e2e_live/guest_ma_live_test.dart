@Timeout(Duration(minutes: 8))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/mafia_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE play-through, GUEST side, مافيا, 4 seats (host screen + my screen +
/// two bots). Game 1: I am a villager and the mafia kills me at night, the
/// village still wins the day vote. Game 2: I am the mafia, I stay silent on
/// night 1, a villager is voted out, and I win on night 2.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live mafia play-through vs real host + bots',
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

    final codeFile = File('/tmp/shla_live_ma/room_code.txt');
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
        if (m['type'] == 'state') {
          statesSeen++;
          if (m['phase'] != 'over' &&
              (m.containsKey('roles') ||
                  m.containsKey('role') ||
                  m.containsKey('mafiaVotes') ||
                  m.containsKey('protected'))) {
            leaks.add('${m['phase']} state leaked: ${m.keys.toList()}');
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
    expect(await waitFor(() => players.length == 4), isTrue,
        reason: 'the room never filled to 4 seats');
    expect(await waitFor(() => gameSelected), isTrue,
        reason: 'host never selected the game');

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: MafiaGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
          minPlayers: 4,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_ma/guest_ready.txt').writeAsStringSync('1');

    MafiaGameOnlineState stateNow() =>
        tester.state<MafiaGameOnlineState>(find.byType(MafiaGameOnline));
    // Seat order follows join order, so find my own seat in the state.
    int mySeatIn(Map<String, dynamic> s) =>
        (s['names'] as List).indexOf('جيست');

    // ---------------------------------------------------------- game 1
    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_peek')).evaluate().isNotEmpty),
        isTrue,
        reason: 'guest role card never arrived');
    await tester.tap(find.byKey(const ValueKey('mafia_peek')));
    await tester.pump();
    final card1 =
        (tester.widget(find.byKey(const ValueKey('mafia_card'))) as Text).data!;
    debugPrint('GUEST: my role "$card1"');
    expect(card1, contains('من المدنيين'));
    File('/tmp/shla_live_ma/guest_role_g1.txt').writeAsStringSync(card1);
    await tester.tap(find.byKey(const ValueKey('mafia_ready')));
    await tester.pump();

    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_act_done')).evaluate().isNotEmpty),
        isTrue,
        reason: 'night never started for the villager');
    expect(find.byKey(const ValueKey('mafia_target_0')), findsNothing,
        reason: 'a villager has no night target');
    await tester.tap(find.byKey(const ValueKey('mafia_act_done')));
    await tester.pump();

    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_dawn')).evaluate().isNotEmpty),
        isTrue,
        reason: 'dawn never came');
    final dawn1 =
        (tester.widget(find.byKey(const ValueKey('mafia_dawn'))) as Text).data!;
    debugPrint('GUEST: dawn1 "$dawn1"');
    expect(dawn1, contains('المافيا أخدت جيست'),
        reason: 'the mafia host killed me');
    // dead players watch the vote
    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_wait')).evaluate().isNotEmpty),
        isTrue,
        reason: 'a dead player must not get the ballot');

    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_over_title')).evaluate().isNotEmpty),
        isTrue,
        reason: 'game 1 never finished');
    final title1 = (tester.widget(find.byKey(const ValueKey('mafia_over_title')))
            as Text)
        .data!;
    final over1 = stateNow().debugState!;
    final scores1 = (over1['scores'] as List).cast<int>();
    debugPrint('GUEST: game1 $title1 scores=$scores1');
    expect(title1, contains('المدنيون كسبوا'));
    expect(scores1[0], 0, reason: 'the mafia host lost');
    expect(scores1[mySeatIn(over1)], 3, reason: 'a winning villager scores +3');
    File('/tmp/shla_live_ma/guest_saw_g1.txt').writeAsStringSync('1');

    // ---------------------------------------------------------- game 2
    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_peek')).evaluate().isNotEmpty),
        isTrue,
        reason: 'game 2 role card never arrived');
    await tester.tap(find.byKey(const ValueKey('mafia_peek')));
    await tester.pump();
    final card2 =
        (tester.widget(find.byKey(const ValueKey('mafia_card'))) as Text).data!;
    debugPrint('GUEST: my role "$card2"');
    expect(card2, contains('مافيا'));
    File('/tmp/shla_live_ma/guest_role_g2.txt').writeAsStringSync(card2);
    await tester.tap(find.byKey(const ValueKey('mafia_ready')));
    await tester.pump();

    // Night 1: stay silent so the night passes with no victim.
    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_target_0')).evaluate().isNotEmpty),
        isTrue,
        reason: 'the mafia never got the victim list');
    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_dawn')).evaluate().isNotEmpty),
        isTrue,
        reason: 'dawn never came');
    final dawn2 =
        (tester.widget(find.byKey(const ValueKey('mafia_dawn'))) as Text).data!;
    expect(dawn2, contains('عدّت بسلام'));

    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_vote_0')).evaluate().isNotEmpty),
        isTrue,
        reason: 'the vote never opened');
    await tester.tap(find.byKey(const ValueKey('mafia_vote_0')));
    await tester.pump();
    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_elim_name')).evaluate().isNotEmpty),
        isTrue,
        reason: 'elimination screen never came');
    final elim =
        (tester.widget(find.byKey(const ValueKey('mafia_elim_name'))) as Text)
            .data!;
    final elimRole =
        (tester.widget(find.byKey(const ValueKey('mafia_elim_role'))) as Text)
            .data!;
    debugPrint('GUEST: eliminated "$elim" / "$elimRole"');
    expect(elim, 'هوست');
    expect(elimRole, contains('من المدنيين'));

    // Night 2: kill a villager and win on parity. Seat order depends on join
    // order, so take whatever target the screen offers.
    final anyTarget = find.byWidgetPredicate((w) =>
        w.key is ValueKey<String> &&
        (w.key as ValueKey<String>).value.startsWith('mafia_target_'));
    expect(await waitFor(() => anyTarget.evaluate().isNotEmpty), isTrue,
        reason: 'night 2 never started for the mafia');
    expect((stateNow().debugState!['day'] as int), 2);
    await tester.tap(anyTarget.first);
    await tester.pump();
    File('/tmp/shla_live_ma/guest_killed.txt').writeAsStringSync('1');

    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_over_title')).evaluate().isNotEmpty),
        isTrue,
        reason: 'game 2 never finished');
    final title2 = (tester.widget(find.byKey(const ValueKey('mafia_over_title')))
            as Text)
        .data!;
    final over2 = stateNow().debugState!;
    final scores2 = (over2['scores'] as List).cast<int>();
    debugPrint('GUEST: game2 $title2 scores=$scores2');
    expect(title2, contains('المافيا كسبت'));
    expect(scores2[mySeatIn(over2)], 3, reason: 'the winning mafia scores +3');
    expect(scores2[0], 0);

    File('/tmp/shla_live_ma/guest_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived');
    expect(tester.takeException(), isNull);

    expect(statesSeen, greaterThan(0), reason: 'never observed a public state');
    expect(leaks, isEmpty, reason: leaks.join('; '));
    debugPrint('GUEST: done');
  });
}
