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

class ShotPlatform implements BtPlatform {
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

/// Host and guest on the fake link, side by side, so the host's lobby can be
/// captured after the two phones actually connect.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final hostKey = GlobalKey();
  setUp(() => AudioService.mutedForTests = true);

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'user_name': 'هوست'});
    await SettingsService.init();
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
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emoji))))
        .load();
  });

  testWidgets('bluetooth lobby after the two phones connect', (tester) async {
    tester.view.physicalSize = const Size(1648, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final link = FakeLink();
    final host = BluetoothScreen(
      platform: ShotPlatform(),
      transportFactory: () => link.a,
    );
    final guest = BluetoothScreen(
      platform: ShotPlatform(),
      transportFactory: () => link.b,
    );

    Future<void> settle() async {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(
          children: [
            Expanded(
              child: RepaintBoundary(
                key: hostKey,
                child: SizedBox(width: 412, height: 900, child: host),
              ),
            ),
            Expanded(
              child: SizedBox(width: 412, height: 900, child: guest),
            ),
          ],
        ),
      ),
    ));
    await settle();

    await tester.tap(find.byKey(const Key('bt_host')).first);
    await settle();
    await tester.tap(find.byKey(const Key('bt_join')).last);
    await settle();
    final room = find.byKey(const Key('bt_room_A'));
    if (room.evaluate().isNotEmpty) {
      await tester.tap(room.first);
      await settle();
    }

    // Let the cover images load (asset decoding needs real async).
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.runAsync(() async {
      final boundary =
          hostKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/bt_lobby3.png')
          .writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    debugPrint('SHOT /downloads/bt_lobby3.png');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
