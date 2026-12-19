import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/farfoush_house_scene.dart';
import 'package:shella/services/settings_service.dart';

/// يصوّر مشهد البيت فريم-بفريم عشان يتحوّل فيديو و GIF.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    final b = await File('assets/fonts/Cairo-Bold.ttf').readAsBytes();
    await (FontLoader(
      'Cairo',
    )..addFont(Future.value(ByteData.sublistView(b)))).load();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(ch),
        (call) async => null,
      );
    }
  });

  testWidgets('farfoush house frames', (tester) async {
    tester.view.physicalSize = const Size(540, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const fps = 24;
    final total = (FarfoushHouseScene.duration * fps).round();
    final out = Directory('/tmp/farframes');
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

    // سخّن كل الصور الأول عشان كل فريم يطلع كامل.
    await tester.pumpWidget(scene(0));
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(FarfoushHouseScene));
      const names = <String>[
        'fr_idle1', 'fr_idle2', 'fr_idle3', 'fr_idle4', 'fr_idle5',
        'fr_blink', 'fr_hi', 'fr_laugh',
        'fl_down', 'fl_mid', 'fl_up',
      ];
      for (final n in names) {
        await precacheImage(
          AssetImage('assets/mascot_rig/frames/$n.webp'),
          ctx,
        );
      }
      await precacheImage(
        const AssetImage('assets/pet_house/room_living.webp'),
        ctx,
      );
    });

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    for (var i = 0; i < total; i++) {
      await tester.pumpWidget(scene(i / fps));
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
  });
}
