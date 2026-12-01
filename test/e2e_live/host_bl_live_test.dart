@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/balance_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side, balance: start relay, playing
/// state, and (when a collision lands) the player_lost relay.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live balance play-through vs real guest',
      (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    GoogleFonts.config.allowRuntimeFetching = false;
    VoiceChatService.disabled = true;
    AudioService.mutedForTests = true;
    SharedPreferences.setMockInitialValues({'current_user_name': 'هوست'});
    await SettingsService.init();

    // The accelerometer is a platform plugin: with no device, its channel
    // throws MissingPluginException. Mock it and keep the sink so the test
    // can tilt the phone for real.
    const accelChannel =
        EventChannel('dev.fluttercommunity.plus/sensors/accelerometer');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/sensors/method'),
      (call) async => null,
    );
    MockStreamHandlerEventSink? accelSink;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
      accelChannel,
      MockStreamHandler.inline(onListen: (args, sink) {
        accelSink = sink;
        sink.success(<double>[0.0, 0.0, 9.8]);
      }),
    );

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
      socket.socket
          .emit('create_room', {'playerName': 'هوست', 'avatar': null});
      final sw = Stopwatch()..start();
      while (roomCode == null && sw.elapsedMilliseconds < 30000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    });
    expect(roomCode, isNotNull);
    final dir = Directory('/tmp/shla_live_bl')..createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket.emit(
          'select_game', {'roomCode': roomCode, 'gameName': 'balance'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: BalanceGameOnline(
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

    // ---- Start the run ----
    expect(await waitFor(() =>
            find.text('انطلاق بالمركبة 🚀').evaluate().isNotEmpty),
        isTrue,
        reason: 'start button never appeared');
    await tester.tap(find.text('انطلاق بالمركبة 🚀'));
    await tester.pump();
    // The start button only exists while the round is idle.
    expect(await waitFor(
            () => find.text('انطلاق بالمركبة 🚀').evaluate().isEmpty,
            timeoutMs: 30000),
        isTrue,
        reason: 'host never left the idle state');
    debugPrint('HOST: playing');
    expect(await guestBarrier('guest_saw_start'), isTrue,
        reason: 'guest never entered the playing state');

    final guestId = players.firstWhere(
      (p) => (p as Map)['isHost'] != true,
      orElse: () => <String, dynamic>{},
    )['id']?.toString();
    // The loss relay: a real accelerometer cannot be driven from a headless
    // client, so the guest declares its own loss over the same path the game
    // uses and the host must see it land.
    expect(await waitFor(() => lossPid != null, timeoutMs: 90000), isTrue,
        reason: 'player_lost never reached the host');
    expect(lossPid, guestId, reason: 'player_lost should name the guest');
    debugPrint('HOST: guest loss relayed');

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
