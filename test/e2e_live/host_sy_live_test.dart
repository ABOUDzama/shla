@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/spy_game_online.dart';
import 'shot_util.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side, spy. Two rounds: the
/// guest's guess lands in the host's list, the host reveals the answer,
/// both see the results, next round.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live spy play-through vs real guest',
      (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.runAsync(loadShotFonts);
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
    final dir = Directory('/tmp/shla_live_sy')..createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket.emit(
          'select_game', {'roomCode': roomCode, 'gameName': 'spy'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(shotApp(SpyGameOnline(
      isHost: true,
      roomCode: roomCode!,
      playerName: 'هوست',
      roomPlayers: players,
      minPlayers: 2,
    )));
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);

    File('${dir.path}/host_ready.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_ready.txt').existsSync()),
        isTrue,
        reason: 'guest never signaled readiness');

    await capture(tester, 'live_sy_host_lobby');
    await tester.tap(find.byKey(const ValueKey('spy_start')));
    await tester.pump();
    for (var round = 1; round <= 2; round++) {
      expect(await waitFor(() => find.byKey(const ValueKey('spy_peek')).evaluate().isNotEmpty),
          isTrue, reason: 'host card never arrived (round $round)');
      await tester.tap(find.byKey(const ValueKey('spy_peek')));
      await tester.pump();
      if (round == 1) await capture(tester, 'live_sy_host_card');
      final mine = (tester.widget(find.byKey(const ValueKey('spy_card_text'))) as Text).data!;
      final hostIsSpy = mine == 'أنت الجاسوس!';
      debugPrint('HOST: round $round role spy=$hostIsSpy');
      final gf = File('${dir.path}/guest_role_r$round.txt');
      expect(await waitFor(() => gf.existsSync()), isTrue,
          reason: 'guest role file never appeared (round $round)');
      final g = gf.readAsStringSync();
      final guestIsSpy = g == 'SPY';
      expect(hostIsSpy != guestIsSpy, isTrue,
          reason: 'exactly one of two players must be the spy (round $round)');
      final loc = hostIsSpy ? g : mine;
      // accuse the guest in round 1, the host seat in round 2
      final accuse = round == 1 ? 1 : 0;
      await tester.tap(find.byKey(ValueKey('spy_accuse_$accuse')));
      await tester.pump();
      expect(await waitFor(() => find.byKey(const ValueKey('spy_reveal_title')).evaluate().isNotEmpty),
          isTrue, reason: 'reveal never appeared (round $round)');
      final title = (tester.widget(find.byKey(const ValueKey('spy_reveal_title'))) as Text).data!;
      final accusedIsSpy = accuse == 1 ? guestIsSpy : hostIsSpy;
      expect(title.contains('اتمسك'), accusedIsSpy, reason: 'caught/escaped wrong (round $round): $title');
      expect(find.textContaining(loc).evaluate().isNotEmpty, isTrue,
          reason: 'reveal must name the real location $loc');
      if (round == 1) await capture(tester, 'live_sy_host_reveal');
      debugPrint('HOST: round $round results shown ($title)');
      File('${dir.path}/host_scored_r$round.txt').writeAsStringSync('${accusedIsSpy ? 1 : 0}');
      expect(await waitFor(() => File('${dir.path}/guest_saw_r$round.txt').existsSync()),
          isTrue, reason: 'guest never saw the reveal (round $round)');
      await tester.tap(find.byKey(const ValueKey('spy_next')));
      await tester.pump();
    }
    expect(await waitFor(() => find.byKey(const ValueKey('spy_over_title')).evaluate().isNotEmpty),
        isTrue, reason: 'final screen never appeared');
    debugPrint('HOST: game over ${(tester.widget(find.byKey(const ValueKey('spy_over_title'))) as Text).data}');

    File('${dir.path}/host_done.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_done.txt').existsSync()),
        isTrue,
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
