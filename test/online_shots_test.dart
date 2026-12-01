import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:shella/games/online/heads_up_game_online.dart';
import 'package:shella/games/online/just_one_game_online.dart';
import 'package:shella/games/online/mafia_game_online.dart';
import 'package:shella/games/online/psych_game_online.dart';
import 'package:shella/games/online/spy_game_online.dart';
import 'package:shella/games/online/undercover_game_online.dart';
import 'package:shella/games/online/wavelength_game_online.dart';
import 'package:shella/games/online/would_rather_game_online.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';

/// Screenshots of the eight ported online games at a real phone size
/// (360x640), host view, in a 5-seat room. Used to check that the online
/// screens share one chrome and that nothing overflows.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();

  final players = <Map<String, dynamic>>[
    {'id': 'host-id', 'name': 'أحمد', 'isHost': true},
    {'id': 'g1', 'name': 'منى'},
    {'id': 'g2', 'name': 'كريم'},
    {'id': 'g3', 'name': 'سارة'},
    {'id': 'g4', 'name': 'يوسف'},
  ];

  Map<String, Widget Function()> builders() => {
    'spy': () => const SpyGameOnline(
      isHost: true,
      roomCode: '12345',
      playerName: 'أحمد',
      roomPlayers: [],
    ),
    'undercover': () => UndercoverGameOnline(
      isHost: true,
      roomCode: '12345',
      playerName: 'أحمد',
      roomPlayers: players,
    ),
    'mafia': () => MafiaGameOnline(
      isHost: true,
      roomCode: '12345',
      playerName: 'أحمد',
      roomPlayers: players,
    ),
    'wavelength': () => WavelengthGameOnline(
      isHost: true,
      roomCode: '12345',
      playerName: 'أحمد',
      roomPlayers: players,
    ),
    'heads_up': () => HeadsUpGameOnline(
      isHost: true,
      roomCode: '12345',
      playerName: 'أحمد',
      roomPlayers: players,
    ),
    'just_one': () => JustOneGameOnline(
      isHost: true,
      roomCode: '12345',
      playerName: 'أحمد',
      roomPlayers: players,
    ),
    'psych': () => PsychGameOnline(
      isHost: true,
      roomCode: '12345',
      playerName: 'أحمد',
      roomPlayers: players,
    ),
    'would_rather': () => WouldRatherGameOnline(
      isHost: true,
      roomCode: '12345',
      playerName: 'أحمد',
      roomPlayers: players,
    ),
  };

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    for (final name in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black',
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      final loader = FontLoader('Cairo')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    final icons = await File(
      Platform.environment['HOME']! +
          '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons)));
    await iconLoader.load();
    final emojiBytes = await File(
      'test/fonts_NotoColorEmoji.ttf',
    ).readAsBytes();
    final emojiLoader = FontLoader('Noto Color Emoji')
      ..addFont(Future.value(ByteData.sublistView(emojiBytes)));
    await emojiLoader.load();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(ch),
        (call) async => null,
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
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

  for (final entry in builders().entries) {
    testWidgets('online shot: ${entry.key}', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              for (final w in [
                FontWeight.w400,
                FontWeight.w500,
                FontWeight.w600,
                FontWeight.w700,
                FontWeight.w800,
                FontWeight.w900,
              ])
                Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
            ],
          ),
        ),
      );
      await tester.runAsync(
        () => Future.delayed(const Duration(seconds: 1)),
      );
      await tester.pump();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RepaintBoundary(
              key: boundaryKey,
              child: entry.value(),
            ),
          ),
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await tester.runAsync(
        () => boundary.toImage(pixelRatio: 2.0),
      );
      final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.png),
      );
      final bytes = data!.buffer.asUint8List();
      File('test/goldens/online_${entry.key}.png').writeAsBytesSync(bytes);
      expect(bytes.length, greaterThan(8000));
      final seen = <String>[];
      Object? e;
      while ((e = tester.takeException()) != null) {
        seen.add(e.toString());
      }
      final overflows = seen.where(
        (m) => m.contains('overflowed') || m.contains('RenderFlex'),
      );
      expect(overflows, isEmpty, reason: seen.join('\n---\n'));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    });
  }
}
