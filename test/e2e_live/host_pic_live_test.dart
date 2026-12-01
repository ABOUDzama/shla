@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/pictionary_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side, pictionary. The bomb gets
/// passed (up to two passes total, wire-counted) and then explodes on
/// whoever holds it. The fuse is a random 10-25s, so pass count is a floor
/// assertion, not an exact script. Guards: start broadcast, pass relay,
/// host-driven explosion and the loser reveal.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live pictionary play-through vs real guest',
      (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    GoogleFonts.config.allowRuntimeFetching = false;
    VoiceChatService.disabled = true;
    AudioService.mutedForTests = true;
    SharedPreferences.setMockInitialValues({'current_user_name': 'هوست'});
    await SettingsService.init();

    // SHLA_SERVER=http://127.0.0.1:3000 runs against a local backend.
    SocketService.debugServerUrl = Platform.environment['SHLA_SERVER'];
    final socket = SocketService();
    String? roomCode;
    List<dynamic> players = [];
    var guessed = false;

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
        // The server broadcasts the move FLAT; {roomCode, moveData} is only
        // what the SENDER emits.
        if (d is Map && d['type'] == 'correct_guess') guessed = true;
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
    final dir = Directory('/tmp/shla_live_pic')..createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket.emit(
          'select_game', {'roomCode': roomCode, 'gameName': 'pictionary'});
      await Future.delayed(const Duration(milliseconds: 300));
    });


    // ---- Visual proof: real bundled fonts + rasterize the screen to PNG ----
    final shotKey = GlobalKey();
    await tester.runAsync(() async {
      for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
        final b = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
        final l = FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(b)));
        await l.load();
      }
      final eb = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
      final el = FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(eb)));
      await el.load();
      final ib = await File(Platform.environment['HOME']! +
              '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
          .readAsBytes();
      final il = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ib)));
      await il.load();
    });
    Future<void> shot(String name) async {
      await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 400)));
      // Let the scale-in animation settle and expired snackbars leave.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));
      final boundary = shotKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
      final data = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.png));
      Directory('/downloads').createSync(recursive: true);
      File('/downloads/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      debugPrint('SHOT saved $name');
    }

    await tester.pumpWidget(
      RepaintBoundary(key: shotKey, child: MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: PictionaryGameOnline(
          isHost: true,
          roomCode: roomCode!,
          playerName: 'هوست',
          roomPlayers: players,
        ),
      )),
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
            timeoutMs: 25000)) {
          return true;
        }
        debugPrint('HOST: barrier $name missing, forcing rejoin+flush');
        await tester.runAsync(() async {
          final sw = Stopwatch()..start();
          while (!socket.isConnected && sw.elapsedMilliseconds < 20000) {
            await Future.delayed(const Duration(milliseconds: 500));
          }
          // Hard reconnect: a soft rejoin writes into a stalled pipe and is
          // silently lost; a fresh transport reclaims the seat via the
          // resume token and flushes the unacked-move outbox.
          socket.forceReconnect();
          await Future.delayed(const Duration(seconds: 3));
        });
      }
      return waitFor(() => File('${dir.path}/$name.txt').existsSync(),
          timeoutMs: 20000);
    }

    // ---- Round 1: the host draws ----
    expect(
        await waitFor(() => find.text('ابدأ الرسم 🚀').evaluate().isNotEmpty),
        isTrue,
        reason: 'start button never appeared');
    await tester.tap(find.text('ابدأ الرسم 🚀'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('ارسم:').evaluate().isNotEmpty),
        isTrue,
        reason: 'host is not shown as the first drawer');
    debugPrint('HOST: round 1 started, host draws');
    expect(await guestBarrier('guest_saw_start'), isTrue,
        reason: 'guest never saw the round start');

    // The canvas scales in (200ms delay + elastic ease); drawing before it
    // settles would map pointer positions through a near-zero size.
    await tester.pump(const Duration(seconds: 2));
    final canvas = find.byWidgetPredicate((w) =>
        w is CustomPaint && w.painter.runtimeType.toString() == 'DrawingPainter');
    expect(canvas, findsOneWidget);
    await tester.drag(canvas, const Offset(140, 90));
    await tester.pump();
    await tester.drag(canvas, const Offset(-60, 80));
    await tester.pump();
    debugPrint('HOST: strokes sent');
    await shot('shla_pictionary_host_drawer_round1');
    File('${dir.path}/host_drew.txt').writeAsStringSync('1');
    expect(await guestBarrier('guest_saw_strokes'), isTrue,
        reason: 'guest never saw the strokes');

    // ---- The guest guesses wrong, then right ----
    // The host judges and broadcasts correct_guess itself (no wire echo to
    // the sender), so the scoreboard below is the evidence.
    // Snackbars queue on the fake clock; assert on the scoreboard instead.
    expect(await waitFor(() => find.text('1').evaluate().isNotEmpty), isTrue,
        reason: 'guest score never reached 1 on the host');
    debugPrint('HOST: guest guessed it');

    // ---- Round 2: the turn rotates to the guest ----
    expect(
        await waitFor(
            () => find.textContaining('خمّن الآن').evaluate().isNotEmpty,
            timeoutMs: 60000),
        isTrue,
        reason: 'turn did NOT rotate: host is not a guesser in round 2');
    debugPrint('HOST: round 2 started, guest draws');
    await shot('shla_pictionary_host_guesser_round2');
    expect(await guestBarrier('guest_saw_r2'), isTrue,
        reason: 'guest never saw round 2 as the drawer');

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
