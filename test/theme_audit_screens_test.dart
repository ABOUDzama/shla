import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/models/game_model.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/game_registry.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/theme/app_themes.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/screens/store_screen.dart';
import 'package:shella/screens/profile_screen.dart';
import 'package:shella/screens/settings_screen.dart';
import 'package:shella/screens/packs_screen.dart';
import 'package:shella/screens/arcade_section_screen.dart';
import 'package:shella/screens/mascot_studio_screen.dart';
import 'package:shella/screens/leaderboard_screen.dart';


/// Does the chosen theme actually reach every SCREEN, not only the games?
///
/// Each game is rendered twice, once in the cream theme and once in a dark one,
/// and the two images are compared pixel by pixel. A game that paints its own
/// fixed colours comes out nearly identical in both, which is exactly the
/// complaint: the theme shows on some screens and leaves the rest behind.
///
/// Prints one line per game with the share of pixels that changed, and fails
/// only if a screen does not render at all. PNGs land in the temp dir for the
/// report.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final outDir = Directory('${Directory.systemTemp.path}/shla_theme_audit');

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black',
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      final loader = FontLoader('Cairo')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    final icons = await File(
      Platform.environment['HOME']! +
          '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons)));
    await iconLoader.load();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
  });

  String slug(String s) => s
      .replaceAll(RegExp(r'[^\u0621-\u064A0-9A-Za-z]+'), '_')
      .replaceAll(RegExp('_+'), '_');

  Future<void> settle(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<(Uint8List, Uint8List)?> shoot(
    WidgetTester tester,
    Widget screen,
  ) async {
    tester.takeException();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(key: boundaryKey, child: screen),
        ),
      ),
    );
    await settle(tester, 4);
    if (tester.takeException() != null) return null;
    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await tester.runAsync(() => boundary.toImage());
    if (image == null) return null;
    final raw = await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    final png = await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    );
    image.dispose();
    if (raw == null || png == null) return null;
    return (raw.buffer.asUint8List(), png.buffer.asUint8List());
  }

  /// Share of pixels that differ between two renders of the same screen.
  double diff(Uint8List a, Uint8List b) {
    if (a.length != b.length || a.isEmpty) return 1;
    var changed = 0;
    final n = a.length ~/ 4;
    for (var i = 0; i < a.length; i += 4) {
      final d = (a[i] - b[i]).abs() +
          (a[i + 1] - b[i + 1]).abs() +
          (a[i + 2] - b[i + 2]).abs();
      if (d > 12) changed++;
    }
    return changed / n;
  }


  /// Screens, not games: the same pixel test, but on the pages a player
  /// actually moves through. A screen that paints its own colours comes out
  /// nearly identical in both themes and fails here.
  testWidgets('every screen follows the chosen theme', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    outDir.createSync(recursive: true);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            for (final w in [
              FontWeight.w400,
              FontWeight.w700,
              FontWeight.w900,
            ])
              Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
          ],
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await tester.pump();

    final screens = <String, Widget>{
      'home': const HomeScreen(),
      'store': const StoreScreen(),
      'profile': const ProfileScreen(),
      'settings': const SettingsScreen(),
      'packs': const PacksScreen(),
      'arcade': const ArcadeSectionScreen(),
      'studio': const MascotStudioScreen(),
      'leaderboard': const LeaderboardScreen(),
    };
    final blind = <String>[];
    final broken = <String>[];

    for (final entry in screens.entries) {
      ThemeService.current.value = themeById('cream');
      final cream = await shoot(tester, entry.value);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 60));
      ThemeService.current.value = themeById('space');
      final space = await shoot(tester, entry.value);
      if (cream == null || space == null) {
        broken.add(entry.key);
        continue;
      }
      final d = diff(cream.$1, space.$1);
      // ignore: avoid_print
      print('SCREENTHEME ${d.toStringAsFixed(3)} ${entry.key}');
      if (d < 0.03) blind.add('${entry.key} (${(d * 100).toStringAsFixed(1)}%)');
      File('${outDir.path}/screen_cream_${entry.key}.png')
          .writeAsBytesSync(cream.$2);
      File('${outDir.path}/screen_space_${entry.key}.png')
          .writeAsBytesSync(space.$2);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 120));
      tester.takeException();
    }

    // ignore: avoid_print
    print('SCREENAUDIT screens=${screens.length} broken=${broken.length} '
        'blind=${blind.length}');
    for (final b in broken) {
      // ignore: avoid_print
      print('SCREENAUDIT BROKEN $b');
    }
    for (final b in blind) {
      // ignore: avoid_print
      print('SCREENAUDIT BLIND $b');
    }
    ThemeService.current.value = themeById('cream');
    expect(broken, isEmpty);
    // الحكم الحقيقي: أي شاشة ما بتتغيرش مع الثيم = فشل، مش تحذير.
    expect(blind, isEmpty, reason: 'screens that ignore the theme: $blind');
  });
}
