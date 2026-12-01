import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Screenshot helpers for live tests. Loads Cairo, Material icons and the
/// monochrome Noto Emoji stand-in (registered as 'Noto Color Emoji').
final GlobalKey shotKey = GlobalKey();

Future<void> loadShotFonts() async {
  for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
    final b = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
    await (FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(b)))).load();
  }
  final icons = await File('${Platform.environment['HOME']}/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytes();
  await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
  final e = await File('test/fonts_NotoEmoji_mono.ttf').readAsBytes();
  await (FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(e)))).load();
}

Widget shotApp(Widget home) => MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo').copyWith(
          textTheme: ThemeData(fontFamily: 'Cairo')
              .textTheme
              .apply(fontFamilyFallback: const ['Noto Color Emoji'])),
      builder: (context, child) => DefaultTextStyle(
        style: DefaultTextStyle.of(context)
            .style
            .copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
        child: child!,
      ),
      home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(key: shotKey, child: home)),
    );

Future<void> capture(WidgetTester tester, String name) async {
  for (var i = 0; i < 6; i++) { await tester.pump(const Duration(milliseconds: 300)); }
  final b = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final img = await tester.runAsync(() => b.toImage(pixelRatio: 2.0));
  final data = await tester.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
  File('/downloads/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
}
