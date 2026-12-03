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

/// LIVE pass, HOST side, for any new online game.
///
/// dart-define: GAME=server game id, ABBR=file-safe name, PLAYERS=2..4.
/// Creates a real room on the live server, waits for every guest to join,
/// selects the game, opens the real screen, presses the real start button and
/// waits until every guest has received the start state over the socket.
void main() {
  const game = String.fromEnvironment('GAME');
  const abbr = String.fromEnvironment('ABBR');
  const players = int.fromEnvironment('PLAYERS', defaultValue: 2);

  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live $game play-through vs real guests', (tester) async {
    expect(game, isNotEmpty, reason: 'pass --dart-define=GAME=<id>');
    expect(abbr, isNotEmpty, reason: 'pass --dart-define=ABBR=<name>');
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
    List<dynamic> roomPlayers = [];
    final dir = Directory('/tmp/shla_live_$abbr')..createSync(recursive: true);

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

    await tester.runAsync(() async {
      socket.socket.on('room_created', (d) {
        roomCode = (d as Map)['roomCode']?.toString();
      });
      socket.socket.on('players_updated', (d) {
        roomPlayers = List.from((d as Map)['players'] ?? []);
      });
      socket.initSocket();
      final sw = Stopwatch()..start();
      while (!socket.isConnected && sw.elapsedMilliseconds < 45000) {
        await Future.delayed(const Duration(milliseconds: 400));
      }
    });
    expect(socket.isConnected, isTrue, reason: 'no live connection to server');

    await tester.runAsync(() async {
      socket.socket.emit('create_room', {'playerName': 'هوست', 'avatar': null});
      final sw = Stopwatch()..start();
      while (roomCode == null && sw.elapsedMilliseconds < 25000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    });
    expect(roomCode, isNotNull, reason: 'room_created never arrived');
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));

    expect(await waitFor(() => roomPlayers.length >= players), isTrue,
        reason: 'only ${roomPlayers.length} of $players players joined');
    await tester.runAsync(() async {
      socket.socket
          .emit('select_game', {'roomCode': roomCode, 'gameName': game});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: buildLiveGame(
          game,
          isHost: true,
          roomCode: roomCode!,
          playerName: 'هوست',
          roomPlayers: roomPlayers,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 600, timeoutMs: 900);
    File('${dir.path}/host_ready.txt').writeAsStringSync('1');

    for (var k = 2; k <= players; k++) {
      expect(
          await waitFor(() => File('${dir.path}/guest_ready_$k.txt').existsSync(),
              timeoutMs: 60000),
          isTrue,
          reason: 'guest $k never opened the screen');
    }

    // Most games start with an ابدأ button; the few that name it differently
    // are listed here.
    const startLabels = <String, String>{
      'travel_bag': 'افتح الشنطة',
      'word_story': 'ابدأ القصة',
      'never_have_i': 'ابدأ الجولة',
      'proverb': 'ابدأ الجولة',
      'who_said': 'ابدأ الجولة',
      'password': 'ابدأ',
      'bluff': 'ابدأ',
      'ai_real': 'ابدأ',
    };
    final startLabel = startLabels[game] ?? 'ابدأ اللعبة';
    // Exact text: some play screens contain words that start with ابدأ
    // (e.g. ghost_word's hint), so a substring match would never clear.
    final startBtn = find.text(startLabel);
    expect(startBtn, findsWidgets,
        reason: 'no start button ($startLabel) on the host screen');
    await tester.tap(startBtn.first);
    await tester.pump();
    expect(
        await waitFor(() => find.text(startLabel).evaluate().isEmpty),
        isTrue,
        reason: 'host screen stayed on the lobby after start');

    for (var k = 2; k <= players; k++) {
      expect(
          await waitFor(() => File('${dir.path}/guest_saw_$k.txt').existsSync(),
              timeoutMs: 60000),
          isTrue,
          reason: 'guest $k never received the start state');
    }

    File('${dir.path}/host_done.txt').writeAsStringSync('1');
    await waitFor(() => true, stepMs: 400, timeoutMs: 500);
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async {
      socket.socket.emit('close_room', {'roomCode': roomCode});
      await Future.delayed(const Duration(seconds: 1));
    });
    debugPrint('HOST: $game done in room $roomCode');
  });
}
