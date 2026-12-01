@Timeout(Duration(minutes: 8))
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'package:shella/games/online/psych_game_online.dart';
import 'shot_util.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE أقنعهم, HOST side, 3 seats: the real host screen (this process), the
/// real guest screen (second process) and one plain socket.io client.
/// One round (debugRounds: 1) proves the whole rule set: the question is
/// public, the lies travel to the host alone, the truth and a repeat of
/// another lie are refused with a targeted error, the answers are published
/// as text only, voting for your own lie is refused, the reveal names the
/// authors, and the Fibbage scoring (truth = 2, each fool = 1) lands.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live psych play-through vs real guest + 1 bot',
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
    SocketService.debugServerUrl = Platform.environment['SHLA_SERVER'];
    final url = Platform.environment['SHLA_SERVER'] ??
        'https://elshla-production.onrender.com';

    final socket = SocketService();
    String? roomCode;
    List<dynamic> players = [];

    final dir = Directory('/tmp/shla_live_ps');
    if (dir.existsSync()) {
      for (final f in dir.listSync()) {
        f.deleteSync(recursive: true);
      }
    }
    dir.createSync(recursive: true);

    const botName = 'لاعب٣';
    const hostLie = 'كدبة الهوست';
    const botLie = 'كدبة البوت';
    const guestLie = 'كدبة الجيست';
    late final io.Socket bot;
    var botLieErrors = 0;
    var botVoteErrors = 0;
    var botSentDup = false;
    var botSentLie = false;
    var botSentVote = false;
    String? botOwn;

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        try {
          socket.socket.emit('close_room', {'roomCode': roomCode});
          await Future.delayed(const Duration(milliseconds: 500));
          bot.dispose();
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

    // The guest takes seat 1 first, then the bot takes seat 2.
    Future<bool> waitRaw(bool Function() cond, {int timeoutMs = 90000}) async {
      final sw = Stopwatch()..start();
      while (sw.elapsedMilliseconds < timeoutMs) {
        await tester
            .runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
        if (cond()) return true;
      }
      return false;
    }

    expect(await waitRaw(() => players.length >= 2), isTrue,
        reason: 'the real guest never joined');

    await tester.runAsync(() async {
      bot = io.io(url, <String, dynamic>{
        'transports': ['websocket'],
        'forceNew': true,
        'autoConnect': true,
      });
      bot.onConnect((_) {
        bot.emit('join_room',
            {'roomCode': roomCode, 'playerName': botName, 'avatar': null});
      });
      bot.on('game_move', (d) {
        final m = d is Map && d['moveData'] is Map
            ? Map<String, dynamic>.from(d['moveData'] as Map)
            : (d is Map
                ? Map<String, dynamic>.from(d)
                : <String, dynamic>{});
        if (m['type'] == 'lie_error') {
          botLieErrors++;
          // The refused duplicate is followed by a real lie.
          if (!botSentLie) {
            botSentLie = true;
            bot.emit('game_move', {
              'roomCode': roomCode,
              'moveData': {
                'type': 'lie',
                'sid': bot.id,
                'name': botName,
                'lie': botLie,
              },
            });
          }
          return;
        }
        if (m['type'] == 'vote_error') {
          botVoteErrors++;
          return;
        }
        if (m['type'] == 'own') {
          botOwn = m['text']?.toString();
          return;
        }
        if (m['type'] != 'state') return;
        final names =
            (m['names'] as List? ?? const []).map((e) => e.toString()).toList();
        final seat = names.indexOf(botName);
        if (seat < 0) return;
        final submitted = (m['lieSubmitted'] as List? ?? const []);
        if (m['phase'] == 'lie' && !submitted.contains(seat) && !botSentDup) {
          botSentDup = true;
          botSentLie = false;
          bot.emit('game_move', {
            'roomCode': roomCode,
            'moveData': {
              'type': 'lie',
              'sid': bot.id,
              'name': botName,
              'lie': hostLie,
            },
          });
        }
        final votes = (m['voteSubmitted'] as List? ?? const []);
        if (m['phase'] == 'vote' && !votes.contains(seat) && !botSentVote) {
          final answers = (m['answers'] as List? ?? const [])
              .map((e) => e.toString())
              .toList();
          final idx = answers.indexOf(hostLie);
          if (idx >= 0) {
            botSentVote = true;
            bot.emit('game_move', {
              'roomCode': roomCode,
              'moveData': {
                'type': 'vote',
                'sid': bot.id,
                'name': botName,
                'index': idx,
              },
            });
          }
        }
      });
      await Future.delayed(const Duration(milliseconds: 800));
    });
    expect(await waitFor(() => players.length == 3), isTrue,
        reason: 'the guest and the bot never filled the room');
    List<String> seatNames() => [
          for (final p in players)
            ((p as Map)['name'] ?? p['playerName']).toString()
        ];
    expect(seatNames(), ['هوست', 'جيست', botName],
        reason: 'seat order decides who is who');

    await tester.runAsync(() async {
      socket.socket
          .emit('select_game', {'roomCode': roomCode, 'gameName': 'psych'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(shotApp(PsychGameOnline(
      isHost: true,
      roomCode: roomCode!,
      playerName: 'هوست',
      roomPlayers: players,
      debugRounds: 1,
    )));
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);

    PsychGameOnlineState stateNow() =>
        tester.state<PsychGameOnlineState>(find.byType(PsychGameOnline));
    Map<String, dynamic> st() => stateNow().debugState!;

    await capture(tester, 'live_ps_host_setup');
    File('${dir.path}/host_ready.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_ready.txt').existsSync()),
        isTrue,
        reason: 'guest never signaled readiness');

    await tester.tap(find.byKey(const ValueKey('ps_start')));
    await tester.pump();

    // ---------------------------------------------------------------- lies
    expect(await waitFor(() => st()['phase'] == 'lie'), isTrue,
        reason: 'the lie phase never started');
    expect(find.byKey(const ValueKey('ps_question')), findsOneWidget,
        reason: 'the question is public');
    final truth = stateNow().debugTruth;
    expect(truth, isNotNull);
    File('${dir.path}/truth.txt').writeAsStringSync(truth!);
    debugPrint('HOST: question "${st()['question']}" truth "$truth"');
    expect((st()['rounds'] as int), 1, reason: 'the debug round count');
    await capture(tester, 'live_ps_host_lie');

    await tester.enterText(find.byKey(const ValueKey('ps_lie_field')), hostLie);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('ps_lie_send')));
    await tester.pump();
    expect(
        await waitFor(() =>
            (st()['lieSubmitted'] as List).contains(0)),
        isTrue,
        reason: 'the host lie never landed');
    expect(await waitFor(() => (st()['lieSubmitted'] as List).length == 3), isTrue,
        reason: 'the guest and the bot never wrote their lies');
    debugPrint('HOST: lies in, bot errors=$botLieErrors botOwn=$botOwn');
    expect(botLieErrors, 1, reason: 'the repeated lie must be refused');

    // --------------------------------------------------------------- votes
    expect(await waitFor(() => st()['phase'] == 'vote'), isTrue,
        reason: 'the vote phase never started');
    final answers =
        (st()['answers'] as List).map((e) => e.toString()).toList();
    debugPrint('HOST: answers=$answers');
    expect(answers.length, 4, reason: 'three lies + the truth');
    expect(answers.contains(truth), isTrue);
    expect(answers.contains(hostLie), isTrue);
    expect(answers.contains(botLie), isTrue);
    expect(answers.contains(guestLie), isTrue, reason: 'the guest lie is in');
    // No authorship and no truth flag may be public before the reveal.
    expect(st().containsKey('revealed'), isFalse);
    expect(st().containsKey('revealIndex'), isFalse);
    for (final a in (st()['answers'] as List)) {
      expect(a is Map, isFalse, reason: 'answers are text only');
    }
    expect(botOwn, botLie, reason: 'a phone only learns its own lie');
    await capture(tester, 'live_ps_host_vote');

    final truthIdx = answers.indexOf(truth);
    await tester.tap(find.byKey(ValueKey('ps_answer_$truthIdx')));
    await tester.pump();
    expect(await waitFor(() => (st()['voteSubmitted'] as List).contains(0)),
        isTrue,
        reason: 'the host vote never landed');
    expect(await waitFor(() => st()['phase'] == 'reveal'), isTrue,
        reason: 'the reveal never started');
    expect((st()['voteSubmitted'] as List).length, 3);
    expect(botVoteErrors, 0, reason: 'the bot voted for the host lie');

    // -------------------------------------------------------------- reveal
    final seen = <String>[];
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(const ValueKey('ps_reveal_card')), findsOneWidget);
      final text =
          (tester.widget(find.byKey(const ValueKey('ps_reveal_text'))) as Text)
              .data!;
      final author =
          (tester.widget(find.byKey(const ValueKey('ps_reveal_author'))) as Text)
              .data!;
      seen.add('$text|$author');
      debugPrint('HOST: reveal $i "$text" / "$author"');
      if (i == 0) await capture(tester, 'live_ps_host_reveal');
      await tester.tap(find.byKey(const ValueKey('ps_next_reveal')));
      await tester.pump();
      await waitFor(() => true, stepMs: 300, timeoutMs: 600);
    }
    expect(seen.any((e) => e.startsWith('$truth|') && e.contains('الصح')), isTrue,
        reason: 'the truth must be revealed as الصح');
    expect(seen.any((e) => e.contains('كدبة من هوست')), isTrue);
    expect(seen.any((e) => e.contains('كدبة من $botName')), isTrue);
    expect(seen.any((e) => e.contains('كدبة من جيست')), isTrue);

    // ---------------------------------------------------------------- over
    expect(await waitFor(() => st()['phase'] == 'over'), isTrue,
        reason: 'the final screen never came');
    final scores = Map<String, dynamic>.from(st()['scores'] as Map);
    final title =
        (tester.widget(find.byKey(const ValueKey('ps_over_title'))) as Text).data!;
    debugPrint('HOST: over "$title" scores=$scores');
    // One round is the last round, so the offline ×3 multiplier applies:
    // truth 2x3 = 6, each fool 1x3 = 3.
    expect((st()['multiplier'] as int), 3);
    expect((scores['هوست'] as int), 9, reason: 'truth 6 + one fool 3');
    expect((scores['لاعب٣'] as int), 3, reason: 'the guest believed the bot');
    expect((scores['جيست'] as int), 0);
    expect(title, contains('هوست أكدب واحد فيكم'));
    await capture(tester, 'live_ps_host_over');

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
