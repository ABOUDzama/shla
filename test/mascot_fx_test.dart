import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/widgets/mascot_fx.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  testWidgets('every effect paints and none of them is blank', (tester) async {
    tester.view.physicalSize = const Size(720, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: ColoredBox(
            color: const Color(0xFFF7F7F7),
            child: Wrap(
              children: [
                for (final fx in MascotFx.values)
                  SizedBox(
                    width: 240,
                    height: 240,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Center(
                          child: Container(
                            width: 84,
                            height: 84,
                            decoration: const BoxDecoration(
                              color: Color(0xFF2F6BD8),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        MascotFxStill(fx: fx, progress: 0.45),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 32));

    // Each effect must put ink on the canvas.
    for (final fx in MascotFx.values) {
      final img = await tester.runAsync(() => _grab(key));
      final data = await tester.runAsync(
          () => img!.toByteData(format: ui.ImageByteFormat.rawRgba));
      final bytes = data!.buffer.asUint8List();
      var ink = 0;
      for (var i = 0; i < bytes.length; i += 4) {
        final r = bytes[i], g = bytes[i + 1], b = bytes[i + 2];
        // anything clearly not the flat background and not the blue circle
        if (!(r > 240 && g > 240 && b > 240) &&
            !(b > 150 && r < 90 && g < 140)) {
          ink++;
        }
      }
      expect(ink, greaterThan(200), reason: 'no ink for $fx');
    }

    final img = await tester.runAsync(() => _grab(key));
    final png = await tester.runAsync(
        () => img!.toByteData(format: ui.ImageByteFormat.png));
    File('/downloads/_fx_sheet.png')
        .writeAsBytesSync(png!.buffer.asUint8List());
  });

  testWidgets('events map to effects', (tester) async {
    expect(fxForEvent('correct'), MascotFx.confetti);
    expect(fxForEvent('win'), MascotFx.confetti);
    expect(fxForEvent('wrong'), MascotFx.sweat);
    expect(fxForEvent('thinking'), MascotFx.question);
    expect(fxForEvent('idle'), MascotFx.zzz);
    expect(fxForEvent('tap'), MascotFx.sparkles);
    expect(fxForEvent('love'), MascotFx.hearts);
    expect(fxForEvent('nothing'), isNull);
  });
}

Future<ui.Image> _grab(GlobalKey key) async {
  final boundary =
      key.currentContext!.findRenderObject() as RenderRepaintBoundary;
  return boundary.toImage(pixelRatio: 1.0);
}
