import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/dressed_mascot.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

/// كل المقاسات اللي عندنا (٢٥).
const List<String> kForms = <String>['chameleon', 'crocodile', 'donkey', 'duck', 'ember', 'fennec', 'flamingo', 'goat', 'hedgehog', 'honey', 'hoopoe', 'hummingbird', 'jerboa', 'owl', 'parrot', 'peacock', 'pelican', 'penguin', 'pharaoh', 'ramadan', 'rooster', 'rose', 'toucan', 'violet', 'winter'];

/// كل اللبس (٦٠).
const List<String> kOutfits = <String>['cap', 'earmuffs', 'partyhat', 'halo', 'bandana', 'crown', 'crown2', 'tophat', 'gradcap', 'wizard', 'headphones', 'propbeanie', 'pharaoh', 'glasses', 'sunglasses', 'sunglasses2', 'sunglasses3', 'goggles', 'vr', 'eyepatch', 'moustache', 'scarf', 'scarf2', 'trailscarf', 'wingscarf', 'bowtie', 'bowtie2', 'medal', 'goldchain', 'necktie', 'shawl', 'apron', 'sash', 'hoodie', 'tuxedo', 'jersey', 'labcoat', 'longcoat', 'poncho', 'bomber', 'trench', 'parka', 'raincoat', 'puffer', 'duffel', 'abaya', 'overalls', 'bathrobe', 'gown', 'galabeya', 'wizardrobe', 'kimono', 'haori', 'lonetunic', 'cardigan', 'quilt', 'belt', 'cape', 'backpack', 'angelwings'];

const double kCell = 160;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outDir = Directory('${Platform.environment['HOME']}/shots/scan');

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

  Widget row(String? outfit) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        color: const Color(0xFFFFFFFF),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final f in kForms)
              Container(
                width: kCell,
                height: kCell,
                color: const Color(0xFFFFFFFF),
                child: DressedMascot(
                  size: kCell,
                  frame: 'base',
                  skin: f,
                  outfits: outfit == null ? const <String>[] : <String>[outfit],
                ),
              ),
          ],
        ),
      ),
    );
  }

  testWidgets('outfit scan 60x25', (tester) async {
    tester.view.physicalSize = const Size(kCell * 25, kCell);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Future<void> capture(String name, String? outfit) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: key, child: row(outfit)),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 260)));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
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
    }

    await capture('row_base', null);
    // ignore: avoid_print
    print('ROW row_base');
    for (var i = 0; i < kOutfits.length; i++) {
      await capture('row_${kOutfits[i]}', kOutfits[i]);
      // ignore: avoid_print
      print('ROW $i ${kOutfits[i]}');
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
  });
}
