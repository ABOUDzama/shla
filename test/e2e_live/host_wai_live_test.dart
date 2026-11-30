@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/who_am_i_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// LIVE two-process play-through, HOST side, who_am_i. Two cards: start,
/// reveal a hint, correct-guess (overlay), next card, hint, show answer.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HOST: live who_am_i play-through vs real guest', (tester) async {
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
    final dir = Directory('/tmp/shla_live_wai')..createSync(recursive: true);
    File('${dir.path}/room_code.txt').writeAsStringSync(roomCode!);
    await tester.runAsync(() => socket.setRoomContext(roomCode!, 'هوست'));
    debugPrint('HOST: room $roomCode created');

    expect(await waitFor(() => players.length == 2), isTrue,
        reason: 'guest never joined');
    await tester.runAsync(() async {
      socket.socket.emit(
          'select_game', {'roomCode': roomCode, 'gameName': 'who_am_i'});
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: WhoAmIGameOnline(
          isHost: true,
          roomCode: roomCode!,
          playerName: 'هوست',
          roomPlayers: players,
        ),
      ),
    );
    await waitFor(() => true, stepMs: 800, timeoutMs: 1000);

    File('${dir.path}/host_ready.txt').writeAsStringSync('1');
    expect(await waitFor(() => File('${dir.path}/guest_ready.txt').existsSync()),
        isTrue,
        reason: 'guest never signaled readiness');

    bool hintsHidden() =>
        find.textContaining('المضيف سيكشف التلميحات').evaluate().isNotEmpty;

    // ---- Card 1: hint, then correct guess (overlay) ----
    await tester.tap(find.textContaining('ابدأ التحدي'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('تلميح 💡').evaluate().isNotEmpty),
        isTrue,
        reason: 'game never started');

    await tester.tap(find.textContaining('تلميح 💡'));
    await tester.pump();
    expect(await waitFor(() => !hintsHidden()), isTrue,
        reason: 'hint never revealed');

    await tester.tap(find.textContaining('عرفها!'));
    await tester.pump();
    // Dismiss the result overlay (it covers the controls).
    if (await waitFor(
        () => find.textContaining('عرف الإجابة بذكاء').evaluate().isNotEmpty,
        timeoutMs: 10000)) {
      await tester.tap(find.textContaining('عرف الإجابة بذكاء'));
      await tester.pump();
    }
    expect(
        await waitFor(() =>
            find.textContaining('الشخصية التالية').evaluate().isNotEmpty),
        isTrue,
        reason: 'next-card button never appeared');
    expect(
        await waitFor(() => File('${dir.path}/guest_saw_r1.txt').existsSync()),
        isTrue,
        reason: 'guest never saw card 1 answer');

    // ---- Card 2: hint, then show answer ----
    await tester.tap(find.textContaining('الشخصية التالية'));
    await tester.pump();
    expect(
        await waitFor(
            () => find.textContaining('تلميح 💡').evaluate().isNotEmpty),
        isTrue,
        reason: 'card 2 never started');

    await tester.tap(find.textContaining('تلميح 💡'));
    await tester.pump();
    expect(await waitFor(() => !hintsHidden()), isTrue,
        reason: 'card 2 hint never revealed');

    await tester.tap(find.textContaining('كشف ✅'));
    await tester.pump();
    expect(
        await waitFor(() =>
            find.textContaining('الشخصية التالية').evaluate().isNotEmpty),
        isTrue,
        reason: 'answer never revealed on card 2');
    expect(
        await waitFor(() => File('${dir.path}/guest_saw_r2.txt').existsSync()),
        isTrue,
        reason: 'guest never saw card 2 answer');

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
