import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:shella/games/online/three_rounds_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// The host starts a turn on its own (no echo from the server): teams are
/// split, a cluegiver is named and the clock runs.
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

  testWidgets('host starts a turn with a cluegiver and a running clock',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: ThreeRoundsOnline(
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

    expect(find.text('الجولة 1 من 3'), findsOneWidget);
    expect(find.textContaining('الشارح:'), findsOneWidget);

    // When the host is the cluegiver it must actually see a word.
    if (find.text('صح ✅').evaluate().isNotEmpty) {
      expect(find.text('—'), findsNothing);
    }

    // Clock ticks down and stays readable at 30, 9 and 0.
    expect(find.text('⏱️ 30'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('⏱️ 29'), findsOneWidget);
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('⏱️ 9'), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
    expect(find.text('خلص وقت الفريق'), findsOneWidget);

    // Leaving the screen cancels the turn timer.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();
  });
}
