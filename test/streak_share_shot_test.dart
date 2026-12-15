import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/screens/mascot_studio_screen.dart';
import 'package:shella/screens/profile_screen.dart';
import 'package:shella/screens/challenge_screen.dart';
import 'package:shella/screens/invite_screen.dart';
import 'package:shella/screens/settings_screen.dart';
import 'package:shella/screens/stats_screen.dart';
import 'package:shella/screens/streak_screen.dart';
import 'package:shella/mascot/mascot_controller.dart';
import 'package:shella/mascot/mascot_lines.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/games/offline/xo_game.dart';
import 'package:shella/games/offline/rock_paper_scissors_game.dart';
import 'package:shella/games/offline/guess_number_game.dart';
import 'package:shella/games/offline/quick_math_game.dart';
import 'package:shella/games/offline/quick_truth_game.dart';
import 'package:shella/games/offline/number_order_game.dart';
import 'package:shella/games/offline/missing_letter_game.dart';
import 'package:shella/games/offline/whack_mole_game.dart';
import 'package:shella/games/offline/snake_arena_game.dart';
import 'package:shella/games/offline/goal_rush_game.dart';
import 'package:shella/games/offline/chicken_run_game.dart';
import 'package:shella/games/offline/gobblet_game.dart';
import 'package:shella/games/offline/seega_game.dart';
import 'package:shella/games/offline/domino_game.dart';
import 'package:shella/games/offline/domino_logic.dart';
import 'package:shella/games/offline/ludo_game.dart';
import 'package:shella/games/offline/ludo_logic.dart';
import 'package:shella/games/offline/coup_game.dart';
import 'package:shella/games/offline/coup_logic.dart';
import 'package:shella/services/challenge_service.dart';
import 'package:shella/services/invite_service.dart';
import 'package:shella/services/mascot_name_service.dart';
import 'package:shella/services/resume_service.dart';
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/pet_wallet_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/services/streak_service.dart';
import 'package:shella/mascot/floating_mascot.dart';
import 'package:shella/widgets/daily_box_card.dart';
import 'package:shella/widgets/share_result_card.dart';

