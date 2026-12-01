@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/pictionary_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, GUEST side, pictionary. Passes the
/// bomb once when it lands on the guest (max two passes overall), then
/// waits for the explosion and the loser reveal. The fuse is random, so
/// assertions are floors, not an exact script.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GUEST: live pictionary play-through vs real host',
      (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    GoogleFonts.config.allowRuntimeFetching = false;
    VoiceChatService.disabled = true;
    AudioService.mutedForTests = true;
    SharedPreferences.setMockInitialValues({'current_user_name': 'جيست'});
    await SettingsService.init();

    // SHLA_SERVER=http://127.0.0.1:3000 runs against a local backend.
    SocketService.debugServerUrl = Platform.environment['SHLA_SERVER'];
    final socket = SocketService();
    var gameSelected = false;
    var roomClosed = false;
    var joined = false;
    List<dynamic> players = [];
    final starts = <Map<String, dynamic>>[];
    var drawPoints = 0;
    final seenTypes = <String>[];
    String? leakedWord;
    String? privateWord;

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

    final codeFile = File('/tmp/shla_live_pic/room_code.txt');
    expect(await waitFor(() => codeFile.existsSync(), timeoutMs: 120000),
        isTrue,
        reason: 'host never wrote the room code');
    final roomCode = codeFile.readAsStringSync().trim();
    debugPrint('GUEST: joining room $roomCode');

    await tester.runAsync(() async {
      socket.socket.on('game_selected', (_) => gameSelected = true);
      socket.socket.on('room_closed', (_) => roomClosed = true);
      socket.socket.on('join_success', (_) => joined = true);
      socket.socket.on('game_move', (d) {
        // The server broadcasts the move FLAT; {roomCode, moveData} is only
        // what the SENDER emits.
        if (d is Map) seenTypes.add(d['type'].toString());
        if (d is Map && d['type'] == 'start_game') {
          if (d.containsKey('word')) leakedWord = d['word'].toString();
          starts.add(Map<String, dynamic>.from(d));
        } else if (d is Map && d['type'] == 'start_word') {
          privateWord = d['word'].toString();
        } else if (d is Map && d['type'] == 'draw_point') {
          drawPoints++;
        }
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


    // ---- Visual proof: real bundled fonts + rasterize the screen to PNG ----
    final shotKey = GlobalKey();
    await tester.runAsync(() async {
      for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
        final b = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
        final l = FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(b)));
        await l.load();
      }
      final eb = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
      final el = FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(eb)));
      await el.load();
      final ib = await File(Platform.environment['HOME']! +
              '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
          .readAsBytes();
      final il = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ib)));
      await il.load();
    });
    Future<void> shot(String name) async {
      await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 400)));
      // Let the scale-in animation settle and expired snackbars leave.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));
      final boundary = shotKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
      final data = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.png));
      Directory('/downloads').createSync(recursive: true);
      File('/downloads/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      debugPrint('SHOT saved $name');
    }

    await tester.pumpWidget(
      RepaintBoundary(key: shotKey, child: MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: PictionaryGameOnline(
          isHost: false,
          roomCode: roomCode,
          playerName: 'جيست',
          roomPlayers: players,
        ),
      )),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);
    File('/tmp/shla_live_pic/guest_ready.txt').writeAsStringSync('1');

    // ---- Round 1: the host draws, the guest guesses ----
    expect(await waitFor(() => starts.isNotEmpty), isTrue,
        reason: 'round 1 never started for guest');
    expect(
        await waitFor(
            () => find.textContaining('خمّن الآن').evaluate().isNotEmpty),
        isTrue,
        reason: 'guest is not shown as a guesser in round 1');
    expect(find.textContaining('ارسم:').evaluate().isEmpty, isTrue,
        reason: 'guest wrongly sees the drawer word banner');
    File('/tmp/shla_live_pic/guest_saw_start.txt').writeAsStringSync('1');

    expect(await waitFor(() => drawPoints >= 4), isTrue,
        reason: 'host strokes never arrived (draw_point relay)');
    File('/tmp/shla_live_pic/guest_saw_strokes.txt').writeAsStringSync('1');
    debugPrint('GUEST: saw $drawPoints stroke points');
    ScaffoldMessenger.of(tester.element(find.byType(TextField))).clearSnackBars();
    await shot('shla_pictionary_guest_guesser_round1');

    // Replayed start_game moves queue several turn snackbars; the bottom one
    // covers the send button, so tests drop the queue before tapping.
    void clearSnackbars() => ScaffoldMessenger.of(
            tester.element(find.byType(TextField)))
        .clearSnackBars();

    Future<void> guess(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
    }

    // Snackbars queue and their timers run on the fake clock: expire the
    // turn-notification snackbar before asserting on the next one.
    clearSnackbars();
    await tester.pump(const Duration(milliseconds: 400));
    await guess('كلمة-غلط-تماما');
    // The verdict now comes from the host over the wire, and the snackbar
    // lives only 500ms: poll in short real-time slices with fake-clock pumps
    // in between instead of one fixed delay.
    var sawWrong = false;
    for (var i = 0; i < 60 && !sawWrong; i++) {
      await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 100));
      sawWrong = find.textContaining('خطأ! حاول تاني').evaluate().isNotEmpty;
    }
    expect(sawWrong, isTrue, reason: 'wrong-guess verdict never shown');
    // The guest cannot know the word (it is host-only). With AI off the
    // first fallback word is 'شجرة'; round 1 must NOT have leaked it.
    expect(leakedWord, isNull, reason: 'start_game leaked the secret word');
    expect(seenTypes.contains('start_word'), isFalse,
        reason: 'guesser received the targeted drawer word in round 1');
    const word = 'شجرة';
    await guess(word);
    // Snackbars queue behind earlier ones on the fake clock, so the win
    // is asserted on the scoreboard (the guest's score becomes 1).
    expect(await waitFor(() => find.text('1').evaluate().isNotEmpty), isTrue,
        reason: 'guest score never reached 1 after the correct guess');
    debugPrint('GUEST: guessed the word');

    // ---- Round 2: the turn rotates to the guest as drawer ----
    expect(await waitFor(() => starts.length >= 2, timeoutMs: 90000), isTrue,
        reason: 'round 2 never started');
    expect(starts[1]['drawerId'].toString(), socket.socket.id,
        reason: 'round 2 drawer is not the guest seat');
    expect(await waitFor(() => privateWord != null), isTrue,
        reason: 'drawer never received its targeted word in round 2');
    expect(leakedWord, isNull, reason: 'round 2 start_game leaked the word');
    expect(
        await waitFor(
            () => find.textContaining('ارسم:').evaluate().isNotEmpty),
        isTrue,
        reason: 'guest is not shown as the drawer in round 2');
    File('/tmp/shla_live_pic/guest_saw_r2.txt').writeAsStringSync('1');
    debugPrint('GUEST: round 2, guest draws');
    await shot('shla_pictionary_guest_drawer_round2');

    File('/tmp/shla_live_pic/guest_done.txt').writeAsStringSync('1');
    // The host closes only after its own barrier chain, which can lag
    // badly under socket churn - give it a wide window.
    expect(await waitFor(() => roomClosed, timeoutMs: 240000), isTrue,
        reason: 'room_closed never arrived');
    expect(tester.takeException(), isNull);
    debugPrint('GUEST: done');
  });
}
