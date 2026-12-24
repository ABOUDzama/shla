import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/pet_games_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/settings_service.dart';

/// الألعاب الخمسة الجديدة في قسم «تركيز ومهارة»: كل واحدة لازم تفتح، تبدأ،
/// وتستقبل دوسات من غير أي exception.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    PetSfx.mutedForTests = true;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in <String>['Regular', 'Bold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)))).load();
    }
    final icons = await File(
      '${Platform.environment['HOME']}/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader('MaterialIcons')..addFont(Future<ByteData>.value(ByteData.sublistView(icons)))).load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')..addFont(Future<ByteData>.value(ByteData.sublistView(emoji)))).load();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in <String>[
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
      'plugins.flutter.io/share',
      'flutter.baseflow.com/permissions/methods',
      'com.llfbandit.record/messages',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (MethodCall call) async => null);
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (MethodCall call) async => <String>['none'],
    );
  });

  tearDownAll(() => AudioService.mutedForTests = false);

  // أول تست بيلقط callback بتاع تغيير خطوط النظام اللي بيتسجّل أول ما
  // الـbinding يشتغل، عشان مايفشّلش أول لعبة.
  testWidgets('warmup', (WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 300));
  });

  for (final String title in <String>['شبكة الأرقام', 'سيمون', 'شد الحبل', 'صنّف الألوان', 'الصورة الناقصة']) {
    testWidgets('اللعبة الجديدة $title بتشتغل', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          debugShowCheckedModeBanner: false,
          home: PetGamesScreen(),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      final Finder card = find.text(title);
      await tester.scrollUntilVisible(card, 220, scrollable: find.byType(Scrollable).first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(card);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final Finder start = find.text('يلا نلعب');
      expect(start, findsOneWidget, reason: 'شاشة البداية ظهرت لـ$title');
      await tester.tap(start);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // دوسات عشوائية في نص الشاشة: أي كراش هيطلع هنا.
      for (var i = 0; i < 6; i++) {
        await tester.tapAt(const Offset(195, 480));
        await tester.pump(const Duration(milliseconds: 220));
      }
      await tester.pump(const Duration(milliseconds: 400));
      final Object? err = tester.takeException();
      // ignore: avoid_print
      print('GAME $title ok=${err == null} err=$err');
      expect(err, isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      // تنضيف callback خطوط النظام اللي بيتسجّل مع أول نص في الشجرة.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump(const Duration(milliseconds: 500));
      tester.takeException();
    });
  }
}
