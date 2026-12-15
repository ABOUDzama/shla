import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/games/offline/guess_number_game.dart';
import 'package:shella/games/offline/quick_math_game.dart';
import 'package:shella/games/offline/rock_paper_scissors_game.dart';
import 'package:shella/screens/challenge_screen.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/screens/invite_screen.dart';
import 'package:shella/screens/profile_screen.dart';
import 'package:shella/screens/settings_screen.dart';
import 'package:shella/screens/stats_screen.dart';
import 'package:shella/screens/streak_screen.dart';
import 'package:shella/services/mascot_lines.dart';
import 'package:shella/services/pet_wallet_service.dart';
import 'package:shella/services/settings_service.dart';

/// فحص سريع للتراكب: بيمشي على الشاشات المهمة على ٣٦٠ و٣٩٠ وبيسجل أي
/// «overflowed» بدل ما يرمي، عشان نعرف الشاشات اللي محتاجة تضبيط.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  final screens = <String, Widget Function()>{
    'الرئيسية': () => const HomeScreen(),
    'البروفايل': () => const ProfileScreen(),
    'الإعدادات': () => const SettingsScreen(),
    'الإحصائيات': () => const StatsScreen(),
    'الاستريك': () => const StreakScreen(),
    'مكافأة الدعوة': () => const InviteScreen(),
    'تحدي صاحبين': () => const ChallengeScreen(),
    'حجر ورقة مقص': () => const RockPaperScissorsGame(),
    'خمّن الرقم': () => const GuessNumberGame(),
    'حساب سريع': () => const QuickMathGame(),
  };

  for (final size in <Size>[const Size(360, 740), const Size(390, 844)]) {
    for (final entry in screens.entries) {
      testWidgets('${entry.key} على ${size.width.toInt()}', (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        PetWalletService.seed(40);
        await SettingsService.init();
        await SettingsService.setUserName('أحمد');
        await MascotLines.init();
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final problems = <String>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (FlutterErrorDetails details) {
          final text = details.exceptionAsString();
          if (text.contains('overflowed') ||
              text.contains('RenderFlex') ||
              text.contains('A RenderFlex overflowed')) {
            problems.add(text.split('\n').first);
          } else {
            previous?.call(details);
          }
        };
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: entry.value(),
            ),
          ),
        );
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 120));
        }
        FlutterError.onError = previous;
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        if (problems.isNotEmpty) {
          debugPrint('OVERFLOW ${entry.key} @${size.width.toInt()}: ${problems.join(' | ')}');
        }
        expect(problems, isEmpty, reason: '${entry.key} @${size.width.toInt()}');
      });
    }
  }
}
