import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:shella/games/online/pair_quiz_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// Host must leave the lobby on its own (the server never echoes a move to
/// its sender) and land on the first subject's question.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'current_user_name': 'عابد'});
    AudioService.mutedForTests = true;
  });

  setUp(() {
    SocketService.debugSocket = sio.io('http://127.0.0.1:9', <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'reconnection': false,
      'forceNew': true,
      'multiplex': false,
    });
    SocketService.isTesting = true;
    VoiceChatService.disabled = true;
  });

  tearDown(() async {
    VoiceChatService.disabled = false;
    SocketService.debugSocket?.dispose();
    SocketService.debugSocket = null;
    SocketService.isTesting = false;
  });

  testWidgets('host starts and sees its own question as the subject',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: PairQuizOnline(
          isHost: true,
          roomCode: '12345',
          playerName: 'المضيف',
          roomPlayers: [
            {'id': 'host-id', 'name': 'المضيف', 'isHost': true},
            {'id': 'guest-id', 'name': 'ضيف'},
          ],
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('ابدأ اللعبة'), findsOneWidget);
    await tester.tap(find.text('ابدأ اللعبة'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('انت المحور 👑'), findsOneWidget);
    expect(find.text('الجولة 1 من 2'), findsOneWidget);

    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
