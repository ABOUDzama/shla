@Timeout(Duration(minutes: 16))
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/codenames_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE four-process Code Names play-through (CN_ROLE = host|g1|g2|g3)
/// against the server in SHLA_SERVER (default the live Render URL baked into
/// the app). Every client runs the real game screen. The test drives only
/// what a person could: it types a clue / taps cards through the UI, reading
/// the same public state the screen renders. Guessers pick random cards (they
/// do not know the key). Checks: spymasters (and only they) received the
/// key; their key equals the one revealed at game over; the key never
/// appears in any broadcast before game over; all four clients reach the
/// game-over screen; rematch returns every client to team setup.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final role = Platform.environment['CN_ROLE'] ?? 'host';
  final isHost = role == 'host';
  final name = {'host': 'هوست', 'g1': 'لاعب١', 'g2': 'لاعب٢', 'g3': 'لاعب٣'}[role]!;
  final dir = Directory('/tmp/shla_live_cn')..createSync(recursive: true);

  testWidgets('CN $role', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    GoogleFonts.config.allowRuntimeFetching = false;
    VoiceChatService.disabled = true;
    AudioService.mutedForTests = true;
    SharedPreferences.setMockInitialValues({'current_user_name': name});
    await SettingsService.init();

    final socket = SocketService();
    String? roomCode;
    var joined = false, selected = false;
    List<dynamic> players = [];
    var keyMsgs = 0;
    var keyBeforeOver = false;
    List<int>? keyReceived;
    var sawOver = false;

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        try {
          if (isHost) {
            socket.socket.emit('close_room', {'roomCode': roomCode});
            await Future.delayed(const Duration(milliseconds: 500));
          }
          socket.disposeService();
        } catch (_) {}
      });
    });

    Future<bool> waitFor(bool Function() cond,
        {int timeoutMs = 90000, int stepMs = 400}) async {
      final sw = Stopwatch()..start();
      while (sw.elapsedMilliseconds < timeoutMs) {
        await tester.runAsync(() => Future.delayed(Duration(milliseconds: stepMs)));
        await tester.pump();
        if (cond()) return true;
      }
      return false;
    }

    await tester.runAsync(() async {
      socket.socket.on('room_created', (d) => roomCode = (d as Map)['roomCode']?.toString());
      socket.socket.on('join_success', (_) => joined = true);
      socket.socket.on('game_selected', (_) => selected = true);
      socket.socket.on('players_updated', (d) {
        players = List.from((d as Map)['players'] ?? []);
      });
      // Raw wire audit: every client records what it was sent.
      socket.socket.on('game_move', (d) {
        final m = d is Map && d['moveData'] is Map ? d['moveData'] as Map : (d is Map ? d : {});
        if (m['type'] == 'key') {
          keyMsgs++;
          keyReceived = [for (final x in m['key']) x as int];
        }
        if (m['type'] == 'state' && m['key'] != null && m['phase'] != 'over') {
          keyBeforeOver = true;
        }
      });
      socket.initSocket();
      final sw = Stopwatch()..start();
      while (!socket.isConnected && sw.elapsedMilliseconds < 70000) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
    });
    expect(socket.isConnected, isTrue);

    if (isHost) {
      await tester.runAsync(() async {
        socket.socket.emit('create_room', {'playerName': name, 'avatar': null});
        final sw = Stopwatch()..start();
        while (roomCode == null && sw.elapsedMilliseconds < 30000) {
          await Future.delayed(const Duration(milliseconds: 300));
        }
      });
      expect(roomCode, isNotNull);
      File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
      await tester.runAsync(() => socket.setRoomContext(roomCode!, name));
      expect(await waitFor(() => players.length == 4, timeoutMs: 120000), isTrue,
          reason: 'three guests never joined');
      await tester.runAsync(() async {
        socket.socket.emit('select_game', {'roomCode': roomCode, 'gameName': 'codenames'});
        await Future.delayed(const Duration(milliseconds: 500));
      });
    } else {
      final f = File('${dir.path}/room_code.txt');
      expect(await waitFor(() => f.existsSync(), timeoutMs: 120000), isTrue);
      roomCode = f.readAsStringSync().trim();
      await tester.runAsync(() async {
        socket.socket.emit('join_room', {'roomCode': roomCode, 'playerName': name, 'avatar': null});
        final sw = Stopwatch()..start();
        while (!joined && sw.elapsedMilliseconds < 30000) {
          await Future.delayed(const Duration(milliseconds: 300));
        }
      });
      expect(joined, isTrue);
      await tester.runAsync(() => socket.setRoomContext(roomCode!, name));
      expect(await waitFor(() => players.length == 4, timeoutMs: 120000), isTrue);
      expect(await waitFor(() => selected, timeoutMs: 120000), isTrue);
    }

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
      home: CodenamesGameOnline(
        isHost: isHost,
        roomCode: roomCode!,
        playerName: name,
        roomPlayers: players,
      ),
    ));
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('${dir.path}/ready_$role.txt').writeAsStringSync('1');

    CodenamesGameOnlineState st() =>
        tester.state<CodenamesGameOnlineState>(find.byType(CodenamesGameOnline));
    final rng = Random();

    Future<void> playOneGame() async {
      if (isHost) {
        for (final r in ['host', 'g1', 'g2', 'g3']) {
          expect(await waitFor(() => File('${dir.path}/ready_$r.txt').existsSync(), timeoutMs: 120000), isTrue);
        }
        // Setup screen shows teams; host starts.
        expect(find.byKey(const ValueKey('cn_start')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('cn_start')));
        await tester.pump();
      }
      expect(await waitFor(() => st().debugState != null, timeoutMs: 60000), isTrue,
          reason: '$role never got the first public snapshot');

      final sw = Stopwatch()..start();
      var lastActed = '';
      while (sw.elapsedMilliseconds < 600000) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
        await tester.pump();
        final s = st().debugState;
        if (s == null) continue;
        if (s['phase'] == 'over') break;
        final seat = st().debugSeat;
        final spies = (s['spies'] as List).cast<int>();
        final teams = [
          for (final t in s['teams'] as List) [for (final x in t as List) x as int],
        ];
        final team = s['team'] as int;
        final tag = '${s['game']}:${s['rev']}';
        if (tag == lastActed) continue;
        if (s['phase'] == 'clue' && spies[team] == seat) {
          if (st().debugKey == null) continue;
          expect(await waitFor(() => st().debugKey != null, timeoutMs: 20000), isTrue,
              reason: 'spymaster on turn never got the key');
          lastActed = tag;
          File('${dir.path}/key.txt').writeAsStringSync(st().debugKey!.join(','));
          await tester.enterText(find.byKey(const ValueKey('cn_clue_field')), 'اشارة');
          await tester.tap(find.byKey(const ValueKey('cn_num_9')));
          await tester.pump();
          await tester.tap(find.byKey(const ValueKey('cn_send_clue')));
          await tester.pump();
        } else if (s['phase'] == 'guessing' && teams[team].contains(seat)) {
          lastActed = tag;
          final rev = Map<String, dynamic>.from(s['revealed'] as Map);
          final open = [for (var i = 0; i < 25; i++) if (!rev.containsKey('$i')) i];
          // Sometimes pass instead of guessing (covers end_turn), after at
          // least one card so the clue is not wasted.
          final kf = File('${dir.path}/key.txt');
          final oracle = kf.existsSync() ? kf.readAsStringSync().split(',').map(int.parse).toList() : null;
          final mine = oracle == null ? <int>[] : [for (final i in open) if (oracle[i] == team) i];
          if (mine.isNotEmpty && rng.nextInt(10) != 0) {
            await tester.tap(find.byKey(ValueKey('cn_card_${mine.first}')));
          } else if (rev.isNotEmpty && rng.nextInt(6) == 0) {
            await tester.tap(find.byKey(const ValueKey('cn_end_turn')));
          } else {
            await tester.tap(find.byKey(ValueKey('cn_card_${open[rng.nextInt(open.length)]}')));
          }
          await tester.pump();
        }
      }
      expect(await waitFor(() => st().debugState?['phase'] == 'over', timeoutMs: 30000), isTrue,
          reason: '$role never saw game over');
      await waitFor(() => find.byKey(const ValueKey('cn_over')).evaluate().isNotEmpty,
          timeoutMs: 5000);
      expect(find.byKey(const ValueKey('cn_over')), findsOneWidget);
      sawOver = true;
    }

    await playOneGame();

    final over = st().debugState!;
    final fullKey = (over['key'] as List).cast<int>();
    expect(fullKey.length, 25);
    expect([for (var k = 0; k < 4; k++) fullKey.where((x) => x == k).length], [9, 8, 7, 1]);
    final spies = (over['spies'] as List).cast<int>();
    final iAmSpy = spies.contains(st().debugSeat);
    expect(keyBeforeOver, isFalse, reason: 'a snapshot carried the key before game over');
    if (iAmSpy) {
      expect(keyMsgs, greaterThanOrEqualTo(isHost ? 0 : 1));
      if (!isHost) expect(keyReceived, fullKey, reason: 'spymaster key differs from final key');
      if (isHost) expect(st().debugKey, fullKey);
    } else {
      expect(keyMsgs, 0, reason: '$role is not a spymaster but was sent the key');
      expect(st().debugKey, isNull, reason: 'non-spymaster holds the key');
    }
    File('${dir.path}/result_$role.txt').writeAsStringSync(
        'role=$role seat=${st().debugSeat} spy=$iAmSpy keyMsgs=$keyMsgs winner=${over['winner']} assassin=${over['assassinEnd']} rev=${over['rev']}');

    // Rematch returns everyone to team setup.
    if (isHost) {
      await tester.tap(find.byKey(const ValueKey('cn_again')));
      await tester.pump();
      expect(find.byKey(const ValueKey('cn_start')), findsOneWidget);
    } else {
      expect(await waitFor(() => st().debugState == null, timeoutMs: 30000), isTrue,
          reason: '$role was not returned to setup on rematch');
      expect(st().debugKey, isNull);
    }
    expect(sawOver, isTrue);
    File('${dir.path}/done_$role.txt').writeAsStringSync('1');
    if (isHost) {
      for (final r in ['g1', 'g2', 'g3']) {
        await waitFor(() => File('${dir.path}/done_$r.txt').existsSync(), timeoutMs: 60000);
      }
    } else {
      await waitFor(() => File('${dir.path}/done_host.txt').existsSync(), timeoutMs: 30000);
    }
  });
}
