@Timeout(Duration(minutes: 7))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/offline/undercover_game.dart';
import 'package:shella/games/online/undercover_game_online.dart';
import 'shot_util.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side, أندر كافر.
/// Game 1: real deal + secret vote + tally + win/score check.
/// Game 2: forced roles put Mr. White on the guest's phone, the guest types
/// the civilians' word and the host validates it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live undercover play-through vs real guest',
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

    final dir = Directory('/tmp/shla_live_uc');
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
    });
    expect(socket.isConnected, isTrue, reason: 'no live connection');

    await tester.runAsync(() async {
      socket.socket
          .emit('create_room', {'playerName': 'هوست', 'avatar': null});
      final sw = Stopwatch()..start();
      while (roomCode == null && sw.elapsedMilliseconds < 30000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    });
    expect(roomCode, isNotNull);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket.emit(
          'select_game', {'roomCode': roomCode, 'gameName': 'undercover'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    Widget app({List<String>? roles}) => shotApp(UndercoverGameOnline(
          isHost: true,
          roomCode: roomCode!,
          playerName: 'هوست',
          roomPlayers: players,
          minPlayers: 2,
          debugRoles: roles,
        ));

    await tester.pumpWidget(app());
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);

    File('${dir.path}/host_ready.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_ready.txt').existsSync()),
        isTrue,
        reason: 'guest never signaled readiness');

    await capture(tester, 'live_uc_host_lobby');
    await tester.tap(find.byKey(const ValueKey('uc_start')));
    await tester.pump();

    UndercoverGameOnlineState stateNow() => tester
        .state<UndercoverGameOnlineState>(find.byType(UndercoverGameOnline));

    // ---------------------------------------------------------- game 1
    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('uc_peek')).evaluate().isNotEmpty),
        isTrue,
        reason: 'host card never arrived');
    await tester.tap(find.byKey(const ValueKey('uc_peek')));
    await tester.pump();
    final hostWord =
        (tester.widget(find.byKey(const ValueKey('uc_card_text'))) as Text).data!;
    final civWord = stateNow().debugCivWord!;
    final hostIsCiv = hostWord == civWord;
    debugPrint('HOST: my word=$hostWord civ=$civWord civilian=$hostIsCiv');
    await capture(tester, 'live_uc_host_card');
    final pub = stateNow().debugState!;
    expect(pub.containsKey('civWord'), isFalse,
        reason: 'public deal state must not carry the word');
    expect(pub.containsKey('roles'), isFalse,
        reason: 'public deal state must not carry roles');

    await tester.tap(find.byKey(const ValueKey('uc_ready')));
    await tester.pump();
    final guestWordFile = File('${dir.path}/guest_word_g1.txt');
    expect(await waitFor(() => guestWordFile.existsSync()), isTrue,
        reason: 'guest word never appeared');
    final guestWord = guestWordFile.readAsStringSync().trim();
    final guestIsCiv = guestWord == civWord;
    expect(hostIsCiv != guestIsCiv, isTrue,
        reason: 'a two-player deal must be one civilian and one undercover '
            '(host=$hostWord guest=$guestWord)');

    await tester.tap(find.byKey(const ValueKey('uc_describe')));
    await tester.pump();
    await capture(tester, 'live_uc_host_describe');
    await tester.tap(find.byKey(const ValueKey('uc_to_vote')));
    await tester.pump();

    expect(await waitFor(() => find.byKey(const ValueKey('uc_vote_1')).evaluate().isNotEmpty),
        isTrue,
        reason: 'vote list never showed the guest');
    await tester.tap(find.byKey(const ValueKey('uc_vote_1')));
    await tester.pump();
    expect(find.byKey(const ValueKey('uc_voted')), findsOneWidget,
        reason: 'my vote must be recorded and hidden');
    await capture(tester, 'live_uc_host_voted');

    expect(
        await waitFor(
            () => find.byKey(const ValueKey('uc_over_title')).evaluate().isNotEmpty),
        isTrue,
        reason: 'game 1 never finished');
    final title1 =
        (tester.widget(find.byKey(const ValueKey('uc_over_title'))) as Text).data!;
    final over1 = stateNow().debugState!;
    final scores1 = (over1['scores'] as List).cast<int>();
    final ousted1 = (over1['ousted'] as List).cast<int>();
    debugPrint('HOST: game1 $title1 scores=$scores1 ousted=$ousted1');
    expect(ousted1.length, 1, reason: 'exactly one player is out');
    expect((over1['civWord'] as String), civWord,
        reason: 'the end screen must reveal the real civilian word');
    if (ousted1.first == 1) {
      // the guest was voted out
      if (guestIsCiv) {
        expect(title1, contains('المتسللون'));
        expect(scores1[0], 10, reason: 'undercover scores +10');
        expect(scores1[1], 0);
      } else {
        expect(title1, contains('المدنيون'));
        expect(scores1[0], 2, reason: 'civilian scores +2');
        expect(scores1[1], 0);
      }
    } else {
      if (hostIsCiv) {
        expect(title1, contains('المتسللون'));
        expect(scores1[1], 10);
        expect(scores1[0], 0);
      } else {
        expect(title1, contains('المدنيون'));
        expect(scores1[1], 2);
        expect(scores1[0], 0);
      }
    }
    await capture(tester, 'live_uc_host_over');
    // let the guest read the result before the room resets
    expect(await waitFor(() => File('${dir.path}/guest_saw_g1.txt').existsSync()),
        isTrue,
        reason: 'guest never confirmed seeing the game 1 result');

    // rematch back to the lobby
    await tester.tap(find.byKey(const ValueKey('uc_again')));
    await tester.pump();
    expect(await waitFor(() => find.byKey(const ValueKey('uc_start')).evaluate().isNotEmpty),
        isTrue,
        reason: 'rematch never returned to the lobby');

    // ---------------------------------------------------------- game 2
    // Forced layout: host civilian, guest Mr. White.
    await tester.pumpWidget(app(roles: [
      UndercoverGame.civilian,
      UndercoverGame.mrWhite,
    ]));
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    await tester.tap(find.byKey(const ValueKey('uc_start')));
    await tester.pump();

    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('uc_peek')).evaluate().isNotEmpty),
        isTrue,
        reason: 'game 2 card never arrived');
    await tester.tap(find.byKey(const ValueKey('uc_peek')));
    await tester.pump();
    final word2 =
        (tester.widget(find.byKey(const ValueKey('uc_card_text'))) as Text).data!;
    final civ2 = stateNow().debugCivWord!;
    expect(word2, civ2, reason: 'the forced civilian must see the civilian word');
    await tester.tap(find.byKey(const ValueKey('uc_ready')));
    await tester.pump();

    final whiteFile = File('${dir.path}/guest_word_g2.txt');
    expect(await waitFor(() => whiteFile.existsSync()), isTrue,
        reason: 'guest word (game 2) never appeared');
    expect(whiteFile.readAsStringSync().trim(), 'WHITE',
        reason: 'the forced Mr. White must get no word');

    await tester.tap(find.byKey(const ValueKey('uc_describe')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('uc_to_vote')));
    await tester.pump();
    expect(await waitFor(() => find.byKey(const ValueKey('uc_vote_1')).evaluate().isNotEmpty),
        isTrue);
    await tester.tap(find.byKey(const ValueKey('uc_vote_1')));
    await tester.pump();
    // the guest stays silent, so the host tallies by hand
    await tester.tap(find.byKey(const ValueKey('uc_tally')));
    await tester.pump();

    expect(
        await waitFor(() => find
            .byKey(const ValueKey('uc_white_title'))
            .evaluate()
            .isNotEmpty),
        isTrue,
        reason: 'Mr. White was never revealed');
    expect(find.byKey(const ValueKey('uc_guess_field')), findsNothing,
        reason: 'only the ousted Mr. White gets the guess box');
    await capture(tester, 'live_uc_host_white');
    File('${dir.path}/civ_word.txt').writeAsStringSync(civ2);
    debugPrint('HOST: waiting for the guest guess (word $civ2)');

    expect(
        await waitFor(
            () => find.byKey(const ValueKey('uc_over_title')).evaluate().isNotEmpty,
            timeoutMs: 120000),
        isTrue,
        reason: 'game 2 never finished');
    final title2 =
        (tester.widget(find.byKey(const ValueKey('uc_over_title'))) as Text).data!;
    final over2 = stateNow().debugState!;
    final scores2 = (over2['scores'] as List).cast<int>();
    debugPrint('HOST: game2 $title2 scores=$scores2');
    expect(title2, contains('مستر وايت خمّن الكلمة'));
    expect(scores2[1], 6, reason: 'Mr. White scores +6 for cracking the word');
    expect(scores2[0], 0);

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
