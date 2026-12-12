import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/arcade_section_screen.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/game_registry.dart';
import 'package:shella/services/settings_service.dart';

/// Counts what the two grids actually show on screen (not just what the
/// registry holds): the الألعاب tab and the ١٢٣٤ tab, scrolled to the end.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons))))
        .load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emoji))))
        .load();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(ch),
        (call) async => null,
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
  });

  tearDownAll(() => AudioService.mutedForTests = false);

  Future<void> settle(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> warm(WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            for (final w in [
              FontWeight.w400,
              FontWeight.w600,
              FontWeight.w900,
            ])
              Text('warm', style: GoogleFonts.cairo(fontWeight: w)),
          ],
        ),
      ),
    );
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await tester.pump();
  }

  /// Scrolls the primary scrollable to the end, collecting every visible text.
  Future<Set<String>> sweep(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(textDirection: TextDirection.rtl, child: screen),
      ),
    );
    await settle(tester, 6);
    final seen = <String>{};
    void collect() {
      for (final e in find.byType(Text).evaluate()) {
        final d = (e.widget as Text).data;
        if (d != null) seen.add(d.trim());
      }
    }

    collect();
    for (var step = 0; step < 40; step++) {
      final scrollables = find.byType(Scrollable);
      if (scrollables.evaluate().isEmpty) break;
      final state = tester.state<ScrollableState>(scrollables.first);
      final max = state.position.maxScrollExtent;
      if (state.position.pixels >= max - 1) break;
      await tester.drag(scrollables.first, const Offset(0, -400));
      await settle(tester, 3);
      collect();
    }
    // Drop the tree cleanly so no scheduled relayout outlives the test.
    await tester.pumpWidget(const SizedBox.shrink());
    // Let the platform's font-change message arrive and its frame run while
    // the test is still alive, otherwise the scheduler complains at teardown.
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 400)),
    );
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    return seen;
  }

  testWidgets('الألعاب tab shows exactly the 50 main-grid games', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await warm(tester);

    final expected = GameRegistry.games
        .where((g) => g.arcade1234 != true)
        .map((g) => g.title)
        .toSet();
    final seen = await sweep(tester, const HomeScreen());
    final found = expected.where(seen.contains).toSet();
    final leaked = GameRegistry.games
        .where((g) => g.arcade1234)
        .map((g) => g.title)
        .where(seen.contains)
        .toSet();
    // ignore: avoid_print
    print('GRID main expected=${expected.length} shown=${found.length} '
        'leaked1234=${leaked.length}');
    final missing = expected.difference(found);
    if (missing.isNotEmpty) {
      // ignore: avoid_print
      print('GRID MAIN MISSING ${missing.join(" | ")}');
    }
    expect(found.length, expected.length);
    expect(leaked, isEmpty);
  });

  testWidgets('١٢٣٤ tab shows exactly the 50 arcade games', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await warm(tester);

    final expected = GameRegistry.games
        .where((g) => g.arcade1234)
        .map((g) => g.title)
        .toSet();
    final seen = await sweep(tester, const ArcadeSectionScreen());
    final found = expected.where(seen.contains).toSet();
    final missing = expected.difference(found);
    // ignore: avoid_print
    print('GRID 1234 expected=${expected.length} shown=${found.length}');
    if (missing.isNotEmpty) {
      // ignore: avoid_print
      print('GRID 1234 MISSING ${missing.join(" | ")}');
    }
    expect(found.length, expected.length);
  });
}
