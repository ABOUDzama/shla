import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/drifting_mascot.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/screens/arcade_section_screen.dart';
import 'package:shella/screens/settings_screen.dart';
import 'package:shella/widgets/game_intro_widget.dart';
import 'package:shella/widgets/offline_game_scaffold.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/theme/app_themes.dart';
import 'package:shella/theme/flat_theme.dart';

/// Before/after stills for the look pass: the home page with the mascot, and
/// settings. Writes /tmp/ui_<screen>_<label>.png.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      final loader = FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    final icons = await File(Platform.environment['HOME']! + '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytes();
    final il = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)));
    await il.load();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (c) async => null);
    }
  });

  Future<void> shoot(WidgetTester tester, Widget screen, String name) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(key: key, child: screen),
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 700)));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await tester.runAsync(() => b.toImage());
    final data = await tester.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
    File('/tmp/ui_$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    expect(data.lengthInBytes, greaterThan(8000));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('home and settings stills', (tester) async {
    ThemeService.current.value = themeById('cream');
    await shoot(tester, Builder(builder: (context) => DriftingMascotLayer(
      fixedPos: const Offset(120, 420),
      bottomReserve: 66 + 18 + MediaQuery.of(context).viewPadding.bottom,
      child: const HomeScreen(),
    )), 'home_after');
    await shoot(tester, const SettingsScreen(), 'settings_after');
    await shoot(
      tester,
      OfflineGameScaffold(
        title: 'إكس أو',
        backgroundColor: FlatColors.bg,
        body: GameIntroWidget(
          title: 'إكس أو',
          description: 'ثلاثة في صف واحد تفوز. العبوا على نفس الموبايل.',
          icon: 'xo',
          playersLabel: '٢ لاعبين',
          onStart: () {},
        ),
      ),
      'intro_after',
    );
    await shoot(tester, const ArcadeSectionScreen(), 'arcade_after');
    // الطير بحركة حقيقية (مش مثبّت): بيتأكد إنه مابيقفش فوق كلام.
    ThemeService.current.value = themeById('cream');
    await shoot(
      tester,
      Builder(
        builder: (context) => DriftingMascotLayer(
          bottomReserve: 66 + 18 + MediaQuery.of(context).viewPadding.bottom,
          child: const HomeScreen(),
        ),
      ),
      'home_drift',
    );
  });
}
