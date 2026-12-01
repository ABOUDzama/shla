@Timeout(Duration(minutes: 8))
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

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
class Bot {
  final String name;
  late final io.Socket s;
  String? sid;
  int keyMsgs = 0;
  List<int>? key;
  Map<String, dynamic>? state;
  bool keyBeforeOver = false;
  bool gotReset = false;
  Bot(this.name);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('CN host screen vs 3 live bots', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    GoogleFonts.config.allowRuntimeFetching = false;
    VoiceChatService.disabled = true;
    AudioService.mutedForTests = true;
    SharedPreferences.setMockInitialValues({'current_user_name': 'هوست'});
    await SettingsService.init();
    SocketService.debugServerUrl = Platform.environment['SHLA_SERVER'];
    final url = Platform.environment['SHLA_SERVER'] ??
        'https://elshla-production.onrender.com';

    final socket = SocketService();
    String? roomCode;
    List<dynamic> players = [];
    final bots = [Bot('لاعب١'), Bot('لاعب٢'), Bot('لاعب٣')];

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        try {
          socket.socket.emit('close_room', {'roomCode': roomCode});
          await Future.delayed(const Duration(milliseconds: 500));
          for (final b in bots) {
            b.s.dispose();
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

    await tester.runAsync(() async {
      socket.socket.on('room_created', (d) => roomCode = (d as Map)['roomCode']?.toString());
      socket.socket.on('players_updated', (d) {
        players = List.from((d as Map)['players'] ?? []);
      });
      socket.initSocket();
      final sw = Stopwatch()..start();
      while (!socket.isConnected && sw.elapsedMilliseconds < 70000) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
      socket.socket.emit('create_room', {'playerName': 'هوست', 'avatar': null});
      while (roomCode == null && sw.elapsedMilliseconds < 100000) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    });
    expect(roomCode, isNotNull);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));

    // Bots join over the same protocol.
    await tester.runAsync(() async {
      for (final b in bots) {
        b.s = io.io(url, <String, dynamic>{
          'transports': ['websocket'],
          'forceNew': true,
          'autoConnect': true,
        });
        b.s.onConnect((_) {
          b.sid = b.s.id;
          b.s.emit('join_room', {'roomCode': roomCode, 'playerName': b.name, 'avatar': null});
        });
        b.s.onDisconnect((r) => debugPrint('BOT ${b.name} disconnected $r'));
        b.s.onConnect((_) => debugPrint('BOT ${b.name} connected ${b.s.id}'));
        b.s.on('game_move', (d) {
          try {
            debugPrint('BOT ${b.name} got ${(d as Map)['type'] ?? (d['moveData'] as Map?)?['type']} rev=${d['rev']}');
          } catch (_) {}
          final m = d is Map && d['moveData'] is Map ? d['moveData'] as Map : (d is Map ? d : {});
          if (m['type'] == 'key') {
            b.keyMsgs++;
            b.key = [for (final x in m['key']) x as int];
          } else if (m['type'] == 'state') {
            if (m['key'] != null && m['phase'] != 'over') b.keyBeforeOver = true;
            b.state = Map<String, dynamic>.from(m);
          } else if (m['type'] == 'reset') {
            b.gotReset = true;
            b.state = null;
            b.key = null;
          }
        });
        await Future.delayed(const Duration(milliseconds: 700));
      }
    });
    expect(await waitFor(() => players.length == 4), isTrue, reason: 'bots never joined');
    await tester.runAsync(() async {
      socket.socket.emit('select_game', {'roomCode': roomCode, 'gameName': 'codenames'});
      await Future.delayed(const Duration(milliseconds: 400));
    });

    // Real fonts, so the PNG is a faithful render.
    await tester.runAsync(() async {
      for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
        final b = await File('assets/fonts/Cairo-$n.ttf').readAsBytes();
        await (FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(b)))).load();
      }
      final eb = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
      await (FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(eb)))).load();
      final ib = await File(Platform.environment['HOME']! +
              '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
          .readAsBytes();
      await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ib)))).load();
    });
    final shotKey = GlobalKey();
    Future<void> shot(String name) async {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(seconds: 4));
      final boundary = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
      final data = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
      Directory('/downloads').createSync(recursive: true);
      File('/downloads/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    }

    await tester.pumpWidget(RepaintBoundary(
      key: shotKey,
      child: MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: CodenamesGameOnline(
          isHost: true,
          roomCode: roomCode!,
          playerName: 'هوست',
          roomPlayers: players,
        ),
      ),
    ));
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    CodenamesGameOnlineState st() =>
        tester.state<CodenamesGameOnlineState>(find.byType(CodenamesGameOnline));

    expect(find.byKey(const ValueKey('cn_start')), findsOneWidget);
    await shot('cn_live_teams_host');
    await tester.tap(find.byKey(const ValueKey('cn_start')));
    await tester.pump();
    expect(await waitFor(() => st().debugState != null && bots.every((b) => b.state != null)),
        isTrue, reason: 'first snapshot did not reach every bot');
    await shot('cn_live_start_host');

    int botSeat(Bot b) => (st().debugState!['names'] as List).indexOf(b.name);
    final rng = DateTime.now().microsecondsSinceEpoch;
    var shotTaken = false;
    final sw = Stopwatch()..start();
    var lastTag = '';
    while (sw.elapsedMilliseconds < 300000) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 100));
      final s = st().debugState!;
      if (s['phase'] == 'over') break;
      final tag = '${s['rev']}';
      final spies = (s['spies'] as List).cast<int>();
      final teams = [
        for (final t in s['teams'] as List) [for (final x in t as List) x as int],
      ];
      final team = s['team'] as int;
      final hostKey = st().debugKey;
      final key = hostKey ?? bots.map((b) => b.key).whereType<List<int>>().firstOrNull;
      if (s['phase'] == 'clue') {
        if (spies[team] == 0) {
          if (tag == lastTag || hostKey == null) continue;
          lastTag = tag;
          await tester.enterText(find.byKey(const ValueKey('cn_clue_field')), 'اشارة');
          await tester.tap(find.byKey(const ValueKey('cn_num_9')));
          await tester.pump();
          if (!shotTaken) {
            await shot('cn_live_clue_host');
            shotTaken = true;
          }
          await tester.tap(find.byKey(const ValueKey('cn_send_clue')));
          await tester.pump();
        } else {
          final b = bots.firstWhere((b) => botSeat(b) == spies[team]);
          if (b.key == null || tag == lastTag) continue;
          lastTag = tag;
          await tester.runAsync(() async => b.s.emit('game_move', {
                'roomCode': roomCode,
                'moveData': {'type': 'intent', 'sid': b.s.id, 'kind': 'clue', 'word': 'اشارة', 'number': 9},
              }));
        }
      } else if (s['phase'] == 'guessing' && key != null) {
        if (tag == lastTag) continue;
        final rev = Map<String, dynamic>.from(s['revealed'] as Map);
        final mine = [for (var i = 0; i < 25; i++) if (!rev.containsKey('$i') && key[i] == team) i];
        // Every 7th guess a bot guesser hits a random open card (exercises
        // bystander / opponent-agent turn ends too).
        final open = [for (var i = 0; i < 25; i++) if (!rev.containsKey('$i')) i];
        final pick = ((int.parse(tag) + rng) % 7 == 0)
            ? open[(int.parse(tag) * 7) % open.length]
            : mine.first;
        lastTag = tag;
        if (teams[team].contains(0)) {
          await tester.tap(find.byKey(ValueKey('cn_card_$pick')));
          await tester.pump();
        } else {
          final b = bots.firstWhere((b) => teams[team].contains(botSeat(b)));
          await tester.runAsync(() async => b.s.emit('game_move', {
                'roomCode': roomCode,
                'moveData': {'type': 'intent', 'sid': b.s.id, 'kind': 'guess', 'index': pick},
              }));
        }
      }
    }
    expect(st().debugState!['phase'], 'over', reason: 'game never finished');
    await waitFor(() => bots.every((b) => b.state?['phase'] == 'over'), timeoutMs: 20000);
    debugPrint('BOTS ${bots.map((b) => '${b.name}:${b.state?['phase']}:${b.state?['rev']}').toList()} host=${st().debugState!['rev']}');
    expect(bots.every((b) => b.state?['phase'] == 'over'), isTrue, reason: 'a bot never saw game over');
    expect(find.byKey(const ValueKey('cn_over')), findsOneWidget);
    await shot('cn_live_over_host');

    final over = st().debugState!;
    final fullKey = (over['key'] as List).cast<int>();
    expect([for (var k = 0; k < 4; k++) fullKey.where((x) => x == k).length], [9, 8, 7, 1]);
    for (final b in bots) {
      expect(b.keyBeforeOver, isFalse, reason: '${b.name} saw a key in a public snapshot');
      expect(b.state!['key'], fullKey, reason: 'bot final key differs');
      final isSpy = (over['spies'] as List).contains(botSeat(b));
      if (isSpy) {
        expect(b.key, fullKey, reason: '${b.name} spymaster key != final key');
      } else {
        expect(b.keyMsgs, 0, reason: '${b.name} is not a spymaster but got the key');
      }
    }
    // Rematch: host back to team setup, bots told to reset.
    await tester.tap(find.byKey(const ValueKey('cn_again')));
    await tester.pump();
    expect(find.byKey(const ValueKey('cn_start')), findsOneWidget);
    expect(await waitFor(() => bots.every((b) => b.gotReset), timeoutMs: 20000), isTrue);
    debugPrint('CN_BOTS_RESULT rev=${over['rev']} winner=${over['winner']} assassin=${over['assassinEnd']} spies=${over['spies']} keyMsgs=${bots.map((b) => b.keyMsgs).toList()}');
  });
}
