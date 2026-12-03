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

/// A still from a position where the phone to move has nothing to play and
/// must draw from the boneyard, for each of the three places domino lives.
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
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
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

  /// A deal and a scripted opening where the host (seat 0) has nothing to play
  /// and the boneyard still has tiles.
  (int, List<Map<String, dynamic>>) hostMustDraw(int players, List<String> names) {
    for (var seed = 1; seed < 900; seed++) {
      final e = DominoLinkEngine(players: players)..begin(Random(seed), names);
      final moves = <Map<String, dynamic>>[];
      var guard = 0;
      var found = false;
      while (!e.over && guard++ < 80) {
        final seat = e.turnSeat;
        final hand = e.myHand(seat);
        DominoTile? pick;
        for (final t in hand) {
          if (e.game.canPlay(t)) {
            pick = t;
            break;
          }
        }
        if (pick == null) {
          if (seat == 0) {
            if (e.game.stock.isNotEmpty) found = true;
            break;
          }
          if (e.game.stock.isEmpty) break;
          final draw = {'a': 'draw'};
          if (!e.apply(seat, draw)) break;
          moves.add({'s': seat, 'a': draw});
          continue;
        }
        final side = e.game.sidesFor(pick).first;
        final act = {
          'a': 'play',
          't': [pick.a, pick.b],
          's': side == DominoSide.left ? 'l' : 'r'
        };
        if (!e.apply(seat, act)) break;
        moves.add({'s': seat, 'a': act});
      }
      if (found) return (seed, moves);
    }
    return (7, const []);
  }

  testWidgets('offline: the phone to move has nothing and must draw',
      (tester) async {
    await warmGoogleFonts(tester);
    tester.view.physicalSize = const Size(824, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    for (final seed in [3, 5, 7, 11, 13, 17, 19, 23, 29, 31]) {
      await tester.pumpWidget(MaterialApp(
        key: ValueKey('offline_$seed'),
        theme: ThemeData(fontFamily: 'Cairo'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: DominoGame(debugPlayers: const ['عابد', 'كريم'], debugSeed: seed),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      if (find.textContaining('ابدأ').evaluate().isNotEmpty) {
        await tester.tap(find.textContaining('ابدأ').first);
        await tester.pump(const Duration(milliseconds: 300));
      }
      var moved = 0;
      while (moved < 40) {
        if (find.textContaining('دوس على الكومة').evaluate().isNotEmpty) break;
        if (find.textContaining('عدّي الدور').evaluate().isNotEmpty) break;
        final playable = find.byWidgetPredicate(
            (w) => w is DominoTileView && w.playable == true);
        if (playable.evaluate().isEmpty) {
          await tester.pump(const Duration(milliseconds: 200));
          break;
        }
        await tester.tap(playable.first, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 200));
        if (find.text('ينزل فين؟').evaluate().isNotEmpty) {
          await tester.tap(find.text('يمين').last);
          await tester.pump(const Duration(milliseconds: 200));
        }
        moved++;
      }
      if (find.textContaining('دوس على الكومة').evaluate().isNotEmpty) {
        await shoot(tester, '/downloads/draw_offline.png');
        break;
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('online: the host has nothing and must draw', (tester) async {
    await warmGoogleFonts(tester);
    tester.view.physicalSize = const Size(824, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final (seed, moves) = hostMustDraw(2, const ['عابد', 'كريم']);
    debugPrint('PICK seed=$seed moves=${moves.length}');
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(
          key: boundaryKey,
          child: DominoOnline(
            key: const ValueKey('online_draw'),
            isHost: true,
            roomCode: '4821',
            playerName: 'عابد',
            roomPlayers: const [
              {'id': 'host-id', 'name': 'عابد', 'isHost': true},
              {'id': 'g1', 'name': 'كريم'},
            ],
            debugSeed: seed,
            debugMoves: moves,
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('ابدأ اللعبة'));
    await tester.pump(const Duration(milliseconds: 400));
    await shoot(tester, '/downloads/draw_online.png');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
