import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/farfoush_house_scene.dart';
import 'package:shella/mascot/frame_align.dart';
import 'package:shella/services/settings_service.dart';

/// يصوّر مشهد البيت فريم-بفريم عشان يتحوّل فيديو و GIF.
///
/// `--dart-define=FRIENDS=0|1|2|3` بيحدد كام صاحب يظهر،
/// و`--dart-define=FPS=` سرعة التصوير.
const int kFriends = int.fromEnvironment('FRIENDS', defaultValue: 3);
const int kFps = int.fromEnvironment('FPS', defaultValue: 24);

/// كل الفريمات اللي المشهد بيستخدمها (عشان كل فريم يطلع كامل).
const List<String> kFrameNames = <String>[
  'fr_idle1', 'fr_idle2', 'fr_idle3', 'fr_idle4', 'fr_idle5',
  'fr_blink', 'fr_hi', 'fr_laugh', 'base',
  'fl_up', 'fl_up45', 'fl_mid', 'fl_dn45', 'fl_down', 'fl_dnback',
  'fl_recback', 'fl_reclow', 'fl_rec45', 'fl_rechi', 'fl_bank', 'fl_glide',
];

const List<String> kSkins = <String>['', 'duck', 'owl', 'penguin'];

String rootFor(String s) => s.isEmpty
    ? 'assets/pet_house/farfoush_clean'
    : 'assets/mascot_skins/$s/rig/frames';

Future<void> warmUp(WidgetTester tester, GlobalKey key) async {
  await tester.runAsync(() async {
    await FrameAlign.preload();
    final ctx = tester.element(find.byType(FarfoushHouseScene));
    for (final s in kSkins) {
      for (final n in kFrameNames) {
        await precacheImage(AssetImage('${rootFor(s)}/$n.webp'), ctx);
      }
    }
    await precacheImage(
      const AssetImage('assets/pet_house/room_living.webp'),
      ctx,
    );
  });
}

Widget scene(double t, GlobalKey key, {int friends = kFriends}) =>
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: FarfoushHouseScene(t: t, friends: friends),
        ),
      ),
    );

Future<void> boot() async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  await SettingsService.init();
  final b = await File('assets/fonts/Cairo-Bold.ttf').readAsBytes();
  await (FontLoader(
    'Cairo',
  )..addFont(Future.value(ByteData.sublistView(b)))).load();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final ch in <String>[
    'xyz.luan/audioplayers.global',
    'xyz.luan/audioplayers',
  ]) {
    messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  setUpAll(boot);

  testWidgets('farfoush house frames', (tester) async {
    tester.view.physicalSize = const Size(540, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final total = (FarfoushHouseScene.duration * kFps).round();
    final out = Directory('/tmp/farframes');
    if (out.existsSync()) out.deleteSync(recursive: true);
    out.createSync(recursive: true);

    await tester.pumpWidget(scene(0, key));
    await warmUp(tester, key);

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    for (var i = 0; i < total; i++) {
      await tester.pumpWidget(scene(i / kFps, key));
      await tester.pump(const Duration(milliseconds: 16));
      final img = await tester.runAsync(
        () => boundary.toImage(pixelRatio: 1.0),
      );
      final data = await tester.runAsync(
        () => img!.toByteData(format: ui.ImageByteFormat.png),
      );
      File('/tmp/farframes/f_${i.toString().padLeft(4, '0')}.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
    }
    expect(Directory('/tmp/farframes').listSync().length, total);
  }, timeout: const Timeout(Duration(minutes: 30)));
}
