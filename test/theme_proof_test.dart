import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/game_registry.dart';
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/screens/arcade_section_screen.dart';
import 'package:shella/theme/app_themes.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/screens/packs_screen.dart';
import 'package:shella/screens/pet_house_screen.dart';
import 'package:shella/screens/settings_screen.dart';
import 'package:shella/screens/shellty_screen.dart';
import 'package:shella/screens/store_screen.dart';

/// صفحة تعريف لعبة، ١٠٨٠×١٩٢٠، لثلاث ألعاب كانت بتطلع مربع غلاف فاضي.
/// بنستنى تحميل الصور فعلاً (runAsync) قبل التصوير.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final outDir = Directory('${Directory.systemTemp.path}/sweep');
  final tag = Platform.environment['SHLA_TAG'] ?? 'x';

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    PetSfx.mutedForTests = true;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    for (final f in ['Tajawal-Bold.ttf', 'Tajawal-ExtraBold.ttf']) {
      final tb = await File('assets/fonts/$f').readAsBytes();
      await (FontLoader('Tajawal')..addFont(Future.value(ByteData.sublistView(tb)))).load();
    }
    final icons = await File(Platform.environment['HOME']! +
            '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
    final emojiBytes = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emojiBytes))))
        .load();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
      'plugins.flutter.io/share',
      'flutter.baseflow.com/permissions/methods',
      'com.llfbandit.record/messages',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  testWidgets('theme proof', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => ThemeService.init());

    Future<void> capture(String name) async {
      final b = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final layer = b.debugLayer! as OffsetLayer;
      final img = await tester.runAsync(() => layer.toImage(b.paintBounds, pixelRatio: 2.0));
      final data = await tester.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
      File('${outDir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT $name');
    }

    Future<void> shot(String name, Widget child, {int scrollBy = 0}) async {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
          home: Scaffold(body: RepaintBoundary(key: boundaryKey, child: child)),
        ),
      );
      for (var k = 0; k < 10; k++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 900)));
      for (var k = 0; k < 6; k++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      if (scrollBy != 0) {
        await tester.drag(find.byType(Scrollable).first, Offset(0, -scrollBy.toDouble()));
        for (var k = 0; k < 8; k++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      tester.takeException();
      await capture(name);
    }

    for (final id in <String>['cream', 'calm', 'sticker']) {
      final ok = await tester.runAsync(() => ThemeService.setTheme(id, unlocked: true));
      // ignore: avoid_print
      print('THEME $id set=$ok current=${ThemeService.current.value.id} bg=${ThemeService.palette.bg}');
      await shot('probe_$id', Container(color: ThemeService.palette.bg));
      await shot('home_$id', const HomeScreen());
      await shot('grid_$id', const HomeScreen(), scrollBy: 700);
    }
    await tester.runAsync(() => ThemeService.setTheme('cream', unlocked: true));
    await shot('settings_top', const SettingsScreen());
    await shot('settings_themes', const SettingsScreen(), scrollBy: 520);

    // إثبات الاختيار من غير فتح النسخة الكاملة: دوسة حقيقية على «هادي»
    // جوه الإعدادات، والهوم بعده على طول.
    await tester.runAsync(() => ThemeService.setTheme('cream', unlocked: false));
    await shot('pick_before', const SettingsScreen(), scrollBy: 520);
    final chip = find.text('هادي');
    // ignore: avoid_print
    print('CALM_CHIPS=${chip.evaluate().length} current=${ThemeService.current.value.id}');
    await tester.tap(chip.last);
    for (var k = 0; k < 12; k++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
    for (var k = 0; k < 4; k++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    // ignore: avoid_print
    print('AFTER_TAP current=${ThemeService.current.value.id} bg=${ThemeService.palette.bg} card=${ThemeService.palette.cardStyle}');
    await capture('pick_after');
    await shot('home_after_pick', const HomeScreen(), scrollBy: 700);
    await tester.runAsync(() => ThemeService.setTheme('cream', unlocked: false));
  }, timeout: const Timeout(Duration(minutes: 10)));
}
