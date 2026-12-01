@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/gobblet_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, GUEST side, gobblet: blue (guest) fills
/// the middle row while red takes the top; the guest must replay every host
/// move and end on the same winner dialog.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live gobblet play-through vs real host', (tester) async {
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

    final codeFile = File('/tmp/shla_live_gb/room_code.txt');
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
        home: GobbletGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_gb/guest_ready.txt').writeAsStringSync('1');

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
        debugPrint('GUEST: board not at $n pieces, forcing rejoin+flush');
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
      throw StateError('GUEST: no tappable inventory slot $sizeIndex');
    }

    Future<void> tapCell(int row, int col) async {
      final cells = find.descendant(
        of: find.byType(AspectRatio),
        matching: find.byType(GestureDetector),
      );
      await tester.tap(cells.at(row * 3 + col));
      await tester.pump(const Duration(milliseconds: 200));
    }

    // Host opens red at (0,0); blue answers large at (1,0).
    expect(
      await waitBoardPieces(1),
      isTrue,
      reason: 'host first placement never arrived',
    );
    await tapInventory(2);
    await tapCell(1, 0);
    expect(boardPieces(), 2, reason: 'guest first placement missing locally');

    // Host plays (0,1); blue answers at (1,1).
    expect(
      await waitBoardPieces(3),
      isTrue,
      reason: 'host second placement never arrived',
    );
    await tapInventory(2);
    await tapCell(1, 1);
    expect(boardPieces(), 4, reason: 'guest second placement missing locally');

    // Host completes the top row; both screens must call it.
    expect(
      await waitBoardPieces(5),
      isTrue,
      reason: 'host winning placement never arrived',
    );
    expect(
      await waitFor(
        () => find.text('🎉 مبروك اللاعب الأحمر فاز!').evaluate().isNotEmpty,
        timeoutMs: 30000,
      ),
      isTrue,
      reason: 'guest never announced the winner',
    );
    debugPrint('GUEST: winner dialog shown');

    File('/tmp/shla_live_gb/guest_done.txt').writeAsStringSync('1');
    final ended = await waitFor(() => roomClosed || hostGone, timeoutMs: 60000);
    debugPrint(
      'GUEST: session end -> roomClosed=$roomClosed hostGone=$hostGone',
    );
    expect(ended, isTrue, reason: 'guest was never told the session ended');
    expect(tester.takeException(), isNull);
    debugPrint('GUEST: done');
  });
}
