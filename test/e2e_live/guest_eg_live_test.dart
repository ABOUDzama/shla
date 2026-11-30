@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/emoji_guess_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, GUEST side, emoji_guess. Submits a guess
/// each round and sees the revealed answer. Also verifies live that the
/// round_start broadcast no longer leaks the answer to non-host clients.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live emoji_guess play-through vs real host',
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
    var joined = false;
    List<dynamic> players = [];
    final roundStartHadAnswer = <bool>[];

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

    final codeFile = File('/tmp/shla_live_eg/room_code.txt');
    expect(await waitFor(() => codeFile.existsSync(), timeoutMs: 120000),
        isTrue,
        reason: 'host never wrote the room code');
    final roomCode = codeFile.readAsStringSync().trim();
    debugPrint('GUEST: joining room $roomCode');

    await tester.runAsync(() async {
      socket.socket.on('game_selected', (_) => gameSelected = true);
      socket.socket.on('room_closed', (_) => roomClosed = true);
      socket.socket.on('join_success', (_) => joined = true);
      socket.socket.on('players_updated', (d) {
        players = List.from((d as Map)['players'] ?? []);
      });
      // Watch the raw broadcast: the answer must never reach a guest.
      socket.socket.on('game_move', (d) {
        if (d is! Map) return;
        final m = d['moveData'] is Map ? d['moveData'] as Map : d;
        if (m['gameName'] == 'emoji_guess' && m['type'] == 'round_start') {
          roundStartHadAnswer.add(m.containsKey('answer'));
        }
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
        home: EmojiGuessGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_eg/guest_ready.txt').writeAsStringSync('1');

    for (var round = 1; round <= 2; round++) {
      expect(
          await waitFor(
              () => find.textContaining('ابعت تخمينك').evaluate().isNotEmpty),
          isTrue,
          reason: 'guessing phase never arrived (round $round)');
      await tester.enterText(find.byType(TextField), 'تخمين$round');
      await tester.pump();
      await tester.tap(find.textContaining('ابعت تخمينك'));
      await tester.pump();
      expect(
          await waitFor(
              () => find.textContaining('اتبعت').evaluate().isNotEmpty ||
                  find.textContaining('مستنيين النتيجة').evaluate().isNotEmpty),
          isTrue,
          reason: 'guess never registered (round $round)');

      expect(
          await waitFor(
              () => find.textContaining('محدش خمّنها').evaluate().isNotEmpty),
          isTrue,
          reason: 'results never arrived (round $round)');
      debugPrint('GUEST: round $round results seen');
      File('/tmp/shla_live_eg/guest_saw_r$round.txt').writeAsStringSync('1');
    }

    File('/tmp/shla_live_eg/guest_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => roomClosed), isTrue,
        reason: 'room_closed never arrived');
    expect(tester.takeException(), isNull);

    // The fix under test: the answer must never leak in round_start.
    expect(roundStartHadAnswer, isNotEmpty,
        reason: 'test never observed a round_start broadcast');
    expect(roundStartHadAnswer.every((had) => !had), isTrue,
        reason: 'answer leaked to guest clients in round_start');
    debugPrint('GUEST: done');
  });
}
