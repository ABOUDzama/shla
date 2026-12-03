import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:shella/games/online/domino_online.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/socket_service.dart';
import 'package:shella/services/voice_chat_service.dart';
import 'package:shella/widgets/domino_tile.dart';

/// دومينو أونلاين: المضيف هو الحكم، وكل كرسي بيشوف إيده هو بس.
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

  Widget wrap(Widget child) => MaterialApp(
        home: Directionality(textDirection: TextDirection.rtl, child: child),
      );

  const two = [
    {'id': 'host-id', 'name': 'المضيف', 'isHost': true},
    {'id': 'g1', 'name': 'كريم'},
  ];
  const four = [
    {'id': 'host-id', 'name': 'المضيف', 'isHost': true},
    {'id': 'g1', 'name': 'كريم'},
    {'id': 'g2', 'name': 'سارة'},
    {'id': 'g3', 'name': 'يوسف'},
  ];

  testWidgets('two players: host deals seven tiles, stock, own turn',
      (tester) async {
    await tester.pumpWidget(wrap(const DominoOnline(
      isHost: true,
      roomCode: '12345',
      playerName: 'المضيف',
      roomPlayers: two,
    )));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('ابدأ اللعبة'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('دورك'), findsOneWidget);
    // Seven stones in the host's own hand, nothing on the table yet.
    expect(find.byKey(const Key('on_domino_tile_0')), findsOneWidget);
    expect(find.byKey(const Key('on_domino_tile_6')), findsOneWidget);
    expect(find.byKey(const Key('on_domino_tile_7')), findsNothing);
    expect(find.text('السلسلة فاضية، ابدأ بأي حجر'), findsOneWidget);
    // 28 stones - 7 for each of two seats = 14 in the side pile.
    expect(tester.widget<DominoPile>(find.byType(DominoPile)).count,
        14);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();
  });

  testWidgets('four players: two teams, no stock, seven tiles each',
      (tester) async {
    await tester.pumpWidget(wrap(const DominoOnline(
      isHost: true,
      roomCode: '12345',
      playerName: 'المضيف',
      roomPlayers: four,
    )));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('ابدأ اللعبة'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('دورك'), findsOneWidget);
    expect(find.text('فريقي 0'), findsOneWidget);
    expect(find.text('الفريق التاني 0'), findsOneWidget);
    expect(find.byKey(const Key('on_domino_tile_6')), findsOneWidget);
    expect(find.byKey(const Key('on_domino_tile_7')), findsNothing);
    // Four players deal all 28 stones: no side pile at all.
    expect(find.byKey(const Key('domino_pile')), findsNothing);
    // Every other seat is a row of seven face-down stones at the top.
    final rows = tester
        .widgetList<DominoHiddenHand>(find.byType(DominoHiddenHand))
        .toList();
    expect(rows.length, 3);
    expect(rows.every((r) => r.count == 7), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();
  });

  testWidgets('three players: the host is told to fill a seat',
      (tester) async {
    await tester.pumpWidget(wrap(const DominoOnline(
      isHost: true,
      roomCode: '12345',
      playerName: 'المضيف',
      roomPlayers: [
        {'id': 'host-id', 'name': 'المضيف', 'isHost': true},
        {'id': 'g1', 'name': 'كريم'},
        {'id': 'g2', 'name': 'سارة'},
      ],
    )));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('ابدأ اللعبة'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('دومينو أونلاين بيحتاج ٢ أو ٤ لاعبين في الغرفة'),
        findsOneWidget);
    expect(find.byType(DominoTileView), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();
  });

  testWidgets('playing a stone puts it on the table and passes the turn',
      (tester) async {
    await tester.pumpWidget(wrap(const DominoOnline(
      isHost: true,
      roomCode: '12345',
      playerName: 'المضيف',
      roomPlayers: two,
    )));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('ابدأ اللعبة'));
    await tester.pump(const Duration(milliseconds: 300));

    // Any stone can open the table.
    await tester.tap(find.byKey(const Key('on_domino_tile_0')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('السلسلة فاضية، ابدأ بأي حجر'), findsNothing);
    expect(find.text('الدور على كريم'), findsOneWidget);
    // Six stones left in the host's hand after the opening play.
    expect(find.byKey(const Key('on_domino_tile_5')), findsOneWidget);
    expect(find.byKey(const Key('on_domino_tile_6')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();
  });
}
