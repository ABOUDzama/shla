@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/seega_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, GUEST side, seega: apply the host moves,
/// place its own stones, and see the same winner call.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live seega play-through vs real host', (tester) async {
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
    final applied = <int>[];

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

    Future<bool> waitFor(
      bool Function() cond, {
      int timeoutMs = 90000,
      int stepMs = 500,
    }) async {
      final sw = Stopwatch()..start();
      while (sw.elapsedMilliseconds < timeoutMs) {
        await tester.runAsync(
          () => Future.delayed(Duration(milliseconds: stepMs)),
        );
        await tester.pump();
        if (cond()) return true;
      }
      return false;
    }

    final codeFile = File('/tmp/shla_live_sg/room_code.txt');
    expect(
      await waitFor(() => codeFile.existsSync(), timeoutMs: 120000),
      isTrue,
      reason: 'host never wrote the room code',
    );
    final roomCode = codeFile.readAsStringSync().trim();
    debugPrint('GUEST: joining room $roomCode');

    await tester.runAsync(() async {
      socket.socket.on('game_selected', (_) => gameSelected = true);
      socket.socket.on('room_closed', (_) => roomClosed = true);
      socket.socket.on('host_disconnected', (_) => hostGone = true);
      socket.socket.on('join_success', (_) => joined = true);
      // Seega syncs on its own event name; the payload is the bare move.
      socket.socket.on('seega_state_updated', (d) {
        if (d is Map && d['index'] != null) {
          applied.add((d['index'] as num).toInt());
        }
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
    expect(
      await waitFor(() => gameSelected),
      isTrue,
      reason: 'host never selected the game',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: SeegaGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_sg/guest_ready.txt').writeAsStringSync('1');

    String dumpTexts() => find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data ?? '')
        .where((t) => t.isNotEmpty)
        .join(' | ');

    // ---- Countdown then result ----
    // Tap the centre of the i-th grid cell (each cell is an AnimatedContainer
    // inside the GridView), so the order matches the board indexes.
    Future<void> tapCell(int i) async {
      // The board container rides a flutter_animate entrance (fadeIn().scale()
      // with a 300ms delay) on the fake clock; our waitFor loop never advances
      // it, so rects stay collapsed at scale-0 unless we pump real durations.
      await tester.pump(const Duration(milliseconds: 1200));
      // Rebuilds re-trigger the entrance, so wait until the grid reports a
      // real rect before trusting any cell centre.
      for (var k = 0; k < 8; k++) {
        final r = tester.getRect(find.byType(GridView));
        if (r.width > 100) break;
        await tester.pump(const Duration(milliseconds: 500));
      }
      final cells = find.descendant(
        of: find.byType(GridView),
        matching: find.byType(AnimatedContainer),
      );
      final c = tester.getCenter(cells.at(i));
      await tester.tapAt(c);
      await tester.pump();
    }

    // Blue places 3 and 4 while red fills 0,1,2.
    expect(
      await waitFor(() => find.text('مرحلة التوزيع').evaluate().isNotEmpty),
      isTrue,
      reason: 'guest never saw the placement phase',
    );
    expect(
      await waitFor(() => applied.contains(0), timeoutMs: 90000),
      isTrue,
      reason: 'host move 0 never arrived',
    );
    File('/tmp/shla_live_sg/guest_saw_0.txt').writeAsStringSync('1');
    await tapCell(3);
    File('/tmp/shla_live_sg/guest_moved_3.txt').writeAsStringSync('1');
    expect(
      await waitFor(() => applied.contains(1), timeoutMs: 90000),
      isTrue,
      reason: 'host move 1 never arrived',
    );
    File('/tmp/shla_live_sg/guest_saw_1.txt').writeAsStringSync('1');
    await tapCell(4);
    File('/tmp/shla_live_sg/guest_moved_4.txt').writeAsStringSync('1');
    expect(
      await waitFor(() => applied.contains(2), timeoutMs: 90000),
      isTrue,
      reason: 'host move 2 never arrived',
    );
    expect(
      await waitFor(
        () => find.text('المنتصر: الأحمر! 🏆').evaluate().isNotEmpty,
        timeoutMs: 30000,
      ),
      isTrue,
      reason: 'guest never announced the winner',
    );
    File('/tmp/shla_live_sg/guest_saw_win.txt').writeAsStringSync('1');
    debugPrint('GUEST: winner shown');

    File('/tmp/shla_live_sg/guest_done.txt').writeAsStringSync('1');
    // The host closes only after its own barrier chain. A host socket that
    // churns mid-close shows up here as host_disconnected instead; either
    // way the guest is told the session is over.
    final ended = await waitFor(() => roomClosed || hostGone, timeoutMs: 60000);
    debugPrint(
      'GUEST: session end -> roomClosed=$roomClosed '
      'hostGone=$hostGone',
    );
    expect(ended, isTrue, reason: 'guest was never told the session ended');
    expect(tester.takeException(), isNull);
    debugPrint('GUEST: done');
  });
}
