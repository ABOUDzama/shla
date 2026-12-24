import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/farfoush_rig.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/settings_service.dart';

/// لما المستخدم يغيّر الشخصية من الاستوديو، أي فرفوش مرسوم في التطبيق (زرار
/// البيت مثلًا) لازم يتغيّر على طول من غير restart.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    PetSfx.mutedForTests = true;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in <String>['Regular', 'Bold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)))).load();
    }
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in <String>[
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (MethodCall call) async => null);
    }
  });

  String assetOf(WidgetTester tester) {
    final Finder img = find.descendant(
      of: find.byType(FarfoushRig),
      matching: find.byType(Image),
    );
    final Image w = tester.widget<Image>(img.first);
    final ImageProvider p = w.image;
    return p is AssetImage ? p.assetName : p.runtimeType.toString();
  }

  testWidgets('زرار البيت بيتغير مع الشخصية', (WidgetTester tester) async {
    FarfoushRig.skin = '';
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Center(child: FarfoushRig(size: 34, blink: false)))),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final String before = assetOf(tester);
    // ignore: avoid_print
    print('BEFORE $before');
    expect(before.contains('mascot_rig'), isTrue);

    FarfoushRig.skin = 'peacock';
    await tester.pump(const Duration(milliseconds: 300));
    final String after = assetOf(tester);
    // ignore: avoid_print
    print('AFTER $after');
    expect(after.contains('mascot_skins/peacock'), isTrue);

    FarfoushRig.skin = '';
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
