@Timeout(Duration(minutes: 8))
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'package:shella/games/online/just_one_game_online.dart';
import 'shot_util.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE كلمة واحدة, HOST side, 4 seats: the real host screen (this process),
/// the real guest screen (second process), and two plain socket.io clients
/// that take the other seats over the same wire protocol.
///
/// Three turns on a 3-card deck:
///   turn 1 - the host guesses: the guest and bot1 both write "صوت" (both
///            cancelled), bot2 keeps "برد"; the host types the mystery and wins.
///   turn 2 - the guest guesses: the host and bot1 both write "نجم" (both
///            cancelled), bot2 keeps "ليل"; the guest types the mystery.
///   turn 3 - bot1 guesses and skips: the host and bot2 both write "ضحك"
///            (both cancelled), the guest keeps "ظل"; the deck runs out.
class Bot {
  final String name;
  late final io.Socket s;
  String? sid;
  Map<String, dynamic>? state;
  final Map<int, String> secrets = {};
  final Set<int> clueSent = {};
  final Set<int> guessSent = {};
  Bot(this.name);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live just-one play-through vs real guest + 2 bots',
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
    SocketService.debugServerUrl = Platform.environment['SHLA_SERVER'];
    final url = Platform.environment['SHLA_SERVER'] ??
        'https://elshla-production.onrender.com';

    final socket = SocketService();
    String? roomCode;
    List<dynamic> players = [];
    final bot1 = Bot('لاعب٢');
    final bot2 = Bot('لاعب٣');
    final bots = [bot1, bot2];

    // What each bot writes, by turn. Words chosen outside the 13-card deck.
    final botWords = <int, Map<String, String>>{
      0: {'لاعب٢': 'صوت', 'لاعب٣': 'برد'},
      1: {'لاعب٢': 'نجم', 'لاعب٣': 'ليل'},
      2: {'لاعب٣': 'ضحك'},
    };

    final dir = Directory('/tmp/shla_live_jo');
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

    // The guest process joins on its own. It must land in seat 1, so the
    // bots wait for it (raw wait: no widget is pumped yet).
    Future<bool> waitRaw(bool Function() cond, {int timeoutMs = 90000}) async {
      final sw = Stopwatch()..start();
      while (sw.elapsedMilliseconds < timeoutMs) {
        await tester
            .runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
        if (cond()) return true;
      }
      return false;
    }

    expect(await waitRaw(() => players.length >= 2), isTrue,
        reason: 'the real guest never joined');

