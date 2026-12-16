import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/dressed_mascot.dart';
import 'package:shella/mascot/farfoush_rig.dart';
import 'package:shella/mascot/outfit_registry.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/outfit_service.dart';
import 'package:shella/services/settings_service.dart';

/// نفس رندر التطبيق (FarfoushRig) — عشان نعرف العيب الحقيقي من عيب الهارنس.
const List<(String, List<String>)> kPlan = <(String, List<String>)>[
  ('ramadan', <String>['', 'cap']),
  ('violet', <String>['', 'cap']),
  ('crocodile', <String>['', 'halo']),
  ('jerboa', <String>['', 'bowtie', 'necktie']),
  ('parrot', <String>['', 'cape']),
  ('peacock', <String>['', 'cape', 'bowtie']),
  ('flamingo', <String>['', 'cape', 'halo']),
  ('goat', <String>['', 'halo']),
  ('pharaoh', <String>['', 'cap']),
  ('rooster', <String>['', 'bowtie', 'necktie']),
];

const double kCell = 200;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outDir = Directory('${Platform.environment['HOME']}/shots/real');

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final p in kPlan) {
      await Landmarks.preload(p.$1);
    }
    await Landmarks.preloadFit();
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  testWidgets('real renderer wear scan', (tester) async {
    tester.view.physicalSize = const Size(kCell, kCell);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Future<void> capture(String name, String skin, List<String> outfits) async {
      FarfoushRig.skin = skin;
      OutfitService.worn.value = <OutfitSlot, String>{
        for (final id in outfits)
          if (id.isNotEmpty)
            kOutfits.firstWhere((o) => o.id == id).slot: id,
      };
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              color: const Color(0xFFFFFFFF),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (final _ in <int>[0])
                    SizedBox(
                      width: kCell,
                      height: kCell,
                      child: FarfoushRig(
                        size: kCell,
                        idleMotion: false,
                        blink: false,
                      ),
                    ),
                ],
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
      print('REAL $name');
    }

    for (final (skin, outfits) in kPlan) {
      for (final id in outfits) {
        await capture('r_${skin}_${id.isEmpty ? 'none' : id}', skin,
            id.isEmpty ? const <String>[] : <String>[id]);
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
  });
}
