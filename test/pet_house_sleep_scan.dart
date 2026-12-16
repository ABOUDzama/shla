import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/pet_house_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/pet_house_service.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outDir = Directory('${Platform.environment['HOME']}/shots/house');

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in <String>[
      'Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black'
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')
            ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes))))
          .load();
    }
    final icons = await File(
            '${Platform.environment['HOME']}/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes();
    await (FontLoader('MaterialIcons')
          ..addFont(Future<ByteData>.value(ByteData.sublistView(icons))))
        .load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future<ByteData>.value(ByteData.sublistView(emoji))))
        .load();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in <String>[
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
      'plugins.flutter.io/share',
      'flutter.baseflow.com/permissions/methods',
      'com.llfbandit.record/messages',
      'plugin.csdcorp/speech_to_text',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  Future<void> shotOf(
      WidgetTester tester, GlobalKey key, String name) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 160));
    }
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 900)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 160));
    }
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final layer = b.debugLayer! as OffsetLayer;
    final image = await tester.runAsync(
        () => layer.toImage(b.paintBounds, pixelRatio: 2.0));
    final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.png));
    File('${outDir.path}/$name.png')
        .writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT $name');
  }

  for (final room in <PetRoom>[PetRoom.living, PetRoom.bedroom]) {
    testWidgets('sleep in ${room.name}', (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      PetHouseService.seed(PetNeeds(hunger: 55, energy: 40, joy: 60, hygiene: 60));
      await PetHouseService.setSleeping(true);
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme:
              ThemeData(fontFamilyFallback: const <String>['Noto Color Emoji']),
          home: RepaintBoundary(
            key: key,
            child: PetHouseScreen(initialRoom: room),
          ),
        ),
      );
      await shotOf(tester, key, 's_${room.name}');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
