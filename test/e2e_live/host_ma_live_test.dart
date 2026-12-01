@Timeout(Duration(minutes: 8))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'package:shella/games/offline/mafia_game.dart';
import 'package:shella/games/online/mafia_game_online.dart';
import 'shot_util.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// A plain socket.io seat that plays a villager: it marks itself ready, acts
/// at night and votes for seat 0 (or the first other alive player).
class Bot {
  final String name;
  late final io.Socket s;
  String? sid;
  Map<String, dynamic>? state;
  Object? readyKey;
  Object? nightKey;
  Object? voteKey;
  Bot(this.name);
}

/// LIVE play-through, HOST side, مافيا, 4 seats: the real host screen, the
/// real guest screen (second process) and two bot seats.
/// Game 1: mafia host kills at night, day vote removes the mafia -> village.
/// Game 2: mafia guest kills nobody on night 1, a villager is voted out, the
/// eliminated screen continues the game, and the mafia wins on night 2.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live mafia play-through vs real guest + bots',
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
    final url = Platform.environment['SHLA_SERVER'] ??
        'https://elshla-production.onrender.com';

    final socket = SocketService();
    String? roomCode;
    List<dynamic> players = [];
    final bots = [Bot('لاعب١'), Bot('لاعب٢')];

    final dir = Directory('/tmp/shla_live_ma');
    if (dir.existsSync()) {
      for (final f in dir.listSync()) {
        f.deleteSync(recursive: true);
      }
    }
    dir.createSync(recursive: true);

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        try {
          for (final b in bots) {
            b.s.dispose();
          }
          socket.disposeService();
        } catch (_) {}
      });
    });

    Future<bool> waitFor(bool Function() cond,
        {int timeoutMs = 90000, int stepMs = 400}) async {
      final sw = Stopwatch()..start();
      while (sw.elapsedMilliseconds < timeoutMs) {
        await tester
            .runAsync(() => Future.delayed(Duration(milliseconds: stepMs)));
        await tester.pump(const Duration(milliseconds: 100));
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
      socket.socket
          .emit('create_room', {'playerName': 'هوست', 'avatar': null});
      while (roomCode == null && sw.elapsedMilliseconds < 100000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    });
    expect(roomCode, isNotNull);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    await tester.runAsync(() async {
      for (final b in bots) {
        b.s = io.io(url, <String, dynamic>{
          'transports': ['websocket'],
          'forceNew': true,
          'autoConnect': true,
        });
        b.s.onConnect((_) {
          b.sid = b.s.id;
          b.s.emit('join_room',
              {'roomCode': roomCode, 'playerName': b.name, 'avatar': null});
        });
        b.s.on('game_move', (d) {
          final m = d is Map && d['moveData'] is Map
              ? Map<String, dynamic>.from(d['moveData'] as Map)
              : (d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{});
          if (m['type'] != 'state') return;
          b.state = m;
          final names = (m['names'] as List).cast<String>();
          final seat = names.indexOf(b.name);
          if (seat < 0) return;
          final alive = (m['alive'] as List).cast<int>();
          final phase = m['phase'];
          final gameKey = '${m['game']}-${m['day']}';
          void send(Map<String, dynamic> body) => b.s.emit('game_move', {
                'roomCode': roomCode,
                'moveData': {...body, 'sid': b.sid, 'name': b.name, 'seat': seat},
              });
          if (phase == 'deal' && b.readyKey != m['game']) {
            b.readyKey = m['game'];
            send({'type': 'ready'});
          }
          if (phase == 'night' && alive.contains(seat) && b.nightKey != gameKey) {
            b.nightKey = gameKey;
            send({'type': 'night'});
          }
          if (phase == 'vote' && alive.contains(seat) && b.voteKey != gameKey) {
            b.voteKey = gameKey;
            final others = alive.where((i) => i != seat).toList();
            if (others.isNotEmpty) {
              final target = others.contains(0) ? 0 : others.first;
              send({'type': 'vote', 'votee': target});
            }
          }
        });
        await Future.delayed(const Duration(milliseconds: 700));
      }
    });
    expect(await waitFor(() => players.length == 4), isTrue,
        reason: 'bots/guest never joined');

    await tester.runAsync(() async {
      socket.socket
          .emit('select_game', {'roomCode': roomCode, 'gameName': 'mafia'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    Widget app(List<String> roles) => shotApp(MafiaGameOnline(
          isHost: true,
          roomCode: roomCode!,
          playerName: 'هوست',
          roomPlayers: players,
          minPlayers: 4,
          debugRoles: roles,
        ));

    MafiaGameOnlineState stateNow() =>
        tester.state<MafiaGameOnlineState>(find.byType(MafiaGameOnline));

    const mafia = MafiaGame.mafia;
    const villager = MafiaGame.villager;
    // Seats follow join order, so resolve the guest's seat from the roster
    // instead of assuming it.
    int seatOf(String name) => players.indexWhere(
        (p) => p is Map && (p['name'] ?? p['playerName']) == name);
    final guestSeat = seatOf('جيست');
    expect(guestSeat, greaterThan(0), reason: 'guest seat not in the roster');
    debugPrint('HOST: guest seat $guestSeat of ${players.length}');
    List<String> rolesWithMafiaAt(int seat) {
      final r = List<String>.filled(players.length, villager);
      r[seat] = mafia;
      return r;
    }

    await tester.pumpWidget(app(rolesWithMafiaAt(0)));
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('${dir.path}/host_ready.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_ready.txt').existsSync()),
        isTrue,
        reason: 'guest never signaled readiness');

    await capture(tester, 'live_ma_host_lobby');
    await tester.tap(find.byKey(const ValueKey('mafia_start')));
    await tester.pump();

    // ---------------------------------------------------------- game 1
    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_peek')).evaluate().isNotEmpty),
        isTrue,
        reason: 'host role card never arrived');
    await tester.tap(find.byKey(const ValueKey('mafia_peek')));
    await tester.pump();
    final card1 =
        (tester.widget(find.byKey(const ValueKey('mafia_card'))) as Text).data!;
    expect(card1, contains('مافيا'), reason: 'forced mafia role, got $card1');
    await capture(tester, 'live_ma_host_card');
    final pub = stateNow().debugState!;
    expect(pub.containsKey('roles'), isFalse,
        reason: 'public deal state must not carry the roles');
    await tester.tap(find.byKey(const ValueKey('mafia_ready')));
    await tester.pump();
    expect(await waitFor(() => File('${dir.path}/guest_role_g1.txt').existsSync()),
        isTrue,
        reason: 'guest role never arrived');
    expect(File('${dir.path}/guest_role_g1.txt').readAsStringSync().trim(),
        contains('من المدنيين'));

    await tester.tap(find.byKey(const ValueKey('mafia_night_start')));
    await tester.pump();
    expect(
        await waitFor(() => find
            .byKey(ValueKey('mafia_target_$guestSeat'))
            .evaluate()
            .isNotEmpty),
        isTrue,
        reason: 'mafia never got the victim list');
    await capture(tester, 'live_ma_host_night');
    await tester.tap(find.byKey(ValueKey('mafia_target_$guestSeat')));
    await tester.pump();

    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_dawn')).evaluate().isNotEmpty),
        isTrue,
        reason: 'dawn never came');
    final dawn1 =
        (tester.widget(find.byKey(const ValueKey('mafia_dawn'))) as Text).data!;
    debugPrint('HOST: dawn1 "$dawn1"');
    expect(dawn1, contains('المافيا أخدت جيست'));
    await capture(tester, 'live_ma_host_dawn');
    // the guest screen needs a moment to show the dawn before the vote
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 3)));

    await tester.tap(find.byKey(const ValueKey('mafia_start_vote')));
    await tester.pump();
    expect(
        await waitFor(() => find
            .byKey(ValueKey('mafia_vote_${guestSeat == 2 ? 3 : 2}'))
            .evaluate()
            .isNotEmpty),
        isTrue,
        reason: 'vote list never opened');
    await capture(tester, 'live_ma_host_vote');
    await tester.tap(find.byKey(ValueKey('mafia_vote_${guestSeat == 2 ? 3 : 2}')));
    await tester.pump();

    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_over_title')).evaluate().isNotEmpty),
        isTrue,
        reason: 'game 1 never finished');
    final title1 = (tester.widget(find.byKey(const ValueKey('mafia_over_title')))
            as Text)
        .data!;
    final over1 = stateNow().debugState!;
    final scores1 = (over1['scores'] as List).cast<int>();
    debugPrint('HOST: game1 $title1 scores=$scores1 '
        'eliminated=${over1['eliminated']}');
    expect(title1, contains('المدنيون كسبوا'));
    expect(scores1[0], 0, reason: 'the mafia lost');
    expect(scores1[guestSeat], 3, reason: 'a winning villager scores +3');
    await capture(tester, 'live_ma_host_over');
    expect(await waitFor(() => File('${dir.path}/guest_saw_g1.txt').existsSync()),
        isTrue,
        reason: 'guest never confirmed seeing the game 1 result');

    await tester.tap(find.byKey(const ValueKey('mafia_again')));
    await tester.pump();
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('mafia_start')).evaluate().isNotEmpty),
        isTrue,
        reason: 'rematch never returned to the lobby');

    // ---------------------------------------------------------- game 2
    await tester.pumpWidget(app(rolesWithMafiaAt(guestSeat)));
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    await tester.tap(find.byKey(const ValueKey('mafia_start')));
    await tester.pump();
    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_peek')).evaluate().isNotEmpty),
        isTrue);
    await tester.tap(find.byKey(const ValueKey('mafia_peek')));
    await tester.pump();
    final card2 =
        (tester.widget(find.byKey(const ValueKey('mafia_card'))) as Text).data!;
    expect(card2, contains('من المدنيين'));
    await tester.tap(find.byKey(const ValueKey('mafia_ready')));
    await tester.pump();
    expect(await waitFor(() => File('${dir.path}/guest_role_g2.txt').existsSync()),
        isTrue);
    expect(File('${dir.path}/guest_role_g2.txt').readAsStringSync().trim(),
        contains('مافيا'));

    await tester.tap(find.byKey(const ValueKey('mafia_night_start')));
    await tester.pump();
    // I am a villager: act, then close the night (the mafia stays silent).
    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_act_done')).evaluate().isNotEmpty),
        isTrue);
    await tester.tap(find.byKey(const ValueKey('mafia_act_done')));
    await tester.pump();
    expect(
        await waitFor(() => find
            .byKey(const ValueKey('mafia_night_force'))
            .evaluate()
            .isNotEmpty),
        isTrue,
        reason: 'host never got the close-night button');
    await tester.tap(find.byKey(const ValueKey('mafia_night_force')));
    await tester.pump();
    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_dawn')).evaluate().isNotEmpty),
        isTrue,
        reason: 'dawn never came');
    final dawn2 =
        (tester.widget(find.byKey(const ValueKey('mafia_dawn'))) as Text).data!;
    debugPrint('HOST: dawn2 "$dawn2"');
    expect(dawn2, contains('عدّت بسلام'));
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 3)));

    await tester.tap(find.byKey(const ValueKey('mafia_start_vote')));
    await tester.pump();
    expect(
        await waitFor(() => find
            .byKey(ValueKey('mafia_vote_$guestSeat'))
            .evaluate()
            .isNotEmpty),
        isTrue);
    await tester.tap(find.byKey(ValueKey('mafia_vote_$guestSeat')));
    await tester.pump();

    // Bots vote for seat 0 (me) and the guest votes for me too -> I am out,
    // but 1 mafia vs 2 villagers is no win, so the game continues.
    expect(
        await waitFor(() => find
            .byKey(const ValueKey('mafia_elim_name'))
            .evaluate()
            .isNotEmpty),
        isTrue,
        reason: 'elimination screen never came');
    final elim =
        (tester.widget(find.byKey(const ValueKey('mafia_elim_name'))) as Text)
            .data!;
    final elimRole =
        (tester.widget(find.byKey(const ValueKey('mafia_elim_role'))) as Text)
            .data!;
    debugPrint('HOST: eliminated "$elim" / "$elimRole"');
    expect(elim, 'هوست');
    expect(elimRole, contains('من المدنيين'));
    await capture(tester, 'live_ma_host_eliminated');
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 3)));

    await tester.tap(find.byKey(const ValueKey('mafia_next')));
    await tester.pump();
    // Night 2: I am dead, so I only see the night and close it once the mafia
    // has chosen. The guest kills a bot on night 2.
    expect(
        await waitFor(() => find
            .byKey(const ValueKey('mafia_night_force'))
            .evaluate()
            .isNotEmpty),
        isTrue,
        reason: 'night 2 never started');
    await capture(tester, 'live_ma_host_dead');
    expect(await waitFor(() => File('${dir.path}/guest_killed.txt').existsSync(),
            timeoutMs: 60000),
        isTrue,
        reason: 'guest never reported its night 2 kill');
    // The night resolves by itself once every alive seat has acted; only close
    // it by hand if the mafia's kill did not finish it.
    if (find.byKey(const ValueKey('mafia_over_title')).evaluate().isEmpty) {
      await tester.tap(find.byKey(const ValueKey('mafia_night_force')));
      await tester.pump();
    }

    expect(
        await waitFor(() =>
            find.byKey(const ValueKey('mafia_over_title')).evaluate().isNotEmpty),
        isTrue,
        reason: 'game 2 never finished');
    final title2 = (tester.widget(find.byKey(const ValueKey('mafia_over_title')))
            as Text)
        .data!;
    final over2 = stateNow().debugState!;
    final scores2 = (over2['scores'] as List).cast<int>();
    debugPrint('HOST: game2 $title2 scores=$scores2');
    expect(title2, contains('المافيا كسبت'));
    expect(scores2[guestSeat], 3, reason: 'the winning mafia guest scores +3');
    expect(scores2[0], 0);
    await capture(tester, 'live_ma_host_over2');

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
