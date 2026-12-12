import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:shella/screens/lobby_screen.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  void installFakeSocket() {
    SocketService.debugSocket = sio.io('http://127.0.0.1:9', <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'reconnection': false,
      'forceNew': true,
      'multiplex': false,
    });
    SocketService.isTesting = true;
    addTearDown(() {
      SocketService.debugSocket?.dispose();
      SocketService.debugSocket = null;
      SocketService.isTesting = false;
    });
  }

  Future<void> warmGoogleFonts(WidgetTester tester) async {
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Column(children: [
        for (final w in [
          FontWeight.w400, FontWeight.w500, FontWeight.w600,
          FontWeight.w700, FontWeight.w800, FontWeight.w900,
        ])
          Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
      ]),
    ));
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await tester.pump();
  }

  Future<void> pumpLobby(WidgetTester tester) async {
    await warmGoogleFonts(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: const LobbyScreen(showBackButton: false),
      ),
    );
    // Let the entry fade animation finish.
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets('lobby renders with a corrupt stored avatar (no crash)',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'current_user_name': 'عابد',
      'current_user_avatar': '!!!not-valid-base64!!!',
    });
    await SettingsService.init();
    installFakeSocket();

    await pumpLobby(tester);

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.person), findsWidgets);
    await unmount(tester);
  });

  testWidgets('lobby renders with an asset: avatar id (no crash)',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'current_user_name': 'عابد',
      'current_user_avatar': 'asset:assets/avatars/card_blue.webp',
    });
    await SettingsService.init();
    installFakeSocket();

    await pumpLobby(tester);

    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('offline banner appears when the server stays unreachable',
      (tester) async {
    SharedPreferences.setMockInitialValues({'current_user_name': 'عابد'});
    await SettingsService.init();
    installFakeSocket();
    // Allow the connection watch timer to run; the fake socket never connects.
    SocketService.isTesting = false;

    await pumpLobby(tester);

    // No banner during the grace period.
    expect(find.text('إعادة المحاولة'), findsNothing);
    for (var i = 0; i < 9; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Retry hides the banner and starts a new grace period.
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pump();
    expect(find.text('إعادة المحاولة'), findsNothing);

    // Unmount so the watch timer is cancelled before the test ends.
    SocketService.isTesting = true;
    await unmount(tester);
  });
}
