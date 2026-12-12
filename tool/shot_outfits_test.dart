import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/mascot/dressed_mascot.dart';
import 'package:shella/mascot/outfit_registry.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

/// شيت اللبس: الطير لابس فعلاً، على فريم واقف وفريم طاير.
///
/// الرندر هيدلس من نفس الودجت اللي التطبيق بيرسمها، مش محاكاة بايثون.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    AudioService.mutedForTests = true;
  });

  Future<void> shoot(WidgetTester tester, String path, Widget child) async {
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFFFAFAFA),
        body: RepaintBoundary(key: key, child: child),
      ),
    ));
    await tester.pumpAndSettle();
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
    debugPrint('SHOT $path ${img.width}x${img.height}');
    img.dispose();
  }

  testWidgets('worn outfits follow the frame', (tester) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1.0;
    final skins = <String>['', 'ramadan', 'winter', 'ember'];
    final frames = <String>['fr_idle1', 'fl_mid', 'fl_up45'];
    final outfits = <List<String>>[
      <String>['cap'],
      <String>['glasses'],
      <String>['scarf'],
      <String>['apron'],
      <String>['cape'],
      <String>['cap', 'glasses', 'scarf', 'apron', 'cape'],
    ];
    final cells = <Widget>[];
    for (final s in skins) {
      for (final f in frames) {
        for (final o in outfits) {
          cells.add(Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
            DressedMascot(size: 150, frame: f, skin: s, outfits: o),
            Text('${s.isEmpty ? 'base' : s} $f ${o.join("+")}',
                style: const TextStyle(fontSize: 7)),
          ]));
        }
      }
    }
    await shoot(
      tester,
      '/downloads/outfit_probe.png',
      SingleChildScrollView(
        child: Wrap(children: cells.map((c) => SizedBox(width: 156, child: c)).toList()),
      ),
    );
    expect(cells.length, 4 * 3 * outfits.length);
    for (final o in kOutfits) {
      expect(Landmarks.anchorFor(o.id), isNotEmpty);
    }
  });
}
