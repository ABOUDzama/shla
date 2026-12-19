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
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/settings_service.dart';

/// لقطات سريعة من لحظات مختارة في المشهد، عشان نراجع بعيننا قبل تصوير
/// الفيديو الكامل.
const List<double> kProbeTimes = <double>[
  0.5, 0.85, 1.9, 2.35, 2.95, 3.9, 4.95, 5.6,
  6.7, 7.6, 8.8, 9.05, 10.4, 11.9, 13.0, 14.2, 15.7,
];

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    PetSfx.mutedForTests = true;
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
      messenger.setMockMethodCallHandler(
        MethodChannel(ch),
        (call) async => null,
      );
    }
  });

  testWidgets('farfoush tap reactions', (tester) async {
    tester.view.physicalSize = const Size(540, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final out = Directory('/tmp/farfreact');
    if (out.existsSync()) out.deleteSync(recursive: true);
    out.createSync(recursive: true);

    Widget scene(double t) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: FarfoushHouseScene(t: t),
        ),
      ),
    );

    await tester.pumpWidget(scene(0));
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

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    var shot = 0;
    Future<void> grab(double t, String name) async {
      await tester.pumpWidget(scene(t));
      await tester.pump(const Duration(milliseconds: 16));
      final img = await tester.runAsync(
        () => boundary.toImage(pixelRatio: 1.0),
      );
      final data = await tester.runAsync(
        () => img!.toByteData(format: ui.ImageByteFormat.png),
      );
      File('/tmp/farfreact/${shot.toString().padLeft(2, '0')}_$name.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
      shot++;
    }

    // فرفوش واقف في النص عند ٠.٥ — بنوقّت المشهد على ٤.٦ (واقف على ٠.٤٠).
    await grab(4.6, 'before');
    await tester.tapAt(const Offset(216, 755));
    await tester.pump();
    await grab(4.72, 'farfoush_015');
    await grab(4.95, 'farfoush_035');
    await grab(5.25, 'farfoush_065');
    await grab(5.65, 'farfoush_after');

    // البطة على ٠.١٦ عند ٥.٠.
    await tester.tapAt(const Offset(86, 735));
    await tester.pump();
    await grab(5.20, 'duck_030');
    await grab(5.55, 'duck_065');

    expect(shot, 7);
  }, timeout: const Timeout(Duration(minutes: 10)));
}
