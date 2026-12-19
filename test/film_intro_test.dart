import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/games/offline/film_charades_game.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/pet_sfx.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();
  setUpAll(() async {
    AudioService.mutedForTests = true;
    PetSfx.mutedForTests = true;
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    for (final n in ['Regular','Medium','SemiBold','Bold','ExtraBold','Black']) {
      final b = await File('assets/fonts/Cairo-$n.ttf').readAsBytes();
      await (FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(b)))).load();
    }
    for (final f in Directory('assets/fonts').listSync().whereType<File>().where((f)=>f.path.split('/').last.startsWith('Tajawal-'))) {
      final b = await f.readAsBytes();
      await (FontLoader('Tajawal')..addFont(Future.value(ByteData.sublistView(b)))).load();
    }
    final icons = await File(Platform.environment['HOME']! + '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytes();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(emoji)))).load();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in ['xyz.luan/audioplayers.global','xyz.luan/audioplayers']) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
  });
  testWidgets('film intro', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
      home: const Directionality(textDirection: TextDirection.rtl, child: FilmCharadesGame()),
    )));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 2)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
    final data = await tester.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
    File('/downloads/intro_film.png').writeAsBytesSync(data!.buffer.asUint8List());
    expect(File('/downloads/intro_film.png').lengthSync(), greaterThan(10000));
  });
}
