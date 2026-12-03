import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:shella/widgets/bottom_nav.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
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

  testWidgets('bluetooth section entry', (tester) async {
    tester.view.physicalSize = const Size(824, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: MediaQuery(
        data: MediaQueryData.fromView(tester.view).copyWith(viewPadding: const EdgeInsets.only(bottom: 20)),
        child: RepaintBoundary(
        key: boundaryKey,
        child: Stack(children: [
          Positioned.fill(child: BluetoothScreen(
          embedded: true,
          platform: ShotPlatform(),
          transportFactory: () => FakeTransport('shot'),
        )),
          Positioned(left: 0, right: 0, bottom: 0, child: Directionality(textDirection: TextDirection.rtl, child: ShlaBottomNav(
            current: 6, onSelect: (_) {},
            destinations: const [
              ShlaNavDestination(index: 0, label: 'الألعاب', icon: Icons.sports_esports_rounded),
              ShlaNavDestination(index: 5, label: 'أونلاين', icon: Icons.public_rounded),
              ShlaNavDestination(index: 1, label: 'شلتي', icon: Icons.groups_rounded),
              ShlaNavDestination(index: 2, label: '1234', icon: Icons.smartphone_rounded),
              ShlaNavDestination(index: 4, label: 'الكأس', icon: Icons.emoji_events_rounded),
              ShlaNavDestination(index: 3, label: 'الترتيب', icon: Icons.leaderboard_rounded),
              ShlaNavDestination(index: 6, label: 'بلوتوث', icon: Icons.bluetooth_rounded),
            ]))),
        ]),
      ))));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    // The permission check runs async; let it settle before capturing.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 700)));
    await tester.pump();
    await tester.runAsync(() async {
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/bt_entry5.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    debugPrint('SHOT /downloads/bt_entry5.png');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
