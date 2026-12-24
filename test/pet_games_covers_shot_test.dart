import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/farfoush_rig.dart';
import 'package:shella/screens/pet_games_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/settings_service.dart';

/// أغلفة ألعاب فرفوش: بنصوّر الصفحة بالشخصية الافتراضية وبشخصية تانية،
/// عشان يبان إن الأغلفة بتتبع الاختيار.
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

  Future<void> shoot(WidgetTester tester, String name) async {
    final RenderRepaintBoundary boundary =
        boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
    final data = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
    final Directory dir = Directory('${Directory.systemTemp.path}/shla_house');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT $name');
  }

  for (final skin in <String>['', 'peacock']) {
    testWidgets('أغلفة الألعاب skin=$skin', (WidgetTester tester) async {
      FarfoushRig.skin = skin;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamilyFallback: const <String>['Noto Color Emoji']),
          home: RepaintBoundary(key: boundaryKey, child: const PetGamesScreen()),
        ),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      tester.takeException();
      await shoot(tester, 'games_covers_${skin.isEmpty ? 'default' : skin}');
      await tester.drag(find.byType(ListView).first, const Offset(0, -900));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await shoot(tester, 'games_covers_${skin.isEmpty ? 'default' : skin}_b');
      await tester.drag(find.byType(ListView).first, const Offset(0, -2100));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 700)));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await shoot(tester, 'games_covers_${skin.isEmpty ? 'default' : skin}_c');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