    // The bots join here.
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
              : (d is Map
                  ? Map<String, dynamic>.from(d)
                  : <String, dynamic>{});
          if (m['type'] == 'secret') {
            b.secrets[m['turn'] as int? ?? 0] = m['mystery']?.toString() ?? '';
            return;
          }
          if (m['type'] != 'state') return;
          b.state = m;
          final names =
              (m['names'] as List? ?? const []).map((e) => e.toString()).toList();
          final seat = names.indexOf(b.name);
          if (seat < 0) return;
          final turn = m['turn'] as int? ?? 0;
          final per = m['cluesPerWriter'] as int? ?? 1;
          if (m['phase'] == 'clue' && seat != (m['guesser'] as int? ?? -1)) {
            final word = botWords[turn]?[b.name];
            final counts = (m['counts'] as Map?) ?? const {};
            final mine = counts['$seat'] as int? ?? 0;
            if (word != null && mine < per && !b.clueSent.contains(turn)) {
              b.clueSent.add(turn);
              b.s.emit('game_move', {
                'roomCode': roomCode,
                'moveData': {
                  'type': 'clue',
                  'sid': b.sid,
                  'name': b.name,
                  'seat': seat,
                  'clue': word,
                },
              });
            }
          }
          if (m['phase'] == 'guess' &&
              seat == (m['guesser'] as int? ?? -1) &&
              !b.guessSent.contains(turn)) {
            b.guessSent.add(turn);
            b.s.emit('game_move', {
              'roomCode': roomCode,
              'moveData': {
                'type': 'guess',
                'sid': b.sid,
                'name': b.name,
                'seat': seat,
                'skip': true,
                'guess': '',
              },
            });
          }
        });
        await Future.delayed(const Duration(milliseconds: 600));
      }
    });
    expect(await waitFor(() => players.length == 4), isTrue,
        reason: 'the guest and the bots never filled the room');
    List<String> names() =>
        [for (final p in players) ((p as Map)['name'] ?? p['playerName']).toString()];
    expect(names(), ['هوست', 'جيست', 'لاعب٢', 'لاعب٣'],
        reason: 'seat order decides whose turn it is');
    final guestSeat = names().indexOf('جيست');
    final bot1Seat = names().indexOf('لاعب٢');
    final bot2Seat = names().indexOf('لاعب٣');

    await tester.runAsync(() async {
      socket.socket
          .emit('select_game', {'roomCode': roomCode, 'gameName': 'just_one'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(shotApp(JustOneGameOnline(
      isHost: true,
      roomCode: roomCode!,
      playerName: 'هوست',
      roomPlayers: players,
      debugCards: 3,
    )));
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);

    JustOneGameOnlineState stateNow() =>
        tester.state<JustOneGameOnlineState>(find.byType(JustOneGameOnline));
    Map<String, dynamic> st() => stateNow().debugState!;

    await capture(tester, 'live_jo_host_setup');
    File('${dir.path}/host_ready.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_ready.txt').existsSync()),
        isTrue,
        reason: 'guest never signaled readiness');

    await tester.tap(find.byKey(const ValueKey('jo_start')));
    await tester.pump();

    // ------------------------------------------------------------- turn 1
    expect(await waitFor(() => stateNow().debugState?['phase'] == 'clue'), isTrue,
        reason: 'the clue phase never started');
    expect((st()['guesser'] as int), 0, reason: 'the host guesses first');
    expect(find.byKey(const ValueKey('jo_blind')), findsOneWidget,
        reason: 'the guesser must be told to look away');
    expect(find.byKey(const ValueKey('jo_clue_field')), findsNothing,
        reason: 'the guesser may not write a clue');
    expect((st()['names'] as List).length, 4);
    expect((st()['cluesPerWriter'] as int), 1, reason: '4 seats = one clue each');
    final mystery0 = stateNow().debugMystery;
    expect(mystery0, isNotNull);
    debugPrint('HOST: turn 1 mystery "$mystery0"');
    await capture(tester, 'live_jo_host_blind');

    expect(await waitFor(() => (st()['submitted'] as List).length == 3), isTrue,
        reason: 'the three clue-givers never finished');
    expect(await waitFor(() => stateNow().debugState?['phase'] == 'compare'), isTrue,
        reason: 'the comparison never ran');
    final cmp0 = st();
    final kept0 = (cmp0['kept'] as List).map((e) => Map.from(e as Map)).toList();
    final canc0 =
        (cmp0['cancelled'] as List).map((e) => Map.from(e as Map)).toList();
    debugPrint('HOST: turn 1 kept=$kept0 cancelled=$canc0');
    expect(find.byKey(const ValueKey('jo_compare_title')), findsOneWidget);
    // The identical pair cancels BOTH, the third clue survives.
    expect(canc0.length, 2, reason: 'both "صوت" clues must be cancelled');
    expect(canc0.every((c) => c['text'] == 'صوت'), isTrue);
    expect([for (final c in canc0) c['seat']],
        containsAll(['$guestSeat', '$bot1Seat']));
    expect(kept0.length, 1, reason: 'one clue must survive the comparison');
    expect(kept0.first['text'], 'برد');
    expect(kept0.first['seat'], '$bot2Seat');
    await capture(tester, 'live_jo_host_compare');

    await tester.tap(find.byKey(const ValueKey('jo_to_guess')));
    await tester.pump();
    expect(await waitFor(() => stateNow().debugState?['phase'] == 'guess'), isTrue,
        reason: 'the guess phase never started');
    expect(find.byKey(const ValueKey('jo_guess_field')), findsOneWidget);
    await tester.enterText(
        find.byKey(const ValueKey('jo_guess_field')), mystery0!);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('jo_guess_send')));
    await tester.pump();
    expect(await waitFor(() => stateNow().debugState?['phase'] == 'turnEnd'), isTrue,
        reason: 'the turn never closed');
    final end0 = st();
    expect(end0['lastResult'], 'correct', reason: 'the right word must score');
    expect((end0['won'] as int), 1);
    expect((end0['deckLeft'] as int), 2, reason: 'a correct card leaves the deck');
    final result0 =
        (tester.widget(find.byKey(const ValueKey('jo_result'))) as Text).data!;
    expect(result0, contains('صح'));
    await capture(tester, 'live_jo_host_turnend');

    await tester.tap(find.byKey(const ValueKey('jo_next')));
    await tester.pump();

    // ------------------------------------------------------------- turn 2
    expect(
        await waitFor(() => stateNow().debugState?['phase'] == 'clue' && (stateNow().debugState?['turn'] as int? ?? -1) == 1),
        isTrue,
        reason: 'turn 2 never started');
    expect((st()['guesser'] as int), guestSeat, reason: 'the guest guesses turn 2');
    expect(find.byKey(const ValueKey('jo_mystery')), findsOneWidget,
        reason: 'the host must see the mystery when it gives a clue');
    final mystery1 = stateNow().debugMystery;
    expect(mystery1, isNotNull);
    expect(mystery1, isNot(mystery0), reason: 'the deck moved on');
    File('${dir.path}/mystery_1.txt').writeAsStringSync(mystery1!);
    debugPrint('HOST: turn 2 mystery "$mystery1"');
    await capture(tester, 'live_jo_host_clue');

    // The two-word refusal is checked on the guest phone (guest_jo_live_test);
    // here the host writes its real clue.
    await tester.enterText(find.byKey(const ValueKey('jo_clue_field')), 'نجم');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('jo_clue_send')));
    await tester.pump();
    expect(
        await waitFor(() =>
            (stateNow().debugState?['submitted'] as List).length == 3),
        isTrue,
        reason: 'the clue-givers never finished');
    expect(await waitFor(() => stateNow().debugState?['phase'] == 'compare'),
        isTrue);
    final cmp1 = st();
    final canc1 =
        (cmp1['cancelled'] as List).map((e) => Map.from(e as Map)).toList();
    final kept1 = (cmp1['kept'] as List).map((e) => Map.from(e as Map)).toList();
    debugPrint('HOST: turn 2 kept=$kept1 cancelled=$canc1');
    expect(canc1.length, 2, reason: 'both "نجم" clues must be cancelled');
    expect(canc1.every((c) => c['text'] == 'نجم'), isTrue);
    expect(kept1.length, 1);
    expect(kept1.first['text'], 'ليل');

    await tester.tap(find.byKey(const ValueKey('jo_to_guess')));
    await tester.pump();
    expect(await waitFor(() => stateNow().debugState?['phase'] == 'guess'), isTrue);
    expect(find.byKey(const ValueKey('jo_guess_field')), findsNothing,
        reason: 'only the guesser types the guess');
    expect(await waitFor(() => stateNow().debugState?['phase'] == 'turnEnd', timeoutMs: 60000),
        isTrue,
        reason: 'the guest never guessed');
    final end1 = st();
    debugPrint('HOST: turn 2 result ${end1['lastResult']} won=${end1['won']}');
    expect(end1['lastResult'], 'correct',
        reason: 'the guest typed the mystery the host wrote out');
    expect((end1['won'] as int), 2);
    expect((end1['deckLeft'] as int), 1);

    await tester.tap(find.byKey(const ValueKey('jo_next')));
    await tester.pump();

    // ------------------------------------------------------------- turn 3
    expect(
        await waitFor(() => stateNow().debugState?['phase'] == 'clue' && (stateNow().debugState?['turn'] as int? ?? -1) == 2),
        isTrue,
        reason: 'turn 3 never started');
    expect((st()['guesser'] as int), bot1Seat, reason: 'bot1 guesses turn 3');
    expect(find.byKey(const ValueKey('jo_mystery')), findsOneWidget);
    expect(await waitFor(() => bot1.secrets.containsKey(2), timeoutMs: 1500),
        isFalse,
        reason: 'the guesser must never be sent the mystery');
    await tester.enterText(find.byKey(const ValueKey('jo_clue_field')), 'ضحك');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('jo_clue_send')));
    await tester.pump();
    expect(await waitFor(() => (st()['submitted'] as List).length == 3), isTrue,
        reason: 'the clue-givers never finished turn 3');
    expect(await waitFor(() => stateNow().debugState?['phase'] == 'compare'), isTrue);
    final kept2 = (st()['kept'] as List).map((e) => Map.from(e as Map)).toList();
    final canc2 =
        (st()['cancelled'] as List).map((e) => Map.from(e as Map)).toList();
    debugPrint('HOST: turn 3 kept=$kept2 cancelled=$canc2');
    expect(kept2.length, 1);
    expect(kept2.first['text'], 'ظل');
    expect(canc2.length, 2);

    await tester.tap(find.byKey(const ValueKey('jo_to_guess')));
    await tester.pump();
    expect(await waitFor(() => stateNow().debugState?['phase'] == 'guess'), isTrue);
    expect(await waitFor(() => stateNow().debugState?['phase'] == 'turnEnd', timeoutMs: 60000),
        isTrue,
        reason: 'the bot never skipped');
    final end2 = st();
    expect(end2['lastResult'], 'skip', reason: 'a skip is not a wrong guess');
    expect((end2['won'] as int), 2);
    expect((end2['deckLeft'] as int), 0, reason: 'the last card left the deck');

    await tester.tap(find.byKey(const ValueKey('jo_next')));
    await tester.pump();

    // --------------------------------------------------------------- over
    expect(await waitFor(() => stateNow().debugState?['phase'] == 'over'), isTrue,
        reason: 'the final screen never came');
    expect(
        await waitFor(
            () => find.byKey(const ValueKey('jo_over_score')).evaluate().isNotEmpty),
        isTrue);
    final over = st();
    final scoreText =
        (tester.widget(find.byKey(const ValueKey('jo_over_score'))) as Text).data!;
    final ratingText =
        (tester.widget(find.byKey(const ValueKey('jo_over_title'))) as Text).data!;
    final personal = Map<String, dynamic>.from(over['personalWins'] as Map);
    debugPrint('HOST: over "$scoreText" rating="$ratingText" '
        'personal=$personal secrets=${bot1.secrets.keys}/${bot2.secrets.keys}');
    expect(scoreText, '2 / 3');
    expect(ratingText, 'جربوا تاني.. وتاني! 😅');
    expect(personal['هوست'], 1);
    expect(personal['جيست'], 1);
    expect(bot1.secrets.containsKey(2), isFalse,
        reason: 'the guesser bot was never sent turn 3\'s mystery');
    expect(bot2.secrets.containsKey(2), isTrue,
        reason: 'the clue-giver bot must get the mystery');
    await capture(tester, 'live_jo_host_over');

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
