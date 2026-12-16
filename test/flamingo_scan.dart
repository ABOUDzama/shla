import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/mascot/dressed_mascot.dart';
import 'package:shella/mascot/farfoush_rig.dart';
import 'package:shella/mascot/outfit_registry.dart';
import 'package:shella/services/outfit_service.dart';

const List<String> kPieces = <String>[
  'longcoat', 'poncho', 'bomber', 'trench', 'parka', 'raincoat', 'puffer',
  'duffel', 'abaya', 'overalls', 'bathrobe', 'gown', 'galabeya', 'wizardrobe',
  'kimono', 'haori', 'lonetunic', 'cardigan', 'quilt',
];
const List<String> kForms = <String>['flamingo'];
const double kCell = 200;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outDir = Directory(
      '${Platform.environment['HOME']}/shots/${Platform.environment['OUT'] ?? 'flam2'}');

  testWidgets('all forms scan', (tester) async {
    Outfit.allowAllFormsForTests = true;
    final forced = double.tryParse(Platform.environment['SCALE'] ?? '');
    if (forced != null) {
      Landmarks.debugScale = <String, double>{
        for (final id in kPieces) id: forced,
      };
    }
    tester.view.physicalSize = const Size(kCell, kCell);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    if (!outDir.existsSync()) outDir.createSync(recursive: true);

    Future<void> capture(String name, String skin, String id) async {
      FarfoushRig.skin = skin;
      OutfitService.worn.value = <OutfitSlot, String>{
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
              child: SizedBox(
                width: kCell,
                height: kCell,
                child: FarfoushRig(size: kCell, idleMotion: false, blink: false),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final image = await tester.runAsync(() => layer.toImage(b.paintBounds, pixelRatio: 1.0));
      final data = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
      File('${outDir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    }

    for (final f in kForms) {
      for (final id in kPieces) {
        await capture('${f}_$id', f, id);
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });
}
