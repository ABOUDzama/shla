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
import 'package:shella/theme/flat_theme.dart';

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
  testWidgets('full 28-stone chain on the table', (tester) async {
    await warmGoogleFonts(tester);
    tester.view.physicalSize = const Size(824, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final left = <(int, int)>{
      for (var a = 0; a <= 6; a++)
        for (var b = a; b <= 6; b++) (a, b),
    };
    final chain = <DominoTile>[const DominoTile(0, 0)];
    left.remove((0, 0));
    bool go(int end) {
      if (left.isEmpty) return true;
      for (final s in left.toList()) {
        if (s.$1 == end || s.$2 == end) {
          final a = s.$1 == end ? s.$1 : s.$2;
          final b = s.$1 == end ? s.$2 : s.$1;
          left.remove(s);
          chain.add(DominoTile(a, b));
          if (go(b)) return true;
          chain.removeLast();
          left.add(s);
        }
      }
      return false;
    }
    go(0);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(
          key: boundaryKey,
          child: Scaffold(
            backgroundColor: FlatColors.bg,
            body: SafeArea(
              child: Column(children: [
                const SizedBox(height: 120),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFC98A5E), Color(0xFFB06C45)],
                      ),
                    ),
                    child: Center(
                        child: DominoChain(chain: chain, tileWidth: 88)),
                  ),
                ),
                const SizedBox(height: 120),
              ]),
            ),
          ),
        ),
      ),
    ));
    await shoot(tester, '/downloads/full28.png');
  });
}
