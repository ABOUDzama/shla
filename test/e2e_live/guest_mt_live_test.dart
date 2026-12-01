@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/multi_touch_screen_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, GUEST side, multi_touch: countdown, ticks,
/// then the winner reveal.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live multi_touch play-through vs real host',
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
    var hostGone = false;
    var joined = false;
    List<dynamic> players = [];
    Map<String, dynamic>? deck;
    var started = false;
    var result = false;
    final ticks = <dynamic>[];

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

    final codeFile = File('/tmp/shla_live_mt/room_code.txt');
    expect(await waitFor(() => codeFile.existsSync(), timeoutMs: 120000),
        isTrue,
        reason: 'host never wrote the room code');
    final roomCode = codeFile.readAsStringSync().trim();
    debugPrint('GUEST: joining room $roomCode');

    await tester.runAsync(() async {
      socket.socket.on('game_selected', (_) => gameSelected = true);
      socket.socket.on('room_closed', (_) => roomClosed = true);
      socket.socket.on('host_disconnected', (_) => hostGone = true);
      socket.socket.on('join_success', (_) => joined = true);
      socket.socket.on('game_move', (d) {
        // Flat broadcast; {roomCode, moveData} is only the sender's shape.
        if (d is Map && d['type'] == 'start_selection') started = true;
        if (d is Map && d['type'] == 'countdown_tick') ticks.add(d['countdown']);
        if (d is Map && d['type'] == 'result_revealed') result = true;
        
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
        home: MultiTouchScreenOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_mt/guest_ready.txt').writeAsStringSync('1');

    String dumpTexts() => find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data ?? '')
        .where((t) => t.isNotEmpty)
        .join(' | ');

    // ---- Countdown then result ----
    expect(await waitFor(() => started), isTrue,
        reason: 'start_selection never arrived');
    // The countdown runs on the host's clock and can finish before the guest
    // paints an intermediate frame, so the guest asserts the wire sequence
    // plus the final result screen rather than a mid-countdown frame.
    expect(await waitFor(() => ticks.length >= 2), isTrue,
        reason: 'countdown ticks never arrived');
    expect(ticks.last, 1, reason: 'last tick should be 1');
    expect(await waitFor(() => result), isTrue,
        reason: 'result_revealed never arrived');
    expect(await waitFor(() => find.text('🎯').evaluate().isNotEmpty,
            timeoutMs: 30000),
        isTrue,
        reason: 'guest never showed the result screen');
    File('/tmp/shla_live_mt/guest_saw_result.txt').writeAsStringSync('1');
    debugPrint('GUEST: result shown');

    File('/tmp/shla_live_mt/guest_done.txt').writeAsStringSync('1');
    // The host closes only after its own barrier chain. A host socket that
    // churns mid-close shows up here as host_disconnected instead; either
    // way the guest is told the session is over.
    final ended = await waitFor(() => roomClosed || hostGone, timeoutMs: 60000);
    debugPrint('GUEST: session end -> roomClosed=$roomClosed '
        'hostGone=$hostGone');
    expect(ended, isTrue, reason: 'guest was never told the session ended');
    expect(tester.takeException(), isNull);
    debugPrint('GUEST: done');
  });
}
