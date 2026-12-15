import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/game_registry.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/theme/app_themes.dart';
import 'package:shella/widgets/game_intro_widget.dart';

/// نفس الشاشة على ثيمين مختلفين: الهوم وصفحة تعريف لعبة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final outDir = Directory('${Directory.systemTemp.path}/themes');

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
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
            '/sdk/bin/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes()
        .catchError((_) => File(Platform.environment['HOME']! +
                '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
            .readAsBytes());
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

  Future<void> grab(WidgetTester tester, String name, Widget screen) async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: RepaintBoundary(
          key: boundaryKey,
          child: Directionality(textDirection: TextDirection.rtl, child: screen),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 160));
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 800)));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 160));
    }
    tester.takeException();
    final b = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final layer = b.debugLayer! as OffsetLayer;
    final image = await tester.runAsync(() => layer.toImage(b.paintBounds, pixelRatio: 2.0));
    final data = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
    File('${outDir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('THEME $name');
  }

  testWidgets('same screens, two themes', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final t in <ShlaTheme>[kThemeCream, kThemeNight]) {
      ThemeService.current.value = t;
      await grab(tester, 'home_${t.id}', const HomeScreen());
      await grab(
        tester,
        'intro_${t.id}',
        // زي التطبيق: صفحة التعريف جوه سكافولد بخلفية الثيم.
        Scaffold(
          backgroundColor: ThemeService.palette.bg,
          body: GameIntroWidget(
            title: 'كود نيمز',
            description: 'كلمتين وسكة',
            icon: '',
            onStart: () {},
          ),
        ),
      );
    }
    ThemeService.current.value = kThemeCream;
  });

  testWidgets('offline game on two themes', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final g = GameRegistry.games.firstWhere((e) => e.title == 'الضامة');
    for (final t in <ShlaTheme>[kThemeCream, kThemeNight]) {
      ThemeService.current.value = t;
      // مفتاح جديد لكل ثيم: نفس الودجت ممكن يترجع من الكاش وميتعادش بناءه.
      await grab(tester, 'game_${t.id}', KeyedSubtree(key: ValueKey<String>(t.id), child: g.screen));
    }
    ThemeService.current.value = kThemeCream;
  });
}
