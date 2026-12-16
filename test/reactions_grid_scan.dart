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
import 'package:shella/mascot/mascot_skin.dart';

const List<String?> kRx = <String?>[null, 'tickle', 'laugh', 'sad', 'angry'];
const double kCell = 100;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final outDir = Directory('${Platform.environment['HOME']}/shots/rx');

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    for (final s in MascotSkin.available) {
      await Landmarks.preload(s);
    }
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future<ByteData>.value(ByteData.sublistView(emoji))))
        .load();
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  for (final skin in (MascotSkin.available.toList()..sort())) {
    testWidgets('rx $skin', (tester) async {
      tester.view.physicalSize = Size(kCell * kRx.length, kCell);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      FarfoushRig.skin = skin;
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              color: const Color(0xFFF3EADA),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (final rx in kRx)
                    Container(
                      width: kCell,
                      height: kCell,
                      color: const Color(0xFFFFFFFF),
                      child: FarfoushRig(
                        key: ValueKey<String>('$skin-${rx ?? 'idle'}'),
                        size: kCell,
                        expression: 'idle',
                        reaction: rx,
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
        await tester.pump(const Duration(milliseconds: 140));
      }
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 700)));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 140));
      }
      final b =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final image = await tester.runAsync(
          () => layer.toImage(b.paintBounds, pixelRatio: 2.0));
      final data = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.png));
      File('${outDir.path}/$skin.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('RX $skin');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 200));
    });
  }
}
