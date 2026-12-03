import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:shella/games/online/fake_artist_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/theme/funky_theme.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// The host starts a round on its own: a category appears, the host learns
/// either the word or that it is the fake, and someone gets the first stroke.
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

  testWidgets('host starts a round with a category and a role',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: FakeArtistOnline(
          isHost: true,
          roomCode: '12345',
          playerName: 'المضيف',
          roomPlayers: [
            {'id': 'host-id', 'name': 'المضيف', 'isHost': true},
            {'id': 'g1', 'name': 'كريم'},
            {'id': 'g2', 'name': 'سارة'},
          ],
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('ابدأ اللعبة'));
    await tester.pump(const Duration(milliseconds: 300));

    // The question master (here the host) picks the word first.
    expect(find.text('اختار الكلمة اللي الكل هيرسمها'), findsOneWidget);
    await tester.tap(find.byType(FunkyButton).first);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('الفئة:'), findsOneWidget);
    final knowsWord = find.textContaining('الكلمة:').evaluate().isNotEmpty;
    final isFake = find.textContaining('انت المزيف').evaluate().isNotEmpty;
    expect(knowsWord || isFake, isTrue);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.textContaining('دور'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();
  });
}
