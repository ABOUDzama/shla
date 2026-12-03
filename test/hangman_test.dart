import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/games/offline/hangman_game.dart';
import 'package:shella/games/offline/hangman_logic.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(emoji)))).load();
  });

  Future<void> end(WidgetTester tester) async {
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
  }

  group('engine', () {
    test('normalizes Arabic letter variants', () {
      expect(HangmanEngine.normalize('أرنب'), 'ارنب');
      expect(HangmanEngine.normalize('إسكندرية'), 'اسكندريه');
      expect(HangmanEngine.normalize('مُلوخيّة'), 'ملوخيه');
    });

    test('right letters reveal, wrong letters cost a heart', () {
      final e = HangmanEngine(word: 'كشري');
      expect(e.guess('ك'), isTrue);
      expect(e.masked, 'ك _ _ _');
      expect(e.wrongCount, 0);
      expect(e.guess('ب'), isTrue);
      expect(e.wrongCount, 1);
      expect(e.heartsLeft, 5);
      expect(e.guess('ب'), isFalse, reason: 'same letter twice does not count');
    });

    test('wins when every letter is guessed', () {
      final e = HangmanEngine(word: 'تنس');
      e.guess('ت');
      e.guess('ن');
      e.guess('س');
      expect(e.isWon, isTrue);
      expect(e.isOver, isTrue);
    });

    test('loses after six wrong letters', () {
      final e = HangmanEngine(word: 'قمر');
      for (final l in ['ب', 'ت', 'ج', 'د', 'ز', 'ش']) {
        e.guess(l);
      }
      expect(e.isLost, isTrue);
      expect(e.heartsLeft, 0);
      expect(e.isWon, isFalse);
    });

    test('picking three words gives three different ones', () {
      final picks = HangmanWords.pickThree(Random(3));
      expect(picks.length, 3);
      expect(picks.map((w) => w.word).toSet().length, 3);
    });
  });

  testWidgets('two players: set a word, guess it, see the result',
      (tester) async {
    AudioService.mutedForTests = true;
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
      home: HangmanGame(debugPlayers: ['أحمد', 'سارة']),
    ));
    await tester.pump();
    expect(find.textContaining('دور أحمد'), findsOneWidget);

    // Pick the first offered word, pass the phone, then guess its letters.
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pump();
    expect(find.textContaining('مرر الموبايل لـسارة'), findsOneWidget);
    await tester.tap(find.textContaining('أنا سارة'));
    await tester.pump();
    expect(find.textContaining('التصنيف'), findsOneWidget);

    // Guess every Arabic letter: the round must end in a win or a loss.
    for (final letter in HangmanEngine.letters) {
      final key = find.widgetWithText(OutlinedButton, letter);
      if (key.evaluate().isNotEmpty) {
        await tester.tap(key.first);
        await tester.pump();
      }
      if (find.textContaining('الدور التاني').evaluate().isNotEmpty) break;
    }
    expect(find.textContaining('الدور التاني'), findsOneWidget);
    await end(tester);
  });
}
