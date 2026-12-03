import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:shella/games/online/wink_murder_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// The host deals roles to itself locally (the server never echoes a move to
/// its sender), then reaches the table after confirming its role.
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

  testWidgets('host gets a role and reaches the table', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: WinkMurderOnline(
          isHost: true,
          roomCode: '12345',
          playerName: 'المضيف',
          roomPlayers: [
            {'id': 'host-id', 'name': 'المضيف', 'isHost': true},
            {'id': 'g1', 'name': 'كريم'},
            {'id': 'g2', 'name': 'سارة'},
            {'id': 'g3', 'name': 'منة'},
          ],
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('ابدأ اللعبة'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('دورك'), findsOneWidget);

    await tester.tap(find.text('تمام، شفت دوري'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('المحقق:'), findsOneWidget);
    expect(find.textContaining('كريم'), findsWidgets);

    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
