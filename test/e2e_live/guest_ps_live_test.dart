@Timeout(Duration(minutes: 8))
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/psych_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE أقنعهم, GUEST side, 3 seats (real host + this real guest screen + one
/// bot in the host process). The guest is refused twice - once for typing the
/// real answer, once for repeating the host's lie - then gets in, votes, and
/// watches the reveal and the scoreboard.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live psych play-through vs real host', (tester) async {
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
    String? myLie;
    final seenStates = <Map<String, dynamic>>[];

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
        await tester.pump(const Duration(milliseconds: 100));
        if (cond()) return true;
      }
      return false;
    }

    final codeFile = File('/tmp/shla_live_ps/room_code.txt');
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
        if (m['type'] == 'own') myLie = m['text']?.toString();
        if (m['type'] == 'state') {
          lastState = Map<String, dynamic>.from(m);
          seenStates.add(lastState!);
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
    expect(await waitFor(() => players.length == 3), isTrue,
        reason: 'the room never reached 3 seats');
    expect(await waitFor(() => gameSelected), isTrue,
        reason: 'host never selected the game');

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: PsychGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
          debugRounds: 1,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_ps/guest_ready.txt').writeAsStringSync('1');

    Map<String, dynamic> st() => lastState!;
    int mySeat() {
      final names =
          (lastState?['names'] as List?)?.map((e) => e.toString()).toList();
      if (names == null) return -1;
      return names.indexOf('جيست');
    }

    Future<void> sendLie(String text) async {
      await tester.enterText(find.byKey(const ValueKey('ps_lie_field')), text);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ps_lie_send')));
      await tester.pump();
    }

    // ---------------------------------------------------------------- lies
    expect(await waitFor(() => lastState?['phase'] == 'lie'), isTrue,
        reason: 'the lie phase never started');
    expect(mySeat(), 1, reason: 'the guest must hold seat 1');
    expect(find.byKey(const ValueKey('ps_question')), findsOneWidget,
        reason: 'the question is public');
    final truthFile = File('/tmp/shla_live_ps/truth.txt');
    expect(await waitFor(() => truthFile.existsSync(), timeoutMs: 60000), isTrue,
        reason: 'the host never wrote the truth');
    final truth = truthFile.readAsStringSync().trim();
    debugPrint('GUEST: question "${st()['question']}" truth "$truth"');

    await sendLie(truth);
    expect(
        await waitFor(() => find
            .byKey(const ValueKey('ps_lie_error'))
            .evaluate()
            .isNotEmpty),
        isTrue,
        reason: 'the truth must be refused');
    expect(
        (tester.widget(find.byKey(const ValueKey('ps_lie_error'))) as Text).data!,
        contains('دي الإجابة الصح'));

    await sendLie('كدبة الهوست');
    expect(
        await waitFor(() {
          final f = find.byKey(const ValueKey('ps_lie_error'));
          if (f.evaluate().isEmpty) return false;
          return tester.widget<Text>(f).data!.contains('حد كتب نفس الإجابة');
        }),
        isTrue,
        reason: 'a repeated lie must be refused');

    await sendLie('كدبة الجيست');
    // The last lie in flips the table to the vote at once, so the "waiting"
    // line is not guaranteed to be seen - the published seat list is.
    expect(
        await waitFor(() =>
            (lastState?['lieSubmitted'] as List? ?? const []).contains(mySeat()) ||
            lastState?['phase'] != 'lie'),
        isTrue,
        reason: 'the guest lie never landed');

    // --------------------------------------------------------------- votes
    expect(await waitFor(() => lastState?['phase'] == 'vote'), isTrue,
        reason: 'the vote phase never started');
    final answers =
        (st()['answers'] as List).map((e) => e.toString()).toList();
    debugPrint('GUEST: answers=$answers myLie=$myLie');
    expect(answers.length, 4, reason: 'three lies + the truth');
    expect(myLie, 'كدبة الجيست', reason: 'a phone only learns its own lie');
    // Nothing about authorship may be public before the reveal.
    expect(st().containsKey('revealed'), isFalse);
    expect(st().containsKey('revealIndex'), isFalse);
    for (final a in (st()['answers'] as List)) {
      expect(a is Map, isFalse, reason: 'answers are text only');
    }

    final myIdx = answers.indexOf('كدبة الجيست');
    expect(myIdx, isNot(-1));
    expect(
        await waitFor(() {
          final btn = find.byKey(ValueKey('ps_answer_$myIdx'));
          if (btn.evaluate().isEmpty) return false;
          return (tester.widget(btn) as ElevatedButton).onPressed == null;
        }),
        isTrue,
        reason: 'your own lie must be greyed out');

    final botIdx = answers.indexOf('كدبة البوت');
    expect(botIdx, isNot(-1));
    await tester.tap(find.byKey(ValueKey('ps_answer_$botIdx')));
    await tester.pump();
    // The last ballot flips the table to the reveal at once, so the "voted"
    // line is not guaranteed to be seen - the published ballots are.
    expect(
        await waitFor(() =>
            (lastState?['voteSubmitted'] as List? ?? const []).contains(mySeat()) ||
            lastState?['phase'] != 'vote'),
        isTrue,
        reason: 'the guest vote never landed');

    // -------------------------------------------------------------- reveal
    expect(await waitFor(() => lastState?['phase'] == 'reveal', timeoutMs: 60000),
        isTrue,
        reason: 'the reveal never started');
    expect(find.byKey(const ValueKey('ps_reveal_card')), findsOneWidget);
    expect(find.byKey(const ValueKey('ps_next_reveal')), findsNothing,
        reason: 'only the host advances the reveal');
    expect(await waitFor(() => lastState?['phase'] == 'over', timeoutMs: 90000),
        isTrue,
        reason: 'the reveal never finished');
    final revealed =
        (st()['revealed'] as List).map((e) => Map.from(e as Map)).toList();
    debugPrint('GUEST: revealed=${revealed.map((r) => "${r['text']}/${r['author']}")}');
    expect(revealed.length, 4, reason: 'three lies + the truth');
    expect(revealed.where((r) => r['truth'] == true).length, 1);
    expect(
        revealed.any((r) =>
            r['truth'] == true &&
            r['author'] == 'الصح' &&
            (r['pickedBy'] as List).contains('هوست')),
        isTrue,
        reason: 'the truth must be revealed as الصح and show who found it');
    expect(
        revealed.any((r) => r['author'] == 'جيست' && r['truth'] == false), isTrue);

    // ---------------------------------------------------------------- over
    expect(await waitFor(() => lastState?['phase'] == 'over', timeoutMs: 60000),
        isTrue,
        reason: 'the final screen never came');
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('ps_over_title')).evaluate().isNotEmpty),
        isTrue);
    final scores = Map<String, dynamic>.from(st()['scores'] as Map);
    final title =
        (tester.widget(find.byKey(const ValueKey('ps_over_title'))) as Text).data!;
    debugPrint('GUEST: over "$title" scores=$scores');
    // A one-round game is the last round: the offline ×3 multiplier.
    expect((scores['هوست'] as int), 9, reason: 'truth 6 + one fool 3');
    expect((scores['لاعب٣'] as int), 3);
    expect((scores['جيست'] as int), 0);
    expect(title, contains('هوست أكدب واحد فيكم'));

    // Across the whole game, no published snapshot may carry authorship
    // before the reveal phase.
    for (final s in seenStates) {
      if (s['phase'] == 'reveal' || s['phase'] == 'over') continue;
      expect(s.containsKey('revealed'), isFalse,
          reason: 'no authorship before the reveal');
      for (final a in (s['answers'] as List? ?? const [])) {
        expect(a is Map, isFalse);
      }
    }
    expect(tester.takeException(), isNull);

    File('/tmp/shla_live_ps/guest_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived');
    debugPrint('GUEST: done');
  });
}
