@Timeout(Duration(minutes: 5))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

import 'live_game_widgets.dart';

/// Shared GUEST body for the live pass: joins the host's real room on the live
/// server, opens the real game screen, then proves the host's start state
/// reached this device over the socket. Each guest test file calls this with
/// its own seat so one flutter test invocation can run all of them together.
///
/// dart-define: GAME=server game id, ABBR=file-safe name.
Future<void> runLiveGuest(WidgetTester tester, {required int seat}) async {
  const game = String.fromEnvironment('GAME');
  const abbr = String.fromEnvironment('ABBR');
  final name = 'لاعب$seat';

  expect(game, isNotEmpty, reason: 'pass --dart-define=GAME=game-id');
  expect(abbr, isNotEmpty, reason: 'pass --dart-define=ABBR=name');
  tester.view.physicalSize = const Size(412, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  GoogleFonts.config.allowRuntimeFetching = false;
  VoiceChatService.disabled = true;
  AudioService.mutedForTests = true;
  SharedPreferences.setMockInitialValues({'current_user_name': name});
  await SettingsService.init();

  final socket = SocketService();
  final dir = Directory('/tmp/shla_live_$abbr');
  var joined = false;
  var gameSelected = false;
  var roomClosed = false;
  var startStates = 0;
  List<dynamic> roomPlayers = [];

  // Close the socket first so its keep-alive timer is gone, then tear the
  // tree down and let any leftover one-shot timers finish.
  addTearDown(() async {
    await tester.runAsync(() async {
      try {
        socket.disposeService();
      } catch (_) {}
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 8));
  });

  Future<bool> waitFor(bool Function() cond,
      {int timeoutMs = 60000, int stepMs = 400}) async {
    final sw = Stopwatch()..start();
    while (sw.elapsedMilliseconds < timeoutMs) {
      await tester
          .runAsync(() => Future.delayed(Duration(milliseconds: stepMs)));
      await tester.pump();
      if (cond()) return true;
    }
    return false;
  }

  final codeFile = File('${dir.path}/room_code.txt');
  expect(await waitFor(() => codeFile.existsSync(), timeoutMs: 90000), isTrue,
      reason: 'host never wrote the room code');
  final roomCode = codeFile.readAsStringSync().trim();

  await tester.runAsync(() async {
    socket.socket.on('game_selected', (_) => gameSelected = true);
    socket.socket.on('room_closed', (_) => roomClosed = true);
    socket.socket.on('join_success', (_) => joined = true);
    socket.socket.on('players_updated', (d) {
      roomPlayers = List.from((d as Map)['players'] ?? []);
    });
    // Count the host's live state moves for this game.
    socket.socket.on('game_move', (d) {
      final raw = (d is Map && d['moveData'] != null) ? d['moveData'] : d;
      // Any real move for this game counts: the host's first publish is the
      // start, and games label it differently (state / round / ...).
      if (raw is Map && raw['gameName'] == game) {
        startStates++;
      }
    });
    socket.initSocket();
    final sw = Stopwatch()..start();
    while (!socket.isConnected && sw.elapsedMilliseconds < 45000) {
      await Future.delayed(const Duration(milliseconds: 400));
    }
  });
  expect(socket.isConnected, isTrue, reason: 'guest could not connect');

  await tester.runAsync(() async {
    socket.socket.emit('join_room', {
      'roomCode': roomCode,
      'playerName': name,
      'avatar': null,
    });
    final sw = Stopwatch()..start();
    while (!joined && sw.elapsedMilliseconds < 25000) {
      await Future.delayed(const Duration(milliseconds: 300));
    }
  });
  expect(joined, isTrue, reason: 'join_success never came');
  await tester.runAsync(() => socket.setRoomContext(roomCode, name));
  expect(await waitFor(() => gameSelected), isTrue,
      reason: 'host never selected the game');

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
      home: buildLiveGame(
        game,
        isHost: false,
        roomCode: roomCode,
        playerName: name,
        roomPlayers: roomPlayers,
      ),
    ),
  );
  await waitFor(() => true, stepMs: 600, timeoutMs: 900);
  File('${dir.path}/guest_ready_$seat.txt').writeAsStringSync('1');

  expect(await waitFor(() => startStates > 0), isTrue,
      reason: 'host start state never reached this guest');
  File('${dir.path}/guest_saw_$seat.txt').writeAsStringSync('1');
  expect(tester.takeException(), isNull,
      reason: 'guest screen threw after the start state');

  expect(await waitFor(() => roomClosed || File('${dir.path}/host_done.txt').existsSync()),
      isTrue,
      reason: 'host never closed the room');
  debugPrint('GUEST $seat: $game done in room $roomCode');

}
