import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/theme/flat_theme.dart';

/// معاينة أغلفة بالاستايل القديم (كارت ملوّن + رسمة كارتون + شريط اسم أبيض)
/// قبل ما يتعمّم على القائمة كلها.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    for (final n in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black',
    ]) {
      final b = await File('assets/fonts/Cairo-$n.ttf').readAsBytes();
      await (FontLoader(
        'Cairo',
      )..addFont(Future.value(ByteData.sublistView(b)))).load();
    }
    for (final f
        in Directory('assets/fonts').listSync().whereType<File>().where(
          (f) => f.path.split('/').last.startsWith('Tajawal-'),
        )) {
      final b = await f.readAsBytes();
      await (FontLoader(
        'Tajawal',
      )..addFont(Future.value(ByteData.sublistView(b)))).load();
    }
    final icons = await File(
      Platform.environment['HOME']! +
          '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(Future.value(ByteData.sublistView(icons)))).load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader(
      'Noto Color Emoji',
    )..addFont(Future.value(ByteData.sublistView(emoji)))).load();
  });

  Future<void> warm(WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            for (final w in [
              FontWeight.w400,
              FontWeight.w600,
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
  }

  Future<void> shoot(WidgetTester tester, String name, Widget tile) async {
    tester.view.physicalSize = const Size(360, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await warm(tester);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: key,
            child: Container(
              color: const Color(0xFFFBF3E6),
              padding: const EdgeInsets.all(14),
              child: tile,
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await tester.pump();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await tester.runAsync(() => boundary.toImage(pixelRatio: 3.0));
    final data = await tester.runAsync(
      () => img!.toByteData(format: ui.ImageByteFormat.png),
    );
    File(
      'test/goldens/preview_$name.png',
    ).writeAsBytesSync(data!.buffer.asUint8List());
  }

  /// نفس كود التايل القديم: كارت ملوّن + رسمة بتغطيه + شريط اسم أبيض تحت.
  Widget oldTile(String title, {String? art, required Color color}) {
    return Container(
      decoration: FlatDecor.tile(color, radius: 26),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (art != null)
            Positioned.fill(child: Image.asset(art, fit: BoxFit.cover)),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF22242E),
                  decoration: TextDecoration.none,
                  decorationColor: Colors.transparent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// نفس بديل اللعبة اللي ملهاش رسمة في الاستايل القديم: إيموجي كبير + الاسم.
  Widget iconTile(String title, IconData icon, Color color) {
    return Container(
      decoration: FlatDecor.tile(color, radius: 26),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Center(child: Icon(icon, size: 104, color: Colors.white)),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF22242E),
                  decoration: TextDecoration.none,
                  decorationColor: Colors.transparent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// كارت بالرسمة الكارتون الجديدة (ملف بره الأصول لحد ما تتوافق).
  Widget artTile(String title, {required String path, required Color color}) {
    return Container(
      decoration: FlatDecor.tile(color, radius: 26),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(child: Image.file(File(path), fit: BoxFit.cover)),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF22242E),
                  decoration: TextDecoration.none,
                  decorationColor: Colors.transparent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  final pastels = FlatColors.tilePastels;

  testWidgets('cartoon: ludo', (tester) async {
    await shoot(
      tester,
      'cartoon_ludo',
      artTile(
        'لودو الشلة',
        path: '/downloads/tile_ludo.png',
        color: pastels[3],
      ),
    );
  });

  testWidgets('cartoon: rhythm', (tester) async {
    await shoot(
      tester,
      'cartoon_rhythm',
      artTile(
        'تحدّي الإيقاع',
        path: '/downloads/tile_rhythm.png',
        color: pastels[0],
      ),
    );
  });

  testWidgets('cartoon: hockey', (tester) async {
    await shoot(
      tester,
      'cartoon_hockey',
      artTile(
        'هوكي الشلة',
        path: '/downloads/tile_hockey.png',
        color: pastels[2],
      ),
    );
  });

  testWidgets('restored: xo', (tester) async {
    await shoot(
      tester,
      'xo',
      oldTile('إكس أو', art: 'assets/tiles/xo.webp', color: pastels[1]),
    );
  });

  testWidgets('restored: seega', (tester) async {
    await shoot(
      tester,
      'seega',
      oldTile('السيجة', art: 'assets/tiles/seega.webp', color: pastels[3]),
    );
  });

  testWidgets('restored: goblet', (tester) async {
    await shoot(
      tester,
      'goblet',
      oldTile('جوبلت', art: 'assets/tiles/goblet.webp', color: pastels[2]),
    );
  });

  testWidgets('restored: questions', (tester) async {
    await shoot(
      tester,
      'questions',
      oldTile(
        'لعبة الأسئلة',
        art: 'assets/tiles/questions.webp',
        color: pastels[0],
      ),
    );
  });

  testWidgets('new: ludo', (tester) async {
    await shoot(
      tester,
      'ludo_new',
      iconTile('لودو الشلة', Icons.casino_rounded, pastels[4]),
    );
  });

  testWidgets('new: rhythm', (tester) async {
    await shoot(
      tester,
      'rhythm_new',
      iconTile('تحدّي الإيقاع', Icons.music_note_rounded, pastels[5]),
    );
  });
}
