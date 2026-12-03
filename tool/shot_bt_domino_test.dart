import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shella/bluetooth/bt_permissions.dart';
import 'package:shella/bluetooth/fake_transport.dart';
import 'package:shella/screens/bluetooth_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

class FakePlatform implements BtPlatform {
  @override
  Future<int> sdkInt() async => 34;
  @override
  Future<bool> request(List<Permission> p) async => true;
  @override
  Future<bool> anyPermanentlyDenied(List<Permission> p) async => false;
  @override
  Future<bool> bluetoothOn() async => true;
  @override
  Future<void> openAppSettings() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'current_user_name': 'عابد'});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black'
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')
            ..addFont(Future.value(ByteData.sublistView(bytes))))
          .load();
    }
    final icons = await File(Platform.environment['HOME']! +
            '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes();
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons))))
        .load();
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 30));
    }
  }

  testWidgets('bt domino two phones', (tester) async {
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Column(children: [
        for (final w in [
          FontWeight.w400,
          FontWeight.w500,
          FontWeight.w600,
          FontWeight.w700,
          FontWeight.w800,
          FontWeight.w900,
        ])
          Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
      ]),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    tester.view.physicalSize = const Size(1000, 1900);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final link = FakeLink();
    final hostW =
        BluetoothScreen(platform: FakePlatform(), transportFactory: () => link.a);
    final guestW =
        BluetoothScreen(platform: FakePlatform(), transportFactory: () => link.b);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: RepaintBoundary(
        key: boundaryKey,
        child: Row(children: [
          Expanded(
              child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Navigator(
                      onGenerateRoute: (_) =>
                          MaterialPageRoute(builder: (_) => hostW)))),
          Container(width: 2, color: const Color(0xFF2BB8D9)),
          Expanded(
              child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Navigator(
                      onGenerateRoute: (_) =>
                          MaterialPageRoute(builder: (_) => guestW)))),
        ]),
      ),
    ));
    await settle(tester);
    await tester.tap(find.byKey(const Key('bt_host')).first);
    await settle(tester);
    await tester.tap(find.byKey(const Key('bt_join')).last);
    await settle(tester);
    await tester.tap(find.byKey(const Key('bt_room_A')));
    await settle(tester);

    Future<void> shoot(String path) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      final b =
          boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final img = await b.toImage(pixelRatio: 2.0);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File(path).writeAsBytesSync(data!.buffer.asUint8List());
        debugPrint('SHOT $path ${img.width}x${img.height}');
        img.dispose();
      });
    }

    // The lobby grid holds eleven cards now; the domino card is the last one.
    await tester.dragUntilVisible(
        find.byKey(const Key('bt_start_domino')).first,
        find.byType(GridView).first,
        const Offset(0, -180));
    await settle(tester);
    await tester.tap(find.byKey(const Key('bt_start_domino')).first);
    await settle(tester);
    await tester.tap(find.byKey(const Key('bt_domino_tile_0')).first);
    await settle(tester);
    if (find.byKey(const Key('bt_domino_right')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('bt_domino_right')).first);
      await settle(tester);
    }
    await shoot('/downloads/bt_domino_flow.png');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
