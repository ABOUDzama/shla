import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shella/data/user_packs.dart';
import 'package:shella/mascot/floating_mascot.dart';
import 'package:shella/mascot/mascot_controller.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/services/settings_service.dart';

/// Headless capture of the image pack flow with a fake picker.

class _FakePathProvider extends PathProviderPlatform {
  final String root;
  _FakePathProvider(this.root);
  @override
  Future<String?> getApplicationDocumentsPath() async => root;
  @override
  Future<String?> getTemporaryPath() async => root;
}

class _FakePicker extends ImagePickerPlatform {
  final List<String> paths;
  _FakePicker(this.paths);
  @override
  Future<List<XFile>> getMultiImageWithOptions({MultiImagePickerOptions? options}) async =>
      paths.map((p) => XFile(p)).toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final dir = Directory('/tmp/frames');
  var n = 0;

  setUpAll(() async {
    final tmp = Directory.systemTemp.createTempSync('shla_pick_');
    // real PNGs so the thumbnails decode in the capture
    final a = File('test/fixtures/pick_a.png').copySync('${tmp.path}/one.png');
    final b = File('test/fixtures/pick_b.png').copySync('${tmp.path}/two.png');
    ImagePickerPlatform.instance = _FakePicker([a.path, b.path]);
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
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
    final emojiBytes = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emojiBytes))))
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

  Future<void> frames(WidgetTester tester, int count, {int ms = 120}) async {
    for (var i = 0; i < count; i++) {
      if (i % 4 == 0) {
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 40)),
        );
      }
      await tester.pump(Duration(milliseconds: ms));
      final boundary =
          boundaryKey.currentContext!.findRenderObject()
              as RenderRepaintBoundary;
      final image = await tester.runAsync(
        () => boundary.toImage(pixelRatio: 1.0),
      );
      final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.png),
      );
      File(
        '/tmp/frames/f${n.toString().padLeft(4, '0')}.png',
      ).writeAsBytesSync(data!.buffer.asUint8List());
      n++;
    }
  }

  testWidgets('capture packs flow', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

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

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: FloatingMascotLayer(
              bottomReserve: 82 + MediaQuery.of(context).viewPadding.bottom,
              child: child!,
            ),
          ),
        ),
        home: const HomeScreen(),
      ),
    );
    MascotController.instance.reset();
    // real async so the mascot sheets decode before the first frames
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 600)),
    );
    await frames(tester, 12, ms: 120);
    await tester.tap(find.text('الباكات'));
    await frames(tester, 14, ms: 140);
    await tester.tap(find.text('باك من عندك'));
    await frames(tester, 12, ms: 140);
    await tester.tap(find.byType(DropdownButton<String>));
    await frames(tester, 10, ms: 140);
    await tester.tap(find.textContaining('حقيقي ولا خدعة').last);
    await frames(tester, 10, ms: 140);
    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.first, 'صور الشلة');
    await frames(tester, 5, ms: 120);
    await tester.tap(find.text('احفظ'));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    await frames(tester, 10, ms: 140);
    // the label step: each picked image gets its own real / AI tag
    // ignore: avoid_print
    print('TAGROWS: ${find.textContaining('صورة ').evaluate().length}');
    await frames(tester, 10, ms: 160);
    await tester.tap(find.text('AI').last);
    await frames(tester, 10, ms: 160);
    await tester.tap(find.text('احفظ الباك'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 80)));
    }
    await frames(tester, 12, ms: 140);
    await tester.enterText(find.byType(TextField).first, 'صور الشلة');
    await frames(tester, 14, ms: 140);
    // ignore: avoid_print
    print('FOUND: ${find.text('صور الشلة').evaluate().length}');
    // ignore: avoid_print
    print('PACKS: ${UserPacks.packs.length}');
    // ignore: avoid_print
    print('FRAMES: $n');
  });
}
