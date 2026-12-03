import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/offline/connect4_game.dart';
import 'package:shella/games/offline/connect4_logic.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
  });

  group('engine', () {
    test('discs fall to the lowest free row', () {
      final g = Connect4Engine();
      expect(g.drop(3), 0);
      expect(g.drop(3), 1);
      expect(g.landingRow(3), 2);
      expect(g.board[0][3], 1);
      expect(g.board[1][3], 2);
    });

    test('four across wins', () {
      final g = Connect4Engine();
      g.drop(0); // p1
      g.drop(0); // p2
      g.drop(1); // p1
      g.drop(1); // p2
      g.drop(2); // p1
      g.drop(2); // p2
      expect(g.winner, isNull);
      g.drop(3); // p1 -> four across
      expect(g.winner, 1);
      expect(g.winningLine.length, greaterThanOrEqualTo(4));
    });

    test('four down wins', () {
      final g = Connect4Engine();
      g.drop(4); // p1
      g.drop(0); // p2
      g.drop(4); // p1
      g.drop(0); // p2
      g.drop(4); // p1
      g.drop(0); // p2
      g.drop(4); // p1 -> four down
      expect(g.winner, 1);
    });

    test('a full column refuses more discs', () {
      final g = Connect4Engine();
      for (var i = 0; i < Connect4Engine.rows; i++) {
        expect(g.drop(6), i);
      }
      expect(g.canDrop(6), isFalse);
      expect(g.drop(6), -1);
    });

    test('reset clears the board', () {
      final g = Connect4Engine();
      g.drop(0);
      g.reset();
      expect(g.turn, 1);
      expect(g.board.every((r) => r.every((c) => c == 0)), isTrue);
    });
  });

  testWidgets('tap a column and the disc shows up', (tester) async {
    AudioService.mutedForTests = true;
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
      home: Connect4Game(debugPlayers: ['أحمد', 'سارة']),
    ));
    await tester.pump();
    expect(find.text('دور أحمد'), findsOneWidget);
    final drops = find.byIcon(Icons.arrow_drop_down_rounded);
    expect(drops, findsNWidgets(Connect4Engine.columns));
    await tester.tap(drops.at(3));
    await tester.pump();
    expect(find.text('دور سارة'), findsOneWidget);
    await tester.tap(drops.at(2));
    await tester.pump();
    expect(find.text('دور أحمد'), findsOneWidget);
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
