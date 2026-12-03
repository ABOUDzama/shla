import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:shella/games/online/ludo_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// The host starts a match on its own and gets the dice button.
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

  testWidgets('host starts and can roll the dice', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: LudoOnline(
          isHost: true,
          roomCode: '12345',
          playerName: 'المضيف',
          roomPlayers: [
            {'id': 'host-id', 'name': 'المضيف', 'isHost': true},
            {'id': 'g1', 'name': 'كريم'},
          ],
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('ابدأ اللعبة'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('دورك'), findsOneWidget);
    expect(find.text('ارمي النرد 🎲'), findsOneWidget);

    await tester.tap(find.text('ارمي النرد 🎲'));
    await tester.pump(const Duration(milliseconds: 300));
    // Either the dice shows (a move is possible) or the turn already passed
    // because the roll had no legal move; either way the button is gone.
    expect(find.text('ارمي النرد 🎲'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();
  });
}
