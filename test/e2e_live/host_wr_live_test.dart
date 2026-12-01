@Timeout(Duration(minutes: 8))
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'package:shella/games/online/would_rather_game_online.dart';
import 'shot_util.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE لو خيروك, HOST side, 3 seats: the real host screen (this process),
/// the real guest screen (second process) and one plain socket.io client.
/// Two rounds on the debug round count:
///   round 1 - host A, guest A, bot B  -> the bot is the minority, +1.
///   round 2 - host B, guest B, bot B  -> one side only, nobody scores.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live would-rather play-through vs real guest + 1 bot',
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

    final dir = Directory('/tmp/shla_live_wr');
    if (dir.existsSync()) {
      for (final f in dir.listSync()) {
        f.deleteSync(recursive: true);
      }
    }
    dir.createSync(recursive: true);

    const botName = 'لاعب٣';
    late final io.Socket bot;
    final botPicks = <int, int>{0: 1, 1: 1}; // round -> pick
    final botSent = <int>{};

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
        if (m['type'] != 'state') return;
        final names =
            (m['names'] as List? ?? const []).map((e) => e.toString()).toList();
        final seat = names.indexOf(botName);
        if (seat < 0) return;
        final round = m['round'] as int? ?? 0;
        final voted = (m['voted'] as List? ?? const []);
        // Round 1 waits for the guest to finish changing its ballot, so the
        // change is still inside the vote window when the last ballot lands.
        final gate = round == 0 &&
            !File('${dir.path}/guest_changed.txt').existsSync();
        if (m['phase'] == 'vote' &&
            !voted.contains(seat) &&
            !botSent.contains(round) &&
            !gate) {
          botSent.add(round);
          bot.emit('game_move', {
            'roomCode': roomCode,
            'moveData': {
              'type': 'vote',
              'sid': bot.id,
              'name': botName,
              'pick': botPicks[round] ?? 1,
            },
          });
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
          .emit('select_game', {'roomCode': roomCode, 'gameName': 'would_rather'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(shotApp(WouldRatherGameOnline(
      isHost: true,
      roomCode: roomCode!,
      playerName: 'هوست',
      roomPlayers: players,
      debugRounds: 2,
    )));
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);

    WouldRatherGameOnlineState stateNow() =>
        tester.state<WouldRatherGameOnlineState>(find.byType(WouldRatherGameOnline));
    Map<String, dynamic> st() => stateNow().debugState!;

    await capture(tester, 'live_wr_host_setup');
    File('${dir.path}/host_ready.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_ready.txt').existsSync()),
        isTrue,
        reason: 'guest never signaled readiness');

    await tester.tap(find.byKey(const ValueKey('wr_start')));
    await tester.pump();

    // ------------------------------------------------------------- round 1
    expect(await waitFor(() => st()['phase'] == 'vote'), isTrue,
        reason: 'the vote phase never started');
    expect((st()['rounds'] as int), 2, reason: 'the debug round count');
    expect(find.byKey(const ValueKey('wr_a')), findsOneWidget);
    expect(find.byKey(const ValueKey('wr_b')), findsOneWidget);
    final q1a = st()['a']?.toString();
    final q1b = st()['b']?.toString();
    debugPrint('HOST: round 1 "$q1a" vs "$q1b"');
    await capture(tester, 'live_wr_host_vote');

    // Let the real guest vote, change its ballot and say so before the host
    // votes: the reveal fires on the third ballot, so the change must land
    // while two ballots are in.
    expect(await waitFor(() => File('${dir.path}/guest_changed.txt').existsSync()),
        isTrue,
        reason: 'the guest never changed its ballot');
    // A ballot stays secret while it is the only one in: the published state
    // carries who voted, never a side and never a tally.
    final preVote = st();
    expect(preVote['phase'], 'vote');
    expect(preVote['voted'], [1], reason: 'one secret ballot from seat 1');
    expect(preVote.containsKey('teamA'), isFalse);
    expect(preVote.containsKey('teamB'), isFalse);
    expect(preVote.containsKey('points'), isFalse);
    expect(preVote.containsKey('minority'), isFalse);
    await tester.tap(find.byKey(const ValueKey('wr_a')));
    await tester.pump();
    expect(await waitFor(() => (st()['voted'] as List).contains(0)), isTrue,
        reason: 'the host vote never landed');

    expect(await waitFor(() => st()['phase'] == 'reveal'), isTrue,
        reason: 'the reveal never started');
    final teamA1 =
        (st()['teamA'] as List).map((e) => e.toString()).toList();
    final teamB1 =
        (st()['teamB'] as List).map((e) => e.toString()).toList();
    debugPrint('HOST: round 1 split A=$teamA1 B=$teamB1 '
        'minority=${st()['minority']} points=${st()['points']}');
    expect(teamA1, unorderedEquals(['هوست', 'جيست']),
        reason: 'both picked the first option');
    expect(teamB1, unorderedEquals([botName]));
    expect((st()['minority'] as List), [botName],
        reason: 'the smaller side takes the point');
    expect(((st()['points'] as Map)[botName] as int), 1);
    expect(((st()['points'] as Map)['هوست'] as int), 0);
    expect(
        (tester.widget(find.byKey(const ValueKey('wr_majority'))) as Text).data!,
        contains('الأغلبية مع الاختيار الأول'));
    expect(
        (tester.widget(find.byKey(const ValueKey('wr_minority'))) as Text).data!,
        contains('الأقلية'));
    await capture(tester, 'live_wr_host_reveal');

    await tester.tap(find.byKey(const ValueKey('wr_next')));
    await tester.pump();

    // ------------------------------------------------------------- round 2
    expect(
        await waitFor(() =>
            st()['phase'] == 'vote' && (st()['round'] as int) == 1),
        isTrue,
        reason: 'round 2 never started');
    debugPrint('HOST: round 2 "${st()['a']}" vs "${st()['b']}"');
    await tester.tap(find.byKey(const ValueKey('wr_b')));
    await tester.pump();
    expect(await waitFor(() => (st()['voted'] as List).contains(0)), isTrue);
    expect(await waitFor(() => st()['phase'] == 'reveal'), isTrue);
    final teamA2 = (st()['teamA'] as List).map((e) => e.toString()).toList();
    final teamB2 = (st()['teamB'] as List).map((e) => e.toString()).toList();
    debugPrint('HOST: round 2 split A=$teamA2 B=$teamB2 '
        'minority=${st()['minority']} points=${st()['points']}');
    expect(teamA2, isEmpty, reason: 'everybody picked the second option');
    expect(teamB2.length, 3);
    expect((st()['minority'] as List), isEmpty,
        reason: 'one side only scores nothing, like the offline game');
    expect(((st()['points'] as Map)[botName] as int), 1,
        reason: 'no point from round 2');

    await tester.tap(find.byKey(const ValueKey('wr_next')));
    await tester.pump();

    // --------------------------------------------------------------- over
    expect(await waitFor(() => st()['phase'] == 'over'), isTrue,
        reason: 'the final screen never came');
    final title =
        (tester.widget(find.byKey(const ValueKey('wr_over_title'))) as Text).data!;
    debugPrint('HOST: over "$title" points=${st()['points']}');
    expect(title, contains('$botName كسبان'));
    expect(((st()['points'] as Map)[botName] as int), 1);
    await capture(tester, 'live_wr_host_over');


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