/// Stills for the streak + share-card work. Writes /tmp/streak_*.png and the
/// real generated card at /tmp/share_card_generated.png.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();

  String day(int minus) {
    final now = DateTime.now();
    return StreakService.dayKey(
      DateTime(now.year, now.month, now.day).subtract(Duration(days: minus)),
    );
  }

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    AudioService.mutedForTests = true;
    // مشغّل الصوت مش موجود في التست، والكتم بيمنع إنشاء المشغّل أصلاً.
    PetSfx.mutedForTests = true;
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')
            ..addFont(Future.value(ByteData.sublistView(bytes))))
          .load();
    }
    for (final name in ['Bold', 'ExtraBold']) {
      final bytes = await File('assets/fonts/Tajawal-$name.ttf').readAsBytes();
      await (FontLoader('Tajawal')
            ..addFont(Future.value(ByteData.sublistView(bytes))))
          .load();
    }
    final icons = await File(
      Platform.environment['HOME']! +
          '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons))))
        .load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emoji))))
        .load();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (c) async => null);
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'streak_days_v1': <String>[day(6), day(5), day(4), day(2), day(1), day(0)],
      'streak_last_seen_v1': 2,
      'streak_best_v1': 9,
    });
    PetWalletService.coins.value = 268;
  });

  Future<void> settle(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> capture(WidgetTester tester, String path) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 140)),
      );
      await settle(tester, 2);
    }
    await settle(tester, 3);
    final boundary =
        boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2));
    final data = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.png),
    );
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
  }

  testWidgets('home header with coins and streak', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await SettingsService.init();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(key: boundaryKey, child: const HomeScreen()),
        ),
      ),
    );
    await settle(tester, 8);
    await capture(tester, '/tmp/streak_home.png');
    // نسخة ٣٦٠: أضيق شاشة شائعة، عشان نتأكد إن الهيدر مرتاح فيها.
    tester.view.physicalSize = const Size(360, 760);
    await settle(tester, 6);
    await capture(tester, '/tmp/streak_home_360.png');
    tester.view.physicalSize = const Size(390, 844);
    await settle(tester, 4);
    // فرفوش بيعلّق على السلسلة بسطر من بوله — الشوت ده بيوريه.
    // الأسطر بتتقري من الأصل بشكل غير متزامن، فلازم تتحمّل الأول.
    await tester.runAsync(() => MascotLines.load());
    // hold مش pulse: الـpulse بيرجّع فرفوش idle بعد ثانية، والسطر بيختفي
    // قبل التصوير. الـhold بيثبت الحالة عشان الشوت يبان.
    MascotController.instance.hold(
      MascotState.happy,
      trigger: 'streak_alive',
    );
    await settle(tester, 6);
    await capture(tester, '/tmp/mascot_streak_line.png');
    // The mascot's streak reaction leaves a timer behind; clear it so the
    // test ends clean instead of failing on a pending timer.
    MascotController.instance.reset();
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('floating mascot speech bubble', (tester) async {
    tester.view.physicalSize = const Size(390, 420);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => MascotLines.load());
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const ColoredBox(
              color: Color(0xFFF7F1E3),
              child: Align(
                alignment: Alignment.bottomRight,
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: FloatingMascot(size: 110),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester, 3);
    MascotController.instance.hold(
      MascotState.happy,
      trigger: 'streak_alive',
    );
    await settle(tester, 4);
    await capture(tester, '/tmp/mascot_bubble.png');
    MascotController.instance.reset();
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('daily box card and sheet', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        // الـRepaintBoundary حوالين الشجرة كلها عشان الشيت (اللي بيترسم في
        // الـOverlay) يدخل في الصورة.
        builder: (context, child) =>
            RepaintBoundary(key: boundaryKey, child: child!),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.topCenter,
                child: DailyBoxCard(),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester, 4);
    await capture(tester, '/tmp/daily_box_card.png');

    await tester.tap(find.byType(DailyBoxCard));
    await settle(tester, 10);
    await capture(tester, '/tmp/daily_box_sheet.png');
  });

  testWidgets('streak screen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const StreakScreen(),
          ),
        ),
      ),
    );
    await settle(tester, 6);
    await capture(tester, '/tmp/streak_screen.png');
  });

  testWidgets('stats screen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'streak_days_v1': <String>[day(3), day(2), day(1), day(0)],
      'streak_best_v1': 9,
      'match_results_v1': <String>[
        '{"g":"إكس أو","w":"أحمد","p":[],"t":${DateTime.now().millisecondsSinceEpoch},"i":"a"}',
        '{"g":"إكس أو","w":"لاعب 1","p":[],"t":${DateTime.now().millisecondsSinceEpoch},"i":"b"}',
        '{"g":"كوب","w":"أحمد","p":[],"t":${DateTime.now().millisecondsSinceEpoch},"i":"c"}',
        '{"g":"كوب","w":"سارة","p":[],"t":${DateTime.now().millisecondsSinceEpoch},"i":"d"}',
      ],
    });
    await SettingsService.init();
    await SettingsService.setUserName('أحمد');
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(key: boundaryKey, child: const StatsScreen()),
        ),
      ),
    );
    await settle(tester, 8);
    await capture(tester, '/tmp/stats_screen.png');
  });

  testWidgets('profile summary', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await SettingsService.init();
    await SettingsService.setUserName('أحمد');
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(key: boundaryKey, child: const ProfileScreen()),
        ),
      ),
    );
    await settle(tester, 8);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -260));
    await settle(tester, 6);
    await capture(tester, '/tmp/profile_summary.png');
  });

  testWidgets('mascot customization: profile card and studio', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await SettingsService.init();
    await SettingsService.setUserName('أحمد');
    await MascotNameService.set('زقزوق');
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(key: boundaryKey, child: const ProfileScreen()),
        ),
      ),
    );
    await settle(tester, 8);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -260),
    );
    await settle(tester, 6);
    await capture(tester, '/tmp/mascot_profile_card.png');

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const MascotStudioScreen(),
          ),
        ),
      ),
    );
    await settle(tester, 8);
    await capture(tester, '/tmp/mascot_studio.png');
  });

  testWidgets('home resume card', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await SettingsService.init();
    await ResumeService.instance.save('إكس أو', <String, dynamic>{
      'b': <String>['X', 'O', 'X', '', 'O', '', '', '', ''],
      'x': true,
    });
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(key: boundaryKey, child: const HomeScreen()),
        ),
      ),
    );
    await settle(tester, 10);
    await capture(tester, '/tmp/home_resume_card.png');
    MascotController.instance.reset();
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('xo resumes a saved board', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await ResumeService.instance.save('إكس أو', <String, dynamic>{
      'b': <String>['X', 'O', 'X', '', 'O', '', '', '', ''],
      'x': true,
    });
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const TicTacToeGame(debugSkipIntro: true),
          ),
        ),
      ),
    );
    await settle(tester, 10);
    await capture(tester, '/tmp/xo_resume.png');
  });

  testWidgets('settings reminder toggle', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await SettingsService.init();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const SettingsScreen(),
          ),
        ),
      ),
    );
    await settle(tester, 8);
    await capture(tester, '/tmp/settings_reminder.png');
  });

  testWidgets('challenge screen compares a pasted code', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await SettingsService.init();
    await SettingsService.setUserName('أحمد');
    final now = DateTime.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'match_results_v1': <String>[
        '{"g":"إكس أو","w":"أحمد","p":[],"t":$now,"i":"1"}',
        '{"g":"إكس أو","w":"سارة","p":[],"t":$now,"i":"2"}',
      ],
    });
    final code = ChallengeService.encode(
      Challenge(
        game: 'إكس أو',
        from: 'سارة',
        wins: 4,
        at: now,
        id: 'demo',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const ChallengeScreen(),
          ),
        ),
      ),
    );
    await settle(tester, 6);
    await tester.enterText(find.byType(TextField), code);
    await settle(tester, 2);
    await tester.tap(find.text('افتح التحدي'));
    await settle(tester, 6);
    await capture(tester, '/tmp/challenge_screen.png');
  });

  testWidgets('invite screen redeems a code', (tester) async {
    tester.view.physicalSize = const Size(390, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await SettingsService.init();
    await SettingsService.setUserName('أحمد');
    const mineJson =
        '{"i":"inv-me-123","n":"أحمد","c":150,"t":1734000000000}';
    SharedPreferences.setMockInitialValues(<String, Object>{
      'invite_mine_v1': mineJson,
      'pet_coins_v1': 190,
    });
    PetWalletService.seed(190);
    final friend = Invite(
      id: 'inv-sara-9',
      from: 'سارة',
      coins: InviteService.inviteBonus,
      at: DateTime.now().millisecondsSinceEpoch,
    );
    final code = InviteService.encodeInvite(friend);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const InviteScreen(),
          ),
        ),
      ),
    );
    await settle(tester, 6);
    await tester.enterText(find.byType(TextField).first, code);
    await settle(tester, 2);
    await tester.tap(find.text('استخدم الكود'));
    await settle(tester, 6);
    await capture(tester, '/tmp/invite_screen.png');
  });

  testWidgets('rock paper scissors plays a round', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await SettingsService.init();
    await SettingsService.setUserName('أحمد');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const RockPaperScissorsGame(),
          ),
        ),
      ),
    );
    await settle(tester, 6);
    await tester.tap(find.text('ابدأ اللعبة'));
    await settle(tester, 6);
    // نلعب لحد ما تطلع جولة مش تعادل عشان الشوت يوضّح النتيجة.
    for (var i = 0; i < 8; i++) {
      await tester.tap(find.text('حجر').last);
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 420)),
      );
      await settle(tester, 4);
      if (find.textContaining('تعادل').evaluate().isEmpty) break;
    }
    await capture(tester, '/tmp/rps_screen.png');
  });

  testWidgets('guess the number takes two guesses', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await SettingsService.init();
    await SettingsService.setUserName('أحمد');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const GuessNumberGame(),
          ),
        ),
      ),
    );
    await settle(tester, 6);
    await tester.tap(find.text('ابدأ اللعبة'));
    await settle(tester, 6);
    for (final guess in <String>['50', '75']) {
      await tester.enterText(find.byType(TextField).first, guess);
      await settle(tester, 2);
      await tester.tap(find.text('خمّن'));
      await settle(tester, 5);
    }
    await capture(tester, '/tmp/guess_screen.png');
  });

  testWidgets('quick math plays a full run', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await SettingsService.init();
    await SettingsService.setUserName('أحمد');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const QuickMathGame(),
          ),
        ),
      ),
    );
    await settle(tester, 6);
    await tester.tap(find.text('ابدأ اللعبة'));
    await settle(tester, 6);
    await capture(tester, '/tmp/quick_math.png');
    // ١٠ جولات: بندوس على أول اختيار كل مرة لحد آخر السؤال.
    for (var i = 0; i < 10; i++) {
      await tester.tapAt(const Offset(120, 520));
      await tester.pump(const Duration(milliseconds: 700));
      await settle(tester, 2);
    }
    await settle(tester, 4);
    await capture(tester, '/tmp/quick_math_end.png');
  });

  testWidgets('gobblet resumes a saved match', (tester) async {
    tester.view.physicalSize = const Size(390, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ResumeService.instance.reset();
    await ResumeService.instance.save('جوبلت', <String, dynamic>{
      'b': <dynamic>[
        <dynamic>[
          <dynamic>[
            <String, int>{'p': 1, 's': 1},
          ],
          <dynamic>[],
          <dynamic>[],
        ],
        <dynamic>[
          <dynamic>[],
          <dynamic>[
            <String, int>{'p': 2, 's': 2},
          ],
          <dynamic>[],
        ],
        <dynamic>[
          <dynamic>[],
          <dynamic>[],
          <dynamic>[
            <String, int>{'p': 1, 's': 3},
          ],
        ],
      ],
      'v': <dynamic>[
        <int>[2, 3, 2],
        <int>[3, 2, 3],
      ],
      'p': 2,
    });
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const GobbletGame(),
          ),
        ),
      ),
    );
    await settle(tester, 8);
    await capture(tester, '/tmp/gobblet_resume.png');
  });

  testWidgets('seega resumes a saved match', (tester) async {
    tester.view.physicalSize = const Size(390, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ResumeService.instance.reset();
    await ResumeService.instance.save('السيجة', <String, dynamic>{
      'b': <int>[1, 2, 1, 0, 2, 0, 1, 0, 2],
      'p': 2,
      'a': 3,
      'z': 3,
      'ph': false,
    });
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const SeegaGame(),
          ),
        ),
      ),
    );
    await settle(tester, 8);
    await capture(tester, '/tmp/seega_resume.png');
  });

  testWidgets('domino handover before the next hand shows', (tester) async {
    tester.view.physicalSize = const Size(390, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ResumeService.instance.reset();
    final engine = DominoEngine(players: 2)..deal(seed: 7);
    for (final tile in List<DominoTile>.from(engine.handOf(engine.turn))) {
      final sides = engine.sidesFor(tile);
      if (sides.isNotEmpty) {
        engine.play(tile, sides.first);
        break;
      }
    }
    await ResumeService.instance.save('دومينو', engine.toJson());
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const DominoGame(),
          ),
        ),
      ),
    );
    await settle(tester, 8);
    await capture(tester, '/tmp/domino_handover.png');
  });

  testWidgets('domino resumes a saved match', (tester) async {
    tester.view.physicalSize = const Size(390, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ResumeService.instance.reset();
    final engine = DominoEngine(players: 2)..deal(seed: 7);
    for (final tile in List<DominoTile>.from(engine.handOf(engine.turn))) {
      final sides = engine.sidesFor(tile);
      if (sides.isNotEmpty) {
        engine.play(tile, sides.first);
        break;
      }
    }
    await ResumeService.instance.save('دومينو', engine.toJson());
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const DominoGame(),
          ),
        ),
      ),
    );
    await settle(tester, 8);
    await capture(tester, '/tmp/domino_resume.png');
  });

  testWidgets('ludo resumes a saved match', (tester) async {
    tester.view.physicalSize = const Size(390, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ResumeService.instance.reset();
    final game = LudoGame(playerCount: 4, botSeats: <int>{2, 3});
    game.tokens[0][0] = 7;
    game.tokens[0][1] = 19;
    game.tokens[1][0] = 51;
    game.tokens[2][2] = 30;
    game.tokens[3][3] = LudoGame.finished;
    game.currentPlayer = 0;
    await ResumeService.instance.save('لودو', <String, dynamic>{
      'g': game.toJson(),
      'h': 2,
      'pr': false,
    });
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const LudoGameScreen(),
          ),
        ),
      ),
    );
    await settle(tester, 10);
    await capture(tester, '/tmp/ludo_resume.png');
  });

  testWidgets('coup resumes a saved match', (tester) async {
    tester.view.physicalSize = const Size(390, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ResumeService.instance.reset();
    final engine = CoupEngine(seed: 4)
      ..startGame(<String>['أحمد', 'سارة', 'كريم']);
    await ResumeService.instance.save('كوب', engine.toJson());
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const CoupGame(),
          ),
        ),
      ),
    );
    await settle(tester, 8);
    await capture(tester, '/tmp/coup_resume.png');
  });

  testWidgets('invite and challenge at 360', (tester) async {
    tester.view.physicalSize = const Size(360, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await SettingsService.init();
    await SettingsService.setUserName('أحمد');
    SharedPreferences.setMockInitialValues(<String, Object>{
      'invite_mine_v1': '{"i":"inv-me-123","n":"أحمد","c":150,"t":1734000000000}',
      'pet_coins_v1': 190,
    });
    PetWalletService.seed(190);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const InviteScreen(),
          ),
        ),
      ),
    );
    await settle(tester, 8);
    await capture(tester, '/tmp/invite_360.png');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));

    final code = ChallengeService.encode(
      Challenge(
        game: 'إكس أو',
        from: 'سارة',
        wins: 4,
        at: DateTime.now().millisecondsSinceEpoch,
        id: 'demo',
      ),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const ChallengeScreen(),
          ),
        ),
      ),
    );
    await settle(tester, 8);
    await tester.enterText(find.byType(TextField).first, code);
    await settle(tester, 2);
    await tester.tap(find.text('افتح التحدي'));
    await settle(tester, 8);
    await capture(tester, '/tmp/challenge_360.png');
  });

  testWidgets('profile and stats at 360', (tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    PetWalletService.seed(120);
    await SettingsService.init();
    await SettingsService.setUserName('أحمد');
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const ProfileScreen(),
          ),
        ),
      ),
    );
    await settle(tester, 10);
    await capture(tester, '/tmp/profile_360.png');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const StatsScreen(),
          ),
        ),
      ),
    );
    await settle(tester, 10);
    await capture(tester, '/tmp/stats_360.png');
  });

  testWidgets('true or false statement screen', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    await SettingsService.setUserName('أحمد');
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const QuickTruthGame(),
          ),
        ),
      ),
    );
    await settle(tester, 6);
    await tester.tap(find.text('ابدأ اللعبة'));
    await settle(tester, 6);
    await capture(tester, '/tmp/quick_truth.png');
  });

  testWidgets('number order grid after a few taps', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    await SettingsService.setUserName('أحمد');
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const NumberOrderGame(),
          ),
        ),
      ),
    );
    await settle(tester, 6);
    await tester.tap(find.text('ابدأ اللعبة'));
    await settle(tester, 6);
    for (final n in <String>['1', '2', '3']) {
      final finder = find.descendant(
        of: find.byType(GridView),
        matching: find.text(n),
      );
      if (finder.evaluate().isNotEmpty) {
        await tester.tap(finder.first);
        await settle(tester, 3);
      }
    }
    await capture(tester, '/tmp/number_order.png');
  });

  testWidgets('missing letter word screen', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    await SettingsService.setUserName('أحمد');
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const MissingLetterGame(),
          ),
        ),
      ),
    );
    await settle(tester, 6);
    await tester.tap(find.text('ابدأ اللعبة'));
    await settle(tester, 6);
    await capture(tester, '/tmp/missing_letter.png');
  });

  testWidgets('arcade games at 360', (tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await SettingsService.init();
    final games = <String, Widget>{
      'whack': const WhackMoleGame(),
      'snake': const SnakeArenaGame(),
      'goal': const GoalRushGame(),
      'chicken': const ChickenRunGame(),
    };
    for (final entry in games.entries) {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RepaintBoundary(
              key: boundaryKey,
              child: entry.value,
            ),
          ),
        ),
      );
      await settle(tester, 8);
      final start = find.text('ابدأ اللعبة');
      if (start.evaluate().isNotEmpty) {
        await tester.tap(start.first);
        await settle(tester, 10);
      }
      final solo = find.text('لاعب واحد');
      if (solo.evaluate().isNotEmpty) {
        await tester.tap(solo.first);
        await settle(tester, 12);
      }
      final noBots = find.text('لا');
      if (noBots.evaluate().isNotEmpty) {
        await tester.tap(noBots.first);
        await settle(tester, 14);
      }
      await capture(tester, '/tmp/arcade_${entry.key}_360.png');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    }
  });

  testWidgets('share card renders and captures as a real PNG', (tester) async {
    tester.view.physicalSize = const Size(420, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final cardKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ColoredBox(
            color: const Color(0xFFF3EEE2),
            child: Center(
              child: RepaintBoundary(
                key: cardKey,
                child: const ShareResultCard(
                  gameTitle: 'إكس أو',
                  resultText: 'أحمد كسب!',
                  detail: '٣ جولات من ٥',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester, 6);
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 140)),
      );
      await settle(tester, 2);
    }
    final bytes = await tester.runAsync(
      () => captureBoundary(cardKey, pixelRatio: 3),
    );
    expect(bytes, isNotNull, reason: 'the card must produce PNG bytes');
    File('/tmp/share_card_generated.png').writeAsBytesSync(bytes!);

    // Same card on screen, for the report still.
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: const ColoredBox(
              color: Color(0xFFF3EEE2),
              child: Center(
                child: ShareResultCard(
                  gameTitle: 'إكس أو',
                  resultText: 'أحمد كسب!',
                  detail: '٣ جولات من ٥',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester, 6);
    await capture(tester, '/tmp/share_card_preview.png');
  });
}
