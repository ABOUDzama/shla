@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/spy_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, GUEST side, spy. Submits a guess
/// each round and sees the revealed answer. Also verifies live that the
/// round_start broadcast no longer leaks the answer to non-host clients.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live spy play-through vs real host',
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

    final codeFile = File('/tmp/shla_live_sy/room_code.txt');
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
      // Watch the raw broadcast: the secret must never ride a public state.
      socket.socket.on('game_move', (d) {
        if (d is! Map) return;
        final m = d['moveData'] is Map ? d['moveData'] as Map : d;
        if (m['type'] == 'state') {
          statesSeen++;
          if (m['phase'] == 'play' &&
              (m.containsKey('location') || m.containsKey('spy') || m.containsKey('reveal'))) {
            leaks.add('play-state leaked: ${m.keys}');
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
        home: SpyGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
          minPlayers: 2,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_sy/guest_ready.txt').writeAsStringSync('1');

    for (var round = 1; round <= 2; round++) {
      expect(await waitFor(() => find.byKey(const ValueKey('spy_peek')).evaluate().isNotEmpty),
          isTrue, reason: 'guest card never arrived (round $round)');
      await tester.tap(find.byKey(const ValueKey('spy_peek')));
      await tester.pump();
      final mine = (tester.widget(find.byKey(const ValueKey('spy_card_text'))) as Text).data!;
      final isSpy = mine == 'أنت الجاسوس!';
      debugPrint('GUEST: round $round spy=$isSpy');
      File('/tmp/shla_live_sy/guest_role_r$round.txt').writeAsStringSync(isSpy ? 'SPY' : mine);
      expect(await waitFor(() => find.byKey(const ValueKey('spy_reveal_title')).evaluate().isNotEmpty),
          isTrue, reason: 'reveal never arrived (round $round)');
      if (!isSpy) {
        expect(find.textContaining(mine).evaluate().isNotEmpty, isTrue,
            reason: 'reveal location must match my card');
      }
      debugPrint('GUEST: round $round reveal seen');
      File('/tmp/shla_live_sy/guest_saw_r$round.txt').writeAsStringSync('1');
      // wait for the next round's fresh card (or the final screen)
      if (round < 2) {
        expect(await waitFor(() => find.byKey(const ValueKey('spy_reveal_title')).evaluate().isEmpty),
            isTrue, reason: 'host never advanced');
      }
    }
    expect(await waitFor(() => find.byKey(const ValueKey('spy_over_title')).evaluate().isNotEmpty),
        isTrue, reason: 'final screen never arrived');
    debugPrint('GUEST: game over ${(tester.widget(find.byKey(const ValueKey('spy_over_title'))) as Text).data}');

    File('/tmp/shla_live_sy/guest_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived');
    expect(tester.takeException(), isNull);

    expect(statesSeen, greaterThan(0), reason: 'never observed a public state');
    expect(leaks, isEmpty, reason: leaks.join('; '));
    debugPrint('GUEST: done');
  });
}
