import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/pet_games_screen.dart';
import 'package:shella/screens/pet_house_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/pet_house_service.dart';
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/settings_service.dart';

/// زرار «ألعاب واكسب» في بيت فرفوش: لازم اللمسة توصله مش توصل لسبرايت فرفوش.
/// كان تحت صورة فرفوش في الـStack، والسبرايت (بحدوده الشفافة) كان بياكل اللمسة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final GlobalKey boundaryKey = GlobalKey();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    PetSfx.mutedForTests = true;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in <String>['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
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

  testWidgets('زر الألعاب بيتداس عليه ويفتح الألعاب المصغرة', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const <String>['Noto Color Emoji']),
        home: RepaintBoundary(
          key: boundaryKey,
          child: const PetHouseScreen(initialRoom: PetRoom.living),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    tester.takeException();

    final Finder btn = find.text('ألعاب واكسب');
    expect(btn, findsOneWidget);

    // صورة قبل الدوس، عشان نشوف الزرار مش مغطي حاجة.
    final RenderRepaintBoundary boundary =
        boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
    final data = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
    final Directory dir = Directory('${Directory.systemTemp.path}/shla_house');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final File f = File('${dir.path}/games_button.png');
    f.writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT ${f.path}');

    // اللمسة على نص الزرار لازم تفتح شاشة الألعاب.
    await tester.tap(btn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(PetGamesScreen), findsOneWidget);
    // ignore: avoid_print
    print('OPENED PetGamesScreen');

    // اقفل الشجرة بهدوء عشان مفيش أنيميشن شغال بعد التخلص.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
