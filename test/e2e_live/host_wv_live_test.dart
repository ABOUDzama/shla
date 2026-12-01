@Timeout(Duration(minutes: 8))
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'package:shella/games/offline/wavelength_game.dart';
import 'package:shella/games/online/wavelength_game_online.dart';
import 'shot_util.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// A plain socket.io seat: it plays the Psychic when the deal makes it one
/// (sees the target privately, gives one clue) and does nothing else.
class Bot {
  final String name;
  late final io.Socket s;
  String? sid;
  Map<String, dynamic>? state;
  Object? readyKey;
  Object? clueKey;
  Bot(this.name);
}

/// LIVE play-through, HOST side, المؤشر, 4 seats: the real host screen, the
/// real guest screen (second process) and two bot seats. Five rounds take the
/// offline rule set through: a 0-point round with the other team's +1 steal,
/// four 4-point rounds, the catch-up round, and the 10-point finish.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live wavelength play-through vs real guest + bots',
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
    final url = Platform.environment['SHLA_SERVER'] ??
        'https://elshla-production.onrender.com';

    final socket = SocketService();
    String? roomCode;
    List<dynamic> players = [];
    final bots = [Bot('لاعب١'), Bot('لاعب٢')];

    final dir = Directory('/tmp/shla_live_wv');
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
          for (final b in bots) {
            b.s.dispose();
          }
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

    await tester.runAsync(() async {
      for (final b in bots) {
        b.s = io.io(url, <String, dynamic>{
          'transports': ['websocket'],
          'forceNew': true,
          'autoConnect': true,
        });
        b.s.onConnect((_) {
          b.sid = b.s.id;
          b.s.emit('join_room',
              {'roomCode': roomCode, 'playerName': b.name, 'avatar': null});
        });
        b.s.on('game_move', (d) {
          final m = d is Map && d['moveData'] is Map
              ? Map<String, dynamic>.from(d['moveData'] as Map)
              : (d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{});
          if (m['type'] != 'state') return;
          b.state = m;
          final names = (m['names'] as List).cast<String>();
          final seat = names.indexOf(b.name);
          if (seat < 0) return;
          final phase = m['phase'];
          final key = '${m['game']}-${m['round']}';
          void send(Map<String, dynamic> body) => b.s.emit('game_move', {
                'roomCode': roomCode,
                'moveData': {...body, 'sid': b.sid, 'name': b.name, 'seat': seat},
              });
          if (phase == 'pass' && m['psychic'] == seat && b.readyKey != key) {
            b.readyKey = key;
            send({'type': 'psychic_ready'});
          }
          if (phase == 'clue' && m['psychic'] == seat && b.clueKey != key) {
            b.clueKey = key;
            send({'type': 'clue', 'clue': 'قهوة الصبح'});
          }
        });
        await Future.delayed(const Duration(milliseconds: 700));
      }
    });
    expect(await waitFor(() => players.length == 4), isTrue,
        reason: 'bots/guest never joined');

    await tester.runAsync(() async {
      socket.socket
          .emit('select_game', {'roomCode': roomCode, 'gameName': 'wavelength'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(shotApp(WavelengthGameOnline(
      isHost: true,
      roomCode: roomCode!,
      playerName: 'هوست',
      roomPlayers: players,
      minPlayers: 4,
    )));
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);

    WavelengthGameOnlineState stateNow() => tester
        .state<WavelengthGameOnlineState>(find.byType(WavelengthGameOnline));

    await capture(tester, 'live_wv_host_lobby');
    File('${dir.path}/host_ready.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_ready.txt').existsSync()),
        isTrue,
        reason: 'guest never signaled readiness');

    await tester.tap(find.byKey(const ValueKey('wv_start')));
    await tester.pump();

    final guestSeat = players.indexWhere(
        (p) => p is Map && (p['name'] ?? p['playerName']) == 'جيست');
    expect(guestSeat, greaterThan(0), reason: 'guest seat not in the roster');
    debugPrint('HOST: guest seat $guestSeat of ${players.length}');

    var badClueTested = false;
    var lastScores = <int>[0, 1];

    Future<void> playRound({required bool steal, required bool advance}) async {
      // ---------------------------------------------------------- opening
      // A bot psychic clears the pass and clue screens in under a second, so
      // wait for the opening of the round, not for one exact phase.
      expect(
          await waitFor(
              () => const ['pass', 'clue', 'team']
                  .contains(stateNow().debugState?['phase']),
              timeoutMs: 60000),
          isTrue,
          reason: 'the round never opened');
      final s0 = stateNow().debugState!;
      final psychic = s0['psychic'] as int;
      final names = (s0['names'] as List).map((e) => e.toString()).toList();
      final aTurn = s0['teamATurn'] == true;
      final teamA = (s0['teamA'] as List).cast<int>();
      final teamB = (s0['teamB'] as List).cast<int>();
      debugPrint('HOST: round ${s0['round']} phase=${s0['phase']} '
          'psychic=${names[psychic]} ($psychic) A=$teamA B=$teamB turnA=$aTurn');
      expect(s0.containsKey('target'), isFalse,
          reason: 'the opening snapshot must not carry the target');
      if (s0['phase'] != 'team') {
        expect(s0.containsKey('pair'), isFalse,
            reason: 'the card stays private until the clue is in');
      }

      if (psychic == 0) {
        expect(
            await waitFor(() => stateNow().debugState?['phase'] == 'pass',
                timeoutMs: 60000),
            isTrue,
            reason: 'the psychic pass screen never came');
        await capture(tester, 'live_wv_host_pass');
        await tester.tap(find.byKey(const ValueKey('wv_im_psychic')));
        await tester.pump();
        expect(
            await waitFor(() => stateNow().debugState?['phase'] == 'clue',
                timeoutMs: 60000),
            isTrue,
            reason: 'the clue screen never came');
        final sec = stateNow().debugSecret!;
        expect(sec['left'], isNotNull);
        expect(sec['right'], isNotNull);
        final target0 = (sec['target'] as num).toDouble();
        expect(target0, inInclusiveRange(12, 88),
            reason: 'the target must stay inside the dial');
        expect(stateNow().debugState!.containsKey('target'), isFalse,
            reason: 'the clue snapshot must not carry the target');
        if (!badClueTested) {
          badClueTested = true;
          await tester.enterText(find.byKey(const ValueKey('wv_clue_field')),
              'تلميح ${sec['left']}');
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
          debugPrint('HOST: rejected clue "$err"');
        }
        await capture(tester, 'live_wv_host_target');
        await tester.enterText(
            find.byKey(const ValueKey('wv_clue_field')), 'قهوة الصبح');
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('wv_clue_send')));
        await tester.pump();
      }

      // ---------------------------------------------------------- team
      expect(
          await waitFor(() => stateNow().debugState?['phase'] == 'team',
              timeoutMs: 90000),
          isTrue,
          reason: 'the dial screen never came');
      final sT = stateNow().debugState!;
      expect(sT.containsKey('target'), isFalse,
          reason: 'the team snapshot must not carry the target');
      expect(sT['pair'], isNotNull);
      expect(sT['clue'], isNotNull);
      final target = stateNow().debugTarget;
      // A steal round parks the dial far to the RIGHT of the target, so the
      // correct call is شمال and the guess the guest sends is right.
      final dial = steal ? math.min(100.0, target + 15) : target;
      final pts = WavelengthGame.scoreDial(dial, target);
      expect(pts, steal ? 0 : 4);
      stateNow().debugSetDial(dial);
      await tester.pump();
      await capture(tester, 'live_wv_host_dial');
      await tester.tap(find.byKey(const ValueKey('wv_lock')));
      await tester.pump();

      // ---------------------------------------------------------- left/right
      expect(
          await waitFor(() => stateNow().debugState?['phase'] == 'leftright',
              timeoutMs: 60000),
          isTrue,
          reason: 'the left/right screen never came');
      final sL = stateNow().debugState!;
      expect(sL.containsKey('target'), isFalse,
          reason: 'the guess snapshot must not carry the target');
      expect(find.byKey(const ValueKey('wv_left')), findsOneWidget,
          reason: 'the host must be able to record the call');
      await capture(tester, 'live_wv_host_leftright');
      lastScores = List<int>.from(sL['scores'] as List);
      // Give the peer screen time to see the guess stage and call it too (the
      // first call wins; both call شمال).
      await tester.runAsync(() => Future.delayed(const Duration(seconds: 2)));
      await tester.tap(find.byKey(const ValueKey('wv_left')));
      await tester.pump();

      // ---------------------------------------------------------- reveal
      expect(
          await waitFor(() => stateNow().debugState?['phase'] == 'reveal',
              timeoutMs: 60000),
          isTrue,
          reason: 'the reveal never came');
      final sR = stateNow().debugState!;
      expect((sR['lastPts'] as int), pts, reason: 'scoreDial must match');
      expect((sR['target'] as num).toDouble(), target,
          reason: 'the reveal must show the real target');
      final lrPoint = pts < 4; // شمال is always the right call here
      expect(sR['lastLr'], lrPoint);
      expect(sR['lrLeft'], true);
      final exp = [
        aTurn ? lastScores[0] + pts : lastScores[0] + (lrPoint ? 1 : 0),
        aTurn ? lastScores[1] + (lrPoint ? 1 : 0) : lastScores[1] + pts,
      ];
      expect((sR['scores'] as List).cast<int>(), exp,
          reason: 'the +1 steal must go to the team that called it');
      final activeAfter = aTurn ? exp[0] : exp[1];
      final otherAfter = aTurn ? exp[1] : exp[0];
      final catchUp = pts == 4 && activeAfter < otherAfter;
      expect(sR['catchUp'], catchUp,
          reason: 'the catch-up rule must match the offline game');
      final headline =
          (tester.widget(find.byKey(const ValueKey('wv_headline'))) as Text)
              .data!;
      debugPrint('HOST: round ${sR['round']} pts=$pts lr=$lrPoint '
          'scores=$exp catchUp=$catchUp headline="$headline"');
      expect(headline, contains(pts == 4 ? 'في القلب' : 'بره الهدف'));
      await capture(tester, 'live_wv_host_reveal_${sR['round']}');
      lastScores = exp;

      if (advance) {
        // The peer needs a moment on the reveal before the next round.
        await tester.runAsync(() => Future.delayed(const Duration(seconds: 3)));
        await tester.tap(find.byKey(const ValueKey('wv_next')));
        await tester.pump();
      }
    }

    // Round 1 steals, rounds 2-5 land in the heart; round 3 is the catch-up
    // round, round 5 takes the second team to 10.
    await playRound(steal: true, advance: true);
    await playRound(steal: false, advance: true);
    await playRound(steal: false, advance: true);
    await playRound(steal: false, advance: true);
    await playRound(steal: false, advance: false);

    expect(lastScores[1], greaterThanOrEqualTo(10),
        reason: 'five rounds must reach 10, got $lastScores');
    await tester.tap(find.byKey(const ValueKey('wv_next')));
    await tester.pump();
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('wv_over_title')).evaluate().isNotEmpty),
        isTrue,
        reason: 'the final screen never came');
    final title =
        (tester.widget(find.byKey(const ValueKey('wv_over_title'))) as Text)
            .data!;
    final finalScore =
        (tester.widget(find.byKey(const ValueKey('wv_over_score'))) as Text)
            .data!;
    debugPrint('HOST: game over "$title" $finalScore');
    expect(title, contains('الفريق التاني كسب'));
    expect(finalScore, '${lastScores[0]} - ${lastScores[1]}');
    await capture(tester, 'live_wv_host_over');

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
