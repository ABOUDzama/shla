import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:shella/games/online/domino_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'current_user_name': 'عابد'});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    VoiceChatService.disabled = true;
    SocketService.debugSocket = sio.io('http://127.0.0.1:9', <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'reconnection': false,
      'forceNew': true,
      'multiplex': false,
    });
    SocketService.isTesting = true;
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emoji))))
        .load();
    final icons = await File(Platform.environment['HOME']! +
            '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
  });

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
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  const two = [
    {'id': 'host-id', 'name': 'عابد', 'isHost': true},
    {'id': 'g1', 'name': 'كريم'},
  ];
  const four = [
    {'id': 'host-id', 'name': 'عابد', 'isHost': true},
    {'id': 'g1', 'name': 'كريم'},
    {'id': 'g2', 'name': 'منى'},
    {'id': 'g3', 'name': 'سلمى'},
  ];

  Future<void> shoot(WidgetTester tester, String path) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    final b = boundaryKey.currentContext!.findRenderObject()!
        as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final img = await b.toImage(pixelRatio: 1.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      File(path).writeAsBytesSync(data!.buffer.asUint8List());
      debugPrint('SHOT $path ${img.width}x${img.height}');
      img.dispose();
    });
  }

  testWidgets('online domino 2p and 4p', (tester) async {
    await warmGoogleFonts(tester);
    tester.view.physicalSize = const Size(824, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    // Two players: open the table so the chain and the ends show.
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(
          key: boundaryKey,
          child: const DominoOnline(
            key: ValueKey('shot'),
            isHost: true,
            roomCode: '4821',
            playerName: 'عابد',
            roomPlayers: two,
          ),
        ),
      ),
    ));
    await tester.pump();
    await shoot(tester, '/downloads/domino_online_lobby.png');

    await tester.tap(find.text('ابدأ اللعبة'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('on_domino_tile_0')));
    await tester.pump(const Duration(milliseconds: 300));
    if (find.textContaining('يمين (').evaluate().isNotEmpty) {
      await tester.tap(find.textContaining('يمين (').first);
      await tester.pump(const Duration(milliseconds: 300));
    }
    if (find.text('السلسلة فاضية، ابدأ بأي حجر').evaluate().isNotEmpty) {
      debugPrint('WARN chain still empty after the opening play');
    }
    await shoot(tester, '/downloads/domino_online_2p.png');

    // Four players: two teams, no stock, seven stones each.
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(
          key: boundaryKey,
          child: const DominoOnline(
            key: ValueKey('shot2'),
            isHost: true,
            roomCode: '4821',
            playerName: 'عابد',
            roomPlayers: four,
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.tap(find.text('ابدأ اللعبة'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('on_domino_tile_0')));
    await tester.pump(const Duration(milliseconds: 300));
    if (find.textContaining('يمين (').evaluate().isNotEmpty) {
      await tester.tap(find.textContaining('يمين (').first);
      await tester.pump(const Duration(milliseconds: 300));
    }
    await shoot(tester, '/downloads/domino_online_4p.png');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
