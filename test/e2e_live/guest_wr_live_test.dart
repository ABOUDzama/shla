@Timeout(Duration(minutes: 8))
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/would_rather_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE لو خيروك, GUEST side, 3 seats (real host + this real guest screen +
/// one bot in the host process). Round 1: the guest votes, changes its vote
/// and still lands on the first option. Round 2: the guest switches sides.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live would-rather play-through vs real host',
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
    Map<String, dynamic>? lastState;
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

    final codeFile = File('/tmp/shla_live_wr/room_code.txt');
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
        home: WouldRatherGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
          debugRounds: 2,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_wr/guest_ready.txt').writeAsStringSync('1');

    Map<String, dynamic> st() => lastState!;
    int mySeat() {
      final names =
          (lastState?['names'] as List?)?.map((e) => e.toString()).toList();
      if (names == null) return -1;
      return names.indexOf('جيست');
    }

    // ------------------------------------------------------------- round 1
    expect(await waitFor(() => lastState?['phase'] == 'vote'), isTrue,
        reason: 'the vote phase never started');
    expect(mySeat(), 1, reason: 'the guest must hold seat 1');
    debugPrint('GUEST: round 1 "${st()['a']}" vs "${st()['b']}"');
    expect(find.byKey(const ValueKey('wr_a')), findsOneWidget);

    // Vote the second option, then change to the first before the reveal.
    await tester.tap(find.byKey(const ValueKey('wr_b')));
    await tester.pump();
    expect(
        await waitFor(() => (lastState?['voted'] as List? ?? const []).contains(1)),
        isTrue,
        reason: 'the guest ballot never landed');
    await tester.tap(find.byKey(const ValueKey('wr_a')));
    await tester.pump();
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('wr_voted')).evaluate().isNotEmpty),
        isTrue,
        reason: 'the change must keep the ballot in');
    // A change replaces the ballot instead of adding one, and nothing about
    // either pick is public.
    final voted1 = (lastState?['voted'] as List? ?? const [])
        .map((e) => e as int)
        .toList();
    expect(voted1, [1], reason: 'the change must replace the guest ballot');
    expect(st().containsKey('teamA'), isFalse);
    expect(st().containsKey('teamB'), isFalse);
    // The host votes only after this file appears, so the change lands while
    // two ballots are in and not after the reveal.
    File('/tmp/shla_live_wr/guest_changed.txt').writeAsStringSync('1');

    expect(await waitFor(() => lastState?['phase'] == 'reveal'), isTrue,
        reason: 'the reveal never started');
    final teamA = (st()['teamA'] as List).map((e) => e.toString()).toList();
    final teamB = (st()['teamB'] as List).map((e) => e.toString()).toList();
    debugPrint('GUEST: round 1 split A=$teamA B=$teamB '
        'minority=${st()['minority']}');
    expect(teamA, contains('جيست'),
        reason: 'the changed ballot must be the one that counts');
    expect(teamB, isNot(contains('جيست')));
    expect(
        (tester.widget(find.byKey(const ValueKey('wr_minority'))) as Text).data!,
        contains('الأقلية'));

    expect(
        await waitFor(() =>
            lastState?['phase'] == 'vote' &&
            (lastState?['round'] as int? ?? 0) == 1),
        isTrue,
        reason: 'round 2 never started');

    // ------------------------------------------------------------- round 2
    debugPrint('GUEST: round 2 "${st()['a']}" vs "${st()['b']}"');
    await tester.tap(find.byKey(const ValueKey('wr_b')));
    await tester.pump();
    expect(
        await waitFor(() => (lastState?['voted'] as List? ?? const []).contains(1)),
        isTrue);
    // The host may tap through the reveal at once, so the published reveal is
    // read from the states the guest received, not from the live phase.
    expect(
        await waitFor(
            () => lastState?['phase'] == 'reveal' ||
                lastState?['phase'] == 'over',
            timeoutMs: 60000),
        isTrue);
    final rev2 = seenStates.lastWhere(
        (s) => s['round'] == 1 && s.containsKey('teamA'),
        orElse: () => <String, dynamic>{});
    final teamA2 =
        (rev2['teamA'] as List? ?? const []).map((e) => e.toString()).toList();
    final teamB2 =
        (rev2['teamB'] as List? ?? const []).map((e) => e.toString()).toList();
    debugPrint('GUEST: round 2 split A=$teamA2 B=$teamB2');
    expect(teamA2, isEmpty);
    expect(teamB2, contains('جيست'));

    // ---------------------------------------------------------------- over
    expect(await waitFor(() => lastState?['phase'] == 'over', timeoutMs: 60000),
        isTrue,
        reason: 'the final screen never came');
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('wr_over_title')).evaluate().isNotEmpty),
        isTrue);
    final title =
        (tester.widget(find.byKey(const ValueKey('wr_over_title'))) as Text).data!;
    final points = Map<String, dynamic>.from(st()['points'] as Map);
    debugPrint('GUEST: over "$title" points=$points');
    expect(points['لاعب٣'], 1);
    expect(points['هوست'], 0);
    expect(points['جيست'], 0);
    expect(title, contains('لاعب٣ كسبان'));

    // No ballot may be public before its reveal.
    for (final s in seenStates) {
      if (s['phase'] == 'reveal' || s['phase'] == 'over') continue;
      expect(s.containsKey('teamA'), isFalse,
          reason: 'no side may be public before the reveal');
      expect(s.containsKey('teamB'), isFalse);
      expect(s.containsKey('points'), isFalse);
    }
    expect(tester.takeException(), isNull);

    File('/tmp/shla_live_wr/guest_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived');
    debugPrint('GUEST: done');
  });
}
