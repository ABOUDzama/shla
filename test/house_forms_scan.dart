import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/farfoush_rig.dart';
import 'package:shella/mascot/mascot_skin.dart';
import 'package:shella/screens/pet_house_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/pet_house_service.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outDir = Directory('${Platform.environment['HOME']}/shots/houseforms');

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in <String>[
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black',
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader(
        'Cairo',
      )..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)))).load();
    }
    for (final f in <String>['Tajawal-Bold.ttf', 'Tajawal-ExtraBold.ttf']) {
      final tb = await File('assets/fonts/$f').readAsBytes();
      await (FontLoader(
        'Tajawal',
      )..addFont(Future<ByteData>.value(ByteData.sublistView(tb)))).load();
    }
    final icons = await File(
      '${Platform.environment['HOME']}/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(Future<ByteData>.value(ByteData.sublistView(icons)))).load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader(
      'Noto Color Emoji',
    )..addFont(Future<ByteData>.value(ByteData.sublistView(emoji)))).load();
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
      messenger.setMockMethodCallHandler(
        MethodChannel(ch),
        (call) async => null,
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  testWidgets('house forms scan', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();

    Future<void> settle([int frames = 8]) async {
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 160));
      }
    }

    Future<void> shot(String name) async {
      final b =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final image = await tester.runAsync(
        () => layer.toImage(b.paintBounds, pixelRatio: 1.6),
      );
      final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.png),
      );
      File(
        '${outDir.path}/$name.png',
      ).writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT $name');
    }

    const List<String> forms = <String>[
      '',
      'ember',
      'ramadan',
      'winter',
      'violet',
      'honey',
      'rose',
      'owl',
      'rooster',
      'peacock',
      'penguin',
      'duck',
      'parrot',
      'flamingo',
      'hoopoe',
      'toucan',
      'hummingbird',
      'fennec',
      'jerboa',
      'donkey',
      'pelican',
      'hedgehog',
      'crocodile',
      'chameleon',
      'goat',
      'pharaoh',
    ];

    for (final String id in forms) {
      FarfoushRig.skin = id;
      PetHouseService.seed(
        PetNeeds(hunger: 62, energy: 70, joy: 66, hygiene: 60),
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              fontFamilyFallback: const <String>['Noto Color Emoji'],
            ),
            // ملاحظة: الحالة بتتعاد استخدام بين الأشكال عشان نتجنّب ضجيج
            // بلجن الصوت. الشكل الأساسي (فاضي) بيتأكد من
            // test/pet_house_flow_scan.dart اللي بيشتغل بالشكل الافتراضي.
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: PetHouseScreen(),
            ),
          ),
        ),
      );
      await settle(10);
      await shot('form_${id.isEmpty ? 'base' : id}');
    }
  });
}
