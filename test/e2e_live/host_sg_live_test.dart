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

/// LIVE two-process play-through, HOST side, seega: three placements that
/// complete a red line, and the winner call on both screens.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live seega play-through vs real guest', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    GoogleFonts.config.allowRuntimeFetching = false;
    VoiceChatService.disabled = true;
    AudioService.mutedForTests = true;
    SharedPreferences.setMockInitialValues({'current_user_name': 'هوست'});
    await SettingsService.init();

    final socket = SocketService();
    String? roomCode;
    List<dynamic> players = [];
    String? lossPid;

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

    await tester.runAsync(() async {
      socket.socket.on('room_created', (d) {
        roomCode = (d as Map)['roomCode']?.toString();
      });
      socket.socket.on('players_updated', (d) {
        players = List.from((d as Map)['players'] ?? []);
      });
      socket.socket.on('game_move', (d) {
        if (d is Map && d['type'] == 'player_lost') {
          lossPid = d['playerId']?.toString();
        }
      });
      socket.initSocket();
      final sw = Stopwatch()..start();
      while (!socket.isConnected && sw.elapsedMilliseconds < 70000) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
    });
    expect(socket.isConnected, isTrue, reason: 'no live connection');

    await tester.runAsync(() async {
      socket.socket.emit('create_room', {'playerName': 'هوست', 'avatar': null});
      final sw = Stopwatch()..start();
      while (roomCode == null && sw.elapsedMilliseconds < 30000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    });
    expect(roomCode, isNotNull);
    final dir = Directory('/tmp/shla_live_sg')..createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(
      await waitFor(() => players.length == 2),
      isTrue,
      reason: 'guest never joined',
    );
    await tester.runAsync(() async {
      socket.socket.emit('select_game', {
        'roomCode': roomCode,
        'gameName': 'seega',
      });
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: SeegaGameOnline(
          isHost: true,
          roomCode: roomCode!,
          playerName: 'هوست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);

    File('${dir.path}/host_ready.txt').writeAsStringSync('1');
    expect(
      await waitFor(() => File('${dir.path}/guest_ready.txt').existsSync()),
      isTrue,
      reason: 'guest never ready',
    );

    // Barrier with self-healing: if the guest never confirms, the likely
    // cause is host socket churn (Render ping timeouts) swallowing the
    // last move. A rejoin flushes the client's unacked-move outbox and
    // asks the server to replay what this client missed.
    Future<bool> guestBarrier(String name) async {
      for (var i = 0; i < 4; i++) {
        if (await waitFor(
          () => File('${dir.path}/$name.txt').existsSync(),
          timeoutMs: 12000,
        )) {
          return true;
        }
        debugPrint('HOST: barrier $name missing, forcing rejoin+flush');
        await tester.runAsync(() async {
          final sw = Stopwatch()..start();
          while (!socket.isConnected && sw.elapsedMilliseconds < 20000) {
            await Future.delayed(const Duration(milliseconds: 500));
          }
          socket.forceReconnect();
          await Future.delayed(const Duration(seconds: 3));
        });
      }
      return waitFor(
        () => File('${dir.path}/$name.txt').existsSync(),
        timeoutMs: 20000,
      );
    }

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

    // Red (the host) takes 0,1,2 while blue takes 3,4: the third red stone
    // completes a line, so the round must end with a winner on both screens.
    expect(
      await waitFor(() => find.text('مرحلة التوزيع').evaluate().isNotEmpty),
      isTrue,
      reason: 'host never saw the placement phase',
    );
    await tapCell(0);
    expect(
      await guestBarrier('guest_saw_0'),
      isTrue,
      reason: 'guest never applied the host move 0',
    );
    // The guest answers on its turn; the host cannot move until that lands.
    expect(
      await guestBarrier('guest_moved_3'),
      isTrue,
      reason: 'guest never played its stone',
    );
    await tapCell(1);
    expect(
      await guestBarrier('guest_saw_1'),
      isTrue,
      reason: 'guest never applied the host move 1',
    );
    expect(
      await guestBarrier('guest_moved_4'),
      isTrue,
      reason: 'guest never played its second stone',
    );
    await tapCell(2);
    expect(
      await waitFor(
        () => find.text('المنتصر: الأحمر! 🏆').evaluate().isNotEmpty,
        timeoutMs: 30000,
      ),
      isTrue,
      reason: 'host never announced the winner',
    );
    debugPrint('HOST: red line complete');
    expect(
      await guestBarrier('guest_saw_win'),
      isTrue,
      reason: 'guest never announced the winner',
    );

    File('${dir.path}/host_done.txt').writeAsStringSync('1');
    expect(
      await guestBarrier('guest_done'),
      isTrue,
      reason: 'guest never finished',
    );

    expect(
      await waitFor(() => socket.isConnected, timeoutMs: 30000),
      isTrue,
      reason: 'host never reconnected before close_room',
    );
    await tester.runAsync(() async {
      socket.socket.emit('close_room', {'roomCode': roomCode});
      await Future.delayed(const Duration(seconds: 1));
    });
    debugPrint('HOST: done');
  });
}
