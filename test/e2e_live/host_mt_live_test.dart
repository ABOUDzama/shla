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

/// LIVE two-process play-through, HOST side, multi_touch: two touches down,
/// start, countdown, winner reveal. Guards the start/tick/result relays.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live multi_touch play-through vs real guest',
      (tester) async {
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
    });
    expect(socket.isConnected, isTrue, reason: 'no live connection');

    await tester.runAsync(() async {
      socket.socket
          .emit('create_room', {'playerName': 'هوست', 'avatar': null});
      final sw = Stopwatch()..start();
      while (roomCode == null && sw.elapsedMilliseconds < 30000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    });
    expect(roomCode, isNotNull);
    final dir = Directory('/tmp/shla_live_mt')..createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket.emit(
          'select_game', {'roomCode': roomCode, 'gameName': 'multi_touch'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: MultiTouchScreenOnline(
          isHost: true,
          roomCode: roomCode!,
          playerName: 'هوست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);

    File('${dir.path}/host_ready.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_ready.txt').existsSync()),
        isTrue,
        reason: 'guest never ready');

    // Barrier with self-healing: if the guest never confirms, the likely
    // cause is host socket churn (Render ping timeouts) swallowing the
    // last move. A rejoin flushes the client's unacked-move outbox and
    // asks the server to replay what this client missed.
    Future<bool> guestBarrier(String name) async {
      for (var i = 0; i < 4; i++) {
        if (await waitFor(() => File('${dir.path}/$name.txt').existsSync(),
            timeoutMs: 12000)) {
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
      return waitFor(() => File('${dir.path}/$name.txt').existsSync(),
          timeoutMs: 20000);
    }

    // ---- Two touches, then start ----
    expect(await waitFor(() =>
            find.text('الكل يحط صباعه! 👆').evaluate().isNotEmpty),
        isTrue,
        reason: 'host screen never rendered');
    final g1 = await tester.startGesture(const Offset(120, 300));
    final g2 = await tester.startGesture(const Offset(260, 420));
    await tester.pump();
    await g1.moveBy(const Offset(4, 4));
    await g2.moveBy(const Offset(-4, 4));
    await tester.pump();
    expect(await waitFor(() =>
            find.text('الموجودين: 2').evaluate().isNotEmpty),
        isTrue,
        reason: 'host never registered two touches');
    expect(await waitFor(() => find.text('ابدأ الغرفة 🚀').evaluate().isNotEmpty),
        isTrue,
        reason: 'start button never appeared after two touches');
    debugPrint('HOST: two touches down');

    await tester.tap(find.text('ابدأ الغرفة 🚀'));
    await tester.pump();
    // The countdown is a tap-started periodic timer: fake-zone, so advance it.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(await waitFor(() => find.text('إعادة تعيين').evaluate().isNotEmpty,
            timeoutMs: 30000),
        isTrue,
        reason: 'host never revealed a winner');
    debugPrint('HOST: winner revealed');
    expect(await guestBarrier('guest_saw_result'), isTrue,
        reason: 'guest never saw the result');
    await g1.up();
    await g2.up();
    await tester.pump();

    File('${dir.path}/host_done.txt').writeAsStringSync('1');
    expect(await guestBarrier('guest_done'), isTrue,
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
