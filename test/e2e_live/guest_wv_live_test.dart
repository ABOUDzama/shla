@Timeout(Duration(minutes: 8))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/offline/wavelength_game.dart';
import 'package:shella/games/online/wavelength_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, GUEST side, المؤشر.
/// Plays whatever seat the deal gives it: the Psychic's private target, the
/// clue (rejected once when it holds a card word), and the شمال call from the
/// guessing team. Asserts live that no public broadcast ever carries the
/// target before the reveal, and that a secret reaches only the Psychic.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live wavelength play-through vs real host',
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
    var secretsSeen = 0;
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
        await tester.pump();
        if (cond()) return true;
      }
      return false;
    }

    final codeFile = File('/tmp/shla_live_wv/room_code.txt');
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
          lastState = Map<String, dynamic>.from(m);
          final phase = m['phase'];
          if (m.containsKey('target') && phase != 'reveal' && phase != 'over') {
            leaks.add('$phase state leaked the target: ${m.keys.toList()}');
          }
          if (m.containsKey('pair') && (phase == 'pass' || phase == 'clue')) {
            leaks.add('$phase state leaked the card: ${m.keys.toList()}');
          }
        }
        if (m['type'] == 'secret') {
          secretsSeen++;
          final names =
              (lastState?['names'] as List?)?.map((e) => e.toString()).toList();
          final psychic = lastState?['psychic'];
          final mySeat = names == null ? -1 : names.indexOf('جيست');
          if (psychic == null || mySeat != psychic) {
            leaks.add('a secret reached a seat that is not the psychic '
                '(seat $mySeat, psychic $psychic)');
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
        reason: 'the room never reached 4 seats');
    expect(await waitFor(() => gameSelected), isTrue,
        reason: 'host never selected the game');

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: WavelengthGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
          minPlayers: 4,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_wv/guest_ready.txt').writeAsStringSync('1');

    WavelengthGameOnlineState stateNow() => tester
        .state<WavelengthGameOnlineState>(find.byType(WavelengthGameOnline));

    Future<bool> waitPhase(Set<String> phases) =>
        waitFor(() => phases.contains(lastState?['phase']));

    int mySeat() {
      final names =
          (lastState?['names'] as List?)?.map((e) => e.toString()).toList();
      if (names == null) return -1;
      return names.indexOf('جيست');
    }

    var badClueTested = false;
    var roundsPlayed = 0;

    for (var r = 0; r < 6; r++) {
      // ---------------------------------------------------------- opening
      // A bot psychic clears the pass and clue screens in under a second, so
      // wait for the opening of the round, not for one exact phase.
      expect(
          await waitFor(() => const ['pass', 'clue', 'team']
                  .contains(lastState?['phase']) ||
              lastState?['phase'] == 'over'),
          isTrue,
          reason: 'the round never started');
      if (lastState?['phase'] == 'over') break;
      final s0 = lastState!;
      final seat = mySeat();
      final psychic = s0['psychic'] as int;
      final names = (s0['names'] as List).map((e) => e.toString()).toList();
      debugPrint('GUEST: round ${s0['round']} phase=${s0['phase']} '
          'psychic=${names[psychic]} ($psychic) mySeat=$seat '
          'turnA=${s0['teamATurn']}');
      if (psychic == seat) {
        // The round waits for the psychic, so the pass screen must be up.
        expect(lastState!['phase'], 'pass',
            reason: 'the round cannot move on without the psychic');
        expect(find.byKey(const ValueKey('wv_im_psychic')), findsOneWidget,
            reason: 'the psychic must get the start button');
        await tester.tap(find.byKey(const ValueKey('wv_im_psychic')));
        await tester.pump();
        expect(await waitPhase({'clue'}), isTrue,
            reason: 'the clue stage never came');
        expect(
            await waitFor(() => find
                .byKey(const ValueKey('wv_clue_field'))
                .evaluate()
                .isNotEmpty),
            isTrue,
            reason: 'the clue box never opened');
        expect(
            await waitFor(() {
              final sec = stateNow().debugSecret;
              return sec != null &&
                  sec['game'] == lastState!['game'] &&
                  sec['round'] == lastState!['round'];
            }),
            isTrue,
            reason: 'the private target never reached the psychic');
        final sec = stateNow().debugSecret!;
        final left = sec['left'] as String;
        final right = sec['right'] as String;
        final target = (sec['target'] as num).toDouble();
        expect(target, inInclusiveRange(12, 88));
        expect(left, isNotEmpty);
        expect(right, isNotEmpty);
        debugPrint('GUEST: my card "$left / $right" target=$target');
        File('/tmp/shla_live_wv/guest_secret_${s0['round']}.txt')
            .writeAsStringSync('$left / $right / $target');
        if (!badClueTested) {
          badClueTested = true;
          await tester.enterText(
              find.byKey(const ValueKey('wv_clue_field')), 'تلميح $right');
          await tester.pump();
          await tester.tap(find.byKey(const ValueKey('wv_clue_send')));
          await tester.pump();
          expect(
              await waitFor(() => find
                  .byKey(const ValueKey('wv_clue_error'))
                  .evaluate()
                  .isNotEmpty),
              isTrue,
              reason: 'a clue holding a card word must be rejected');
          final err = (tester
                  .widget(find.byKey(const ValueKey('wv_clue_error'))) as Text)
              .data!;
          expect(err, contains('ميفهش'));
          debugPrint('GUEST: rejected clue "$err"');
        }
        await tester.enterText(
            find.byKey(const ValueKey('wv_clue_field')), 'قهوة الصبح');
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('wv_clue_send')));
        await tester.pump();
      }

      // ---------------------------------------------------------- team
      expect(await waitPhase({'team', 'leftright', 'reveal', 'over'}), isTrue,
          reason: 'the dial stage never came');
      if (lastState!['phase'] == 'team') {
        expect(lastState!.containsKey('target'), isFalse,
            reason: 'the dial snapshot must not carry the target');
        expect(find.byKey(const ValueKey('wv_clue_chip')), findsOneWidget,
            reason: 'the clue must be public once the dial opens');
        final chip =
            (tester.widget(find.byKey(const ValueKey('wv_clue_chip'))) as Text)
                .data!;
        expect(chip, contains('قهوة الصبح'));
      }

      // ---------------------------------------------------------- left/right
      expect(await waitPhase({'leftright', 'reveal', 'over'}), isTrue,
          reason: 'the guess stage never came');
      if (lastState!['phase'] == 'leftright') {
        final sL = lastState!;
        final other = ((sL['teamATurn'] == true ? sL['teamB'] : sL['teamA'])
                as List)
            .cast<int>();
        if (other.contains(seat)) {
          expect(find.byKey(const ValueKey('wv_left')), findsOneWidget,
              reason: 'the guessing team must get the شمال button');
          expect(find.byKey(const ValueKey('wv_right')), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('wv_left')));
          await tester.pump();
          debugPrint('GUEST: called شمال');
        } else {
          expect(find.byKey(const ValueKey('wv_left')), findsNothing,
              reason: 'the playing team must not call left/right');
        }
      }

      // ---------------------------------------------------------- reveal
      expect(await waitPhase({'reveal', 'over'}), isTrue,
          reason: 'the reveal never came');
      final sR = lastState!;
      final dial = (sR['dial'] as num).toDouble();
      final target = (sR['target'] as num).toDouble();
      final pts = WavelengthGame.scoreDial(dial, target);
      expect(sR['lastPts'], pts,
          reason: 'the published score must match scoreDial($dial, $target)');
      debugPrint('GUEST: reveal round ${sR['round']} pts=$pts '
          'dial=$dial target=$target scores=${sR['scores']} '
          'catchUp=${sR['catchUp']}');
      final scores = (sR['scores'] as List).cast<int>();
      expect(scores[0] >= 0 && scores[1] >= 0, isTrue);
      roundsPlayed++;
    }

    expect(roundsPlayed, greaterThanOrEqualTo(4),
        reason: 'the guest only saw $roundsPlayed rounds');

    // ------------------------------------------------------------- over
    expect(
        await waitFor(() => lastState?['phase'] == 'over', timeoutMs: 90000),
        isTrue,
        reason: 'the final screen never came');
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('wv_over_title')).evaluate().isNotEmpty),
        isTrue,
        reason: 'the guest never rendered the final screen');
    final title =
        (tester.widget(find.byKey(const ValueKey('wv_over_title'))) as Text)
            .data!;
    final finalScore =
        (tester.widget(find.byKey(const ValueKey('wv_over_score'))) as Text)
            .data!;
    debugPrint('GUEST: game over "$title" $finalScore');
    expect(title, contains('كسب'));
    final scores = (lastState!['scores'] as List).cast<int>();
    expect(finalScore, '${scores[0]} - ${scores[1]}');
    expect(scores[0] >= 10 || scores[1] >= 10, isTrue,
        reason: 'the game ended before 10');

    File('/tmp/shla_live_wv/guest_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived');
    expect(tester.takeException(), isNull);

    expect(statesSeen, greaterThan(0), reason: 'never observed a public state');
    debugPrint('GUEST: states=$statesSeen secrets=$secretsSeen');
    expect(leaks, isEmpty, reason: leaks.join('; '));
    debugPrint('GUEST: done');
  });
}
