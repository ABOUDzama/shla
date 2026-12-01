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

import 'package:shella/games/online/gobblet_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side, gobblet: red (host) fills the
/// top row with large pieces while blue (guest) fills the middle row; the
/// third red piece completes the line and both screens show the win dialog.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live gobblet play-through vs real guest', (tester) async {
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
    final dir = Directory('/tmp/shla_live_gb')..createSync(recursive: true);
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
        'gameName': 'gobblet',
      });
      await Future.delayed(const Duration(milliseconds: 300));
    });

    // ---- Visual proof: real bundled fonts + rasterize the screen to PNG ----
    final shotKey = GlobalKey();
    await tester.runAsync(() async {
      for (final name in [
        'Regular',
        'Medium',
        'SemiBold',
        'Bold',
        'ExtraBold',
        'Black',
      ]) {
        final b = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
        final l = FontLoader('Cairo')
          ..addFont(Future.value(ByteData.sublistView(b)));
        await l.load();
      }
      final eb = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
      final el = FontLoader('Noto Color Emoji')
        ..addFont(Future.value(ByteData.sublistView(eb)));
      await el.load();
      final ib = await File(
        Platform.environment['HOME']! +
            '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ).readAsBytes();
      final il = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(ib)));
      await il.load();
    });
    Future<void> shot(String name) async {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));
      final boundary =
          shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await tester.runAsync(
        () => boundary.toImage(pixelRatio: 2.0),
      );
      final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.png),
      );
      Directory('/downloads').createSync(recursive: true);
      File('/downloads/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      debugPrint('SHOT saved $name');
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: shotKey,
        child: MaterialApp(
          theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
          home: GobbletGameOnline(
            isHost: true,
            roomCode: roomCode!,
            playerName: 'هوست',
            roomPlayers: players,
          ),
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

    // A placed piece renders an Icons.lens inside the board AspectRatio, so
    // the piece count is the cross-process sync signal. Self-heal like the
    // other live pairs: a stalled socket silently eats the last move, so a
    // rejoin flushes the outbox and asks the server to replay what we missed.
    int boardPieces() => find
        .descendant(
          of: find.byType(AspectRatio),
          matching: find.byIcon(Icons.lens),
        )
        .evaluate()
        .length;

    Future<bool> waitBoardPieces(int n) async {
      for (var i = 0; i < 4; i++) {
        if (await waitFor(() => boardPieces() == n, timeoutMs: 12000)) {
          return true;
        }
        debugPrint('HOST: board not at $n pieces, forcing rejoin+flush');
        await tester.runAsync(() async {
          final sw = Stopwatch()..start();
          while (!socket.isConnected && sw.elapsedMilliseconds < 20000) {
            await Future.delayed(const Duration(milliseconds: 500));
          }
          socket.forceReconnect();
          await Future.delayed(const Duration(seconds: 3));
        });
      }
      return waitFor(() => boardPieces() == n, timeoutMs: 20000);
    }

    // Tap my inventory slot (only the active player's slots have an onTap;
    // board pieces with the same icon size live under the AspectRatio and
    // are excluded).
    Future<void> tapInventory(int sizeIndex) async {
      final sz = 35.0 + sizeIndex * 20.0;
      final icons = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.constraints == BoxConstraints.tightFor(width: sz, height: sz),
      );
      for (final el in icons.evaluate()) {
        var inBoard = false;
        GestureDetector? slot;
        el.visitAncestorElements((a) {
          if (a.widget is AspectRatio) {
            inBoard = true;
            return false;
          }
          if (slot == null && a.widget is GestureDetector) {
            slot = a.widget as GestureDetector;
          }
          return true;
        });
        if (!inBoard && slot != null && slot!.onTap != null) {
          await tester.tap(find.byWidget(slot!));
          await tester.pump(const Duration(milliseconds: 200));
          return;
        }
      }
      throw StateError('HOST: no tappable inventory slot $sizeIndex');
    }

    Future<void> tapCell(int row, int col) async {
      final cells = find.descendant(
        of: find.byType(AspectRatio),
        matching: find.byType(GestureDetector),
      );
      await tester.tap(cells.at(row * 3 + col));
      await tester.pump(const Duration(milliseconds: 200));
    }

    // Turn 1: red large at (0,0).
    await tapInventory(2);
    await tapCell(0, 0);
    expect(boardPieces(), 1, reason: 'host first placement missing locally');

    // Guest answers at (1,0).
    expect(
      await waitBoardPieces(2),
      isTrue,
      reason: 'guest first placement never replayed',
    );
    await shot('gobblet_live_midgame_host');

    // Turn 2: red large at (0,1).
    await tapInventory(2);
    await tapCell(0, 1);
    expect(boardPieces(), 3, reason: 'host second placement missing locally');

    // Guest answers at (1,1).
    expect(
      await waitBoardPieces(4),
      isTrue,
      reason: 'guest second placement never replayed',
    );

    // Turn 3: red large at (0,2) completes the top row.
    await tapInventory(2);
    await tapCell(0, 2);
    expect(
      await waitFor(
        () => find.text('🎉 مبروك اللاعب الأحمر فاز!').evaluate().isNotEmpty,
        timeoutMs: 30000,
      ),
      isTrue,
      reason: 'host never announced the winner',
    );
    await shot('gobblet_live_gameover_host');
    debugPrint('HOST: red top row complete');

    File('${dir.path}/host_done.txt').writeAsStringSync('1');
    expect(
      await waitFor(() => File('${dir.path}/guest_done.txt').existsSync()),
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
