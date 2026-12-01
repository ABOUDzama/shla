import 'package:shella/games/online/bus_complete_game_online.dart';
import 'package:shella/games/online/tick_tock_boom_online.dart';
import 'package:shella/games/online/who_am_i_game_online.dart';
import 'package:shella/games/online/quiz_game_online.dart';
import 'package:shella/games/online/reverse_quiz_online.dart';
import 'package:shella/games/online/ranking_challenge_game_online.dart';
import 'package:shella/games/online/five_seconds_game_online.dart';
import 'package:shella/games/online/memory_game_online.dart';
import 'package:shella/games/online/taboo_game_online.dart';
import 'package:shella/games/online/most_likely_game_online.dart';
import 'package:shella/games/online/opposite_day_online.dart';
import 'package:shella/games/online/truth_or_dare_game_online.dart';
import 'package:shella/games/online/balance_game_online.dart';
import 'package:shella/games/online/charades_game_online.dart';
import 'package:shella/games/online/emoji_guess_game_online.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/online/first_letter_game_online.dart';
import 'package:shella/games/online/truth_or_lie_game_online.dart';
import 'package:shella/games/online/odd_one_out_online.dart';
import 'package:shella/games/online/word_chain_game_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

/// Screenshots of converted online screens (lobby state) for eyeballing.
import 'package:shella/widgets/base_game_scaffold.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final icons = await File(Platform.environment['HOME']! +
            '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytes();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
    final emoji = await File('test/fonts_NotoEmoji_mono.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(emoji)))).load();
  });
  testWidgets('reactions', (tester) async {
    tester.view.physicalSize = const Size(412, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    AudioService.mutedForTests = true;
    VoiceChatService.disabled = true;
    SocketService().currentRoomCode = '1234';
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo').copyWith(
        textTheme: ThemeData(fontFamily: 'Cairo').textTheme.apply(fontFamilyFallback: const ['Noto Color Emoji'])),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(key: boundaryKey, child: const BaseGameScaffold(
          title: 'تجربة الريأكشن', backgroundColor: Color(0xFFFFC233), light: true,
          roomCode: '1234', playerName: 'هوست', body: Center(child: Text('لعبة أونلاين'))))),
    ));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 600)));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('⚡'));
    for (var i = 0; i < 6; i++) { await tester.pump(const Duration(milliseconds: 300)); }
    for (final e in ['🔥', '😂', '😮', '💩', '👏', '❤️']) {
      SocketService().emitReaction(e);
    }
    await tester.pump(const Duration(milliseconds: 900));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 100));
    final b = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await tester.runAsync(() => b.toImage(pixelRatio: 2.0));
    final data = await tester.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
    File('/downloads/ol_reactions.png').writeAsBytesSync(data!.buffer.asUint8List());
    await tester.pump(const Duration(seconds: 4));
  });
}
