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

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = await File(f).readAsBytes();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final shotKey = GlobalKey();
  setUp(() => AudioService.mutedForTests = true);

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'user_name': 'عبود'});
    await SettingsService.init();
    await _font('Tajawal', [
      'assets/fonts/Cairo-Regular.ttf',
      'assets/fonts/Tajawal-Bold.ttf',
      'assets/fonts/Tajawal-ExtraBold.ttf',
    ]);
    await _font('Cairo', [
      'assets/fonts/Cairo-Regular.ttf',
      'assets/fonts/Cairo-Bold.ttf',
      'assets/fonts/Cairo-ExtraBold.ttf',
    ]);
    final icons = await File(
      Platform.environment['HOME']! +
          '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(Future.value(ByteData.sublistView(icons)))).load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader(
      'Noto Color Emoji',
    )..addFont(Future.value(ByteData.sublistView(emoji)))).load();
  });

  testWidgets('bluetooth lobby badge shot', (tester) async {
    await tester.binding.setSurfaceSize(const Size(760, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final link = FakeLink();
    final guest = BluetoothScreen(
      platform: ShotPlatform(),
      transportFactory: () => link.b,
    );
    final host = BluetoothScreen(
      platform: ShotPlatform(),
      transportFactory: () => link.a,
    );

    Future<void> settle() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: shotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Tajawal'),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Row(
              children: [
                SizedBox(width: 206, height: 900, child: host),
                const SizedBox(width: 6),
                SizedBox(width: 206, height: 900, child: guest),
              ],
            ),
          ),
        ),
      ),
    );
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

    // ننزل لحد الدومينو والجاسوس
    await tester.dragUntilVisible(
      find.byKey(const Key('bt_start_domino')).first,
      find.byType(GridView).first,
      const Offset(0, -220),
    );
    await settle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }

    await tester.runAsync(() async {
      final boundary =
          shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File(
        '/downloads/bt_badge.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    debugPrint('SHOT /downloads/bt_badge.png');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
