import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/dressed_mascot.dart';
import 'package:shella/mascot/mascot_skin.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

const List<String> kForms = <String>[
  'chameleon', 'crocodile', 'donkey', 'duck', 'ember', 'fennec', 'flamingo',
  'goat', 'hedgehog', 'honey', 'hoopoe', 'hummingbird', 'jerboa', 'owl',
  'parrot', 'peacock', 'pelican', 'penguin', 'pharaoh', 'ramadan', 'rooster',
  'rose', 'toucan', 'violet', 'winter',
];
const List<String> kOutfits = <String>['cap', 'glasses', 'scarf', 'hoodie', 'angelwings'];
const double kCell = 96;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outDir = Directory('${Platform.environment['HOME']}/shots/fit');

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final s in kForms) {
      await Landmarks.preload(s);
    }
    await Landmarks.preload('');
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  Widget grid({required bool withOutfits}) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        color: const Color(0xFFEFE6D8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final f in kForms)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (final o in kOutfits)
                    Container(
                      width: kCell,
                      height: kCell,
                      color: const Color(0xFFFFFFFF),
                      child: DressedMascot(
                        size: kCell,
                        frame: 'base',
                        skin: f,
                        outfits: withOutfits ? <String>[o] : const <String>[],
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  testWidgets('fit grid', (tester) async {
    tester.view.physicalSize = Size(kCell * kOutfits.length, kCell * kForms.length);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final withOutfits in <bool>[false, true]) {
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: key, child: grid(withOutfits: withOutfits)),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 800)));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final image =
          await tester.runAsync(() => layer.toImage(b.paintBounds, pixelRatio: 2.0));
      final data = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.png));
      final name = withOutfits ? 'fit_with.png' : 'fit_plain.png';
      File('${outDir.path}/$name').writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT $name');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 200));
    }
  });
}
