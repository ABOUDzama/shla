@Timeout(Duration(minutes: 8))
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'dart:math';
import 'package:shella/data/codenames_data.dart';
import 'package:shella/games/online/codenames_engine.dart';
import 'package:shella/games/online/codenames_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE Code Names, ONE process (the 4-process version starves a 2GB box).
/// The HOST runs the real game screen through SocketService against the live
/// server. Three plain socket.io clients ("bots") play the other seats over
/// the same wire protocol, so the host's rules, key delivery and wire output
/// are exercised for real. Bots do not render the guest screen (that part is
/// covered by cn_live_test.dart). Spymasters write the key where the bots
/// can read it (the spoken-clue oracle); guessers pick their own agents.

/// LIVE Code Names, GUEST screen (one Flutter process). A bot plays the HOST
/// with the pure rules engine and speaks the host side of the wire protocol;
/// two more bots fill seats 2 and 3. The REAL guest screen (SocketService,
/// seat 1) plays twice: first as a guesser, then (after a rematch) as the
/// spymaster. Checks the screen's own state: snapshots render, the key reaches
/// it only when it is a spymaster and equals the engine key, clue/guess/end-turn
/// intents it sends are accepted by the host, the over screen shows, and a
/// rematch returns it to setup.
class Peer {
  final String name;
  late final io.Socket s;
  String? sid;
  int keyMsgs = 0;
  Peer(this.name);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('CN guest screen vs bot host', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    GoogleFonts.config.allowRuntimeFetching = false;
    VoiceChatService.disabled = true;
    AudioService.mutedForTests = true;
    SharedPreferences.setMockInitialValues({'current_user_name': 'لاعب١'});
    await SettingsService.init();
    SocketService.debugServerUrl = Platform.environment['SHLA_SERVER'];
    final url = Platform.environment['SHLA_SERVER'] ??
        'https://elshla-production.onrender.com';

    final socket = SocketService();
    final host = Peer('هوست');
    final b2 = Peer('لاعب٢');
    final b3 = Peer('لاعب٣');
    String? roomCode;
    var joined = false;
    List<dynamic> hostRoster = [];
    List<dynamic> guestRoster = [];
    CodenamesEngine? engine;
    var gameId = 0;
    final rejects = <String>[];
    var keyMsgsToGuest = 0;

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        try {
          host.s.emit('close_room', {'roomCode': roomCode});
          await Future.delayed(const Duration(milliseconds: 500));
          for (final p in [host, b2, b3]) {
            p.s.dispose();
          }
          socket.disposeService();
        } catch (_) {}
      });
    });

    Future<bool> waitFor(bool Function() cond,
        {int timeoutMs = 90000, int stepMs = 250}) async {
      final sw = Stopwatch()..start();
      while (sw.elapsedMilliseconds < timeoutMs) {
        await tester.runAsync(() => Future.delayed(Duration(milliseconds: stepMs)));
        await tester.pump(const Duration(milliseconds: 100));
        if (cond()) return true;
      }
      return false;
    }

    io.Socket mk() => io.io(url, <String, dynamic>{
          'transports': ['websocket'],
          'forceNew': true,
          'autoConnect': true,
        });

    int seatOfSid(dynamic sid) =>
        hostRoster.indexWhere((p) => p is Map && p['id'] == sid);

    void emitMove(Map<String, dynamic> m) =>
        host.s.emit('game_move', {'roomCode': roomCode, 'moveData': m});

    List<String> names() => [for (final p in hostRoster) (p as Map)['name'].toString()];

    void publish() {
      final e = engine!;
      emitMove({...e.publicState(), 'names': names(), 'game': gameId});
    }

    void sendKey(int seat) {
      final e = engine!;
      if (seat == 0 || !e.isSpy(seat)) return;
      emitMove({
        'type': 'key',
        'key': e.keyIndexes(),
        '__to': (hostRoster[seat] as Map)['id'],
      });
    }

    void startGame(List<List<int>> teams, List<int> spies) {
      engine = CodenamesEngine.fresh(
        teams: teams,
        spies: spies,
        wordPool: codenamesWords,
        rng: Random(),
      );
      gameId = DateTime.now().microsecondsSinceEpoch;
      emitMove({'type': 'teams', 'teams': teams, 'spies': spies, 'names': names()});
      publish();
      for (final sp in spies) {
        sendKey(sp);
      }
    }

    await tester.runAsync(() async {
      // Host bot connects and creates the room.
      host.s = mk();
      host.s.onConnect((_) {
        host.sid = host.s.id;
        host.s.emit('create_room', {'playerName': host.name, 'avatar': null});
      });
      host.s.on('room_created', (d) => roomCode = (d as Map)['roomCode']?.toString());
      host.s.on('players_updated', (d) => hostRoster = List.from((d as Map)['players'] ?? []));
      host.s.on('game_move', (d) {
        final m = d is Map && d['moveData'] is Map ? d['moveData'] as Map : (d is Map ? d : {});
        final e = engine;
        if (m['type'] == 'key_request') {
          sendKey(seatOfSid(m['sid']));
        } else if (m['type'] == 'intent' && e != null) {
          final seat = seatOfSid(m['sid']);
          CnReject? r;
          switch (m['kind']) {
            case 'clue':
              r = e.giveClue(seat, '${m['word']}', m['number'] as int);
              break;
            case 'guess':
              r = e.guess(seat, m['index'] as int);
              break;
            case 'end_turn':
              r = e.endTurn(seat);
              break;
          }
          if (r != null) {
            rejects.add('${m['kind']}@$seat:${r.reason}');
          } else {
            publish();
          }
        }
      });
      final sw = Stopwatch()..start();
      while (roomCode == null && sw.elapsedMilliseconds < 90000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    });
    expect(roomCode, isNotNull);

    // The real guest joins first (seat 1), then the two bots.
    await tester.runAsync(() async {
      socket.socket.on('join_success', (_) => joined = true);
      socket.socket.on('players_updated', (d) {
        guestRoster = List.from((d as Map)['players'] ?? []);
      });
      socket.socket.on('game_move', (d) {
        final m = d is Map && d['moveData'] is Map ? d['moveData'] as Map : (d is Map ? d : {});
        if (m['type'] == 'key') keyMsgsToGuest++;
      });
      socket.initSocket();
      final sw = Stopwatch()..start();
      while (!socket.isConnected && sw.elapsedMilliseconds < 70000) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
      socket.socket.emit('join_room', {'roomCode': roomCode, 'playerName': 'لاعب١', 'avatar': null});
      while (!joined && sw.elapsedMilliseconds < 100000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
      await socket.setRoomContext(roomCode!, 'لاعب١');
      for (final p in [b2, b3]) {
        p.s = mk();
        p.s.onConnect((_) {
          p.sid = p.s.id;
          p.s.emit('join_room', {'roomCode': roomCode, 'playerName': p.name, 'avatar': null});
        });
        await Future.delayed(const Duration(milliseconds: 800));
      }
    });
    expect(joined, isTrue);
    expect(await waitFor(() => hostRoster.length == 4 && guestRoster.length == 4), isTrue);
    expect(seatOfSid(socket.socket.id), 1, reason: 'guest is not seat 1');
    await tester.runAsync(() async {
      host.s.emit('select_game', {'roomCode': roomCode, 'gameName': 'codenames'});
      await Future.delayed(const Duration(milliseconds: 400));
    });

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
      home: CodenamesGameOnline(
        isHost: false,
        roomCode: roomCode!,
        playerName: 'لاعب١',
        roomPlayers: guestRoster,
      ),
    ));
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    CodenamesGameOnlineState st() =>
        tester.state<CodenamesGameOnlineState>(find.byType(CodenamesGameOnline));

    Future<void> playGame(String label, {required bool guestIsSpy}) async {
      final teams = guestIsSpy
          ? [<int>[0], <int>[2]]
          : [<int>[1], <int>[3]];
      final spies = guestIsSpy ? [1, 3] : [0, 2];
      engine = null;
      await tester.runAsync(() async => startGame(teams, spies));
      // Setup screen shows the host's teams read-only before and after; the
      // first snapshot lands on the guest.
      expect(await waitFor(() => st().debugState != null), isTrue,
          reason: '$label: no first snapshot');
      if (guestIsSpy) {
        expect(await waitFor(() => st().debugKey != null), isTrue,
            reason: '$label: spymaster never received the key');
        expect(st().debugKey, engine!.keyIndexes());
      } else {
        expect(st().debugKey, isNull, reason: '$label: guesser holds a key');
      }
      var usedEndTurn = false;
      var lastTag = '';
      final sw = Stopwatch()..start();
      while (sw.elapsedMilliseconds < 120000) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
        await tester.pump(const Duration(milliseconds: 100));
        final e = engine!;
        if (e.phase == 'over') break;
        // Wait until the guest has the same snapshot as the host engine.
        if (st().debugState?['rev'] != e.rev || st().debugState?['game'] != gameId) continue;
        final tag = '${e.rev}';
        if (tag == lastTag) continue;
        final own = e.team;
        if (e.phase == 'clue') {
          final spy = e.spies[own];
          lastTag = tag;
          if (spy == 1) {
            await tester.enterText(find.byKey(const ValueKey('cn_clue_field')), 'اشارة');
            await tester.tap(find.byKey(const ValueKey('cn_num_9')));
            await tester.pump();
            await tester.tap(find.byKey(const ValueKey('cn_send_clue')));
            await tester.pump();
          } else {
            await tester.runAsync(() async {
              e.giveClue(spy, 'اشارة', 9);
              publish();
            });
          }
        } else {
          final guessers = e.teams[own];
          final open = [
            for (var i = 0; i < 25; i++)
              if (!e.revealed[i] && e.kinds[i].index == own) i,
          ];
          lastTag = tag;
          if (guessers.contains(1)) {
            // Guest as guesser: one guess, then end the turn once to cover
            // that intent, otherwise guess own agents.
            if (!usedEndTurn && e.revealed.any((x) => x)) {
              usedEndTurn = true;
              await tester.tap(find.byKey(const ValueKey('cn_end_turn')));
            } else {
              await tester.tap(find.byKey(ValueKey('cn_card_${open.first}')));
            }
            await tester.pump();
          } else {
            await tester.runAsync(() async {
              e.guess(guessers.first, open.first);
              publish();
            });
          }
        }
      }
      expect(engine!.phase, 'over', reason: '$label: game never finished');
      expect(await waitFor(() => st().debugState?['phase'] == 'over'), isTrue,
          reason: '$label: guest never saw game over');
      expect(find.byKey(const ValueKey('cn_over')), findsOneWidget);
      expect(st().debugState!['key'], engine!.keyIndexes());
      debugPrint('CN_GUEST $label rev=${engine!.rev} winner=${engine!.winner} end_turn=$usedEndTurn rejects=$rejects');
    }

    await playGame('guesser', guestIsSpy: false);
    expect(keyMsgsToGuest, 0, reason: 'a guesser was sent the key');
    // Rematch: the host resets, the guest returns to setup.
    await tester.runAsync(() async => emitMove({'type': 'reset'}));
    expect(await waitFor(() => st().debugState == null), isTrue,
        reason: 'guest not returned to setup');
    expect(st().debugKey, isNull);

    await playGame('spymaster', guestIsSpy: true);
    expect(keyMsgsToGuest, greaterThanOrEqualTo(1));
    expect(rejects, isEmpty, reason: 'host rejected guest intents: $rejects');
  });
}
