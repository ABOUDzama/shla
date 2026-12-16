import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/dressed_mascot.dart';
import 'package:shella/mascot/farfoush_rig.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

const double kCell = 200;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outDir = Directory('${Platform.environment['HOME']}/shots/real');

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final s in <String>['ramadan', 'violet']) {
      await Landmarks.preload(s);
    }
    await Landmarks.preloadFit();
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  testWidgets('crest hidden comparison', (tester) async {
    tester.view.physicalSize = const Size(kCell, kCell);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Future<void> capture(String name, String skin, bool hidden) async {
      FarfoushRig.skin = skin;
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              color: const Color(0xFFFFFFFF),
              child: SizedBox(
                width: kCell,
                height: kCell,
                child: FarfoushRig(
                  size: kCell,
                  idleMotion: false,
                  blink: false,
                  crestHidden: hidden,
                ),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 320)));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      final b =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final image = await tester.runAsync(
          () => layer.toImage(b.paintBounds, pixelRatio: 1.5));
      final data = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.png));
      File('${outDir.path}/$name.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('CREST $name');
    }

    await capture('c_ramadan_crest', 'ramadan', false);
    await capture('c_ramadan_nocrest', 'ramadan', true);
    await capture('c_violet_crest', 'violet', false);
    await capture('c_violet_nocrest', 'violet', true);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
  });
}
