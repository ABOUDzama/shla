import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/games/offline/xo_game.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/resume_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    // من غير كده google_fonts بيحاول ينزّل خطوط أثناء التست ويسيب كولباك.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.mutedForTests = true;
    await ResumeService.instance.reset();
  });

  Future<void> pumpGame(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: TicTacToeGame(debugSkipIntro: true),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  testWidgets('a finished board is dropped instead of reopened', (tester) async {
    await ResumeService.instance.save('إكس أو', <String, dynamic>{
      'b': <String>['', '', '', '', '', '', '', '', ''],
      'x': true,
    });
    await pumpGame(tester);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(ResumeService.instance.hasResume, isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 400));
  });
}
