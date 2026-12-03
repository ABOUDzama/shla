import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:shella/games/offline/domino_game.dart';
import 'package:shella/games/offline/domino_logic.dart';
import 'package:shella/games/online/domino_online.dart';
import 'package:shella/games/shared/domino_link_engine.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';
import 'package:shella/widgets/domino_tile.dart';

/// Stills for the new table layout: a long chain that turns at the table edge
/// (two players) and the four-player table with the other hands at the top.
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
    for (final name in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black'
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')
            ..addFont(Future.value(ByteData.sublistView(bytes))))
          .load();
    }
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emoji))))
        .load();
    final icons = await File(Platform.environment['HOME']! +
            '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes();
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons))))
        .load();
  });

  Future<void> warmGoogleFonts(WidgetTester tester) async {
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Column(children: [
        for (final w in [
          FontWeight.w400,
          FontWeight.w500,
          FontWeight.w600,
          FontWeight.w700,
          FontWeight.w800,
          FontWeight.w900,
        ])
          Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
      ]),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shoot(WidgetTester tester, String path) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final b =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final img = await b.toImage(pixelRatio: 2.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      File(path).writeAsBytesSync(data!.buffer.asUint8List());
      debugPrint('SHOT $path ${img.width}x${img.height}');
      img.dispose();
    });
  }

  /// A greedy scripted game: every seat plays its first legal stone.
  List<Map<String, dynamic>> script(int players, List<String> names, int seed,
      {int maxMoves = 14}) {
    final e = DominoLinkEngine(players: players)..begin(Random(seed), names);
    final moves = <Map<String, dynamic>>[];
    var guard = 0;
    while (!e.over && guard++ < maxMoves) {
      final seat = e.turnSeat;
      DominoTile? pick;
      for (final t in e.myHand(seat)) {
        if (e.game.canPlay(t)) {
          pick = t;
          break;
        }
      }
      if (pick == null) break;
      final side = e.game.sidesFor(pick).first;
      final act = {
        'a': 'play',
        't': [pick.a, pick.b],
        's': side == DominoSide.left ? 'l' : 'r'
      };
      if (!e.apply(seat, act)) break;
      moves.add({'s': seat, 'a': act});
    }
    return moves;
  }

  testWidgets('two players: a long chain turns at the table edge',
      (tester) async {
    await warmGoogleFonts(tester);
    tester.view.physicalSize = const Size(824, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(
          key: boundaryKey,
          child: DominoGame(debugPlayers: const ['عابد', 'كريم'], debugSeed: 5),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    if (find.textContaining('ابدأ').evaluate().isNotEmpty) {
      await tester.tap(find.textContaining('ابدأ').first);
      await tester.pump(const Duration(milliseconds: 300));
    }
    for (var move = 0; move < 40; move++) {
      if (find.text('حجرك').evaluate().isEmpty &&
          find.textContaining('حجر ').evaluate().isEmpty) {
        break;
      }
      await shoot(tester, '/downloads/layout_2p_long.png');
      final playable = find.byWidgetPredicate(
          (w) => w is DominoTileView && w.playable == true);
      if (playable.evaluate().isNotEmpty) {
        await tester.tap(playable.first, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 150));
        if (find.text('ينزل فين؟').evaluate().isNotEmpty) {
          await tester.tap(find.text('يمين').last);
          await tester.pump(const Duration(milliseconds: 150));
        }
      } else if (find.byKey(const Key('domino_pile')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const Key('domino_pile')).first,
            warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 150));
      } else {
        break;
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('four players: the table with the other hands at the top',
      (tester) async {
    await warmGoogleFonts(tester);
    tester.view.physicalSize = const Size(824, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    const names = ['عابد', 'كريم', 'منى', 'سلمى'];
    final moves = script(4, names, 3, maxMoves: 12);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(
          key: boundaryKey,
          child: DominoOnline(
            key: const ValueKey('four'),
            isHost: true,
            roomCode: '4821',
            playerName: 'عابد',
            roomPlayers: const [
              {'id': 'host-id', 'name': 'عابد', 'isHost': true},
              {'id': 'g1', 'name': 'كريم'},
              {'id': 'g2', 'name': 'منى'},
              {'id': 'g3', 'name': 'سلمى'},
            ],
            debugSeed: 3,
            debugMoves: moves,
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('ابدأ اللعبة'));
    await tester.pump(const Duration(milliseconds: 400));
    await shoot(tester, '/downloads/layout_4p.png');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
