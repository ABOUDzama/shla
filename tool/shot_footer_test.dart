import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:shella/theme/flat_theme.dart';
import 'package:shella/widgets/bottom_nav.dart';

/// Renders the bottom navigation alone, at phone width, with six destinations
/// (today) and seven (with the Bluetooth section), so the bar's fit can be
/// inspected without the rest of the home screen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    for (final name in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black'
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')
            ..addFont(Future.value(ByteData.sublistView(bytes))))
          .load();
    }
    final icons = await File(Platform.environment['HOME']! +
            '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes();
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons))))
        .load();
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emoji))))
        .load();
  });

  const six = <ShlaNavDestination>[
    ShlaNavDestination(
        index: 0, label: 'الألعاب', icon: Icons.sports_esports_rounded),
    ShlaNavDestination(
        index: 5, label: 'أونلاين', icon: Icons.public_rounded),
    ShlaNavDestination(
        index: 1, label: 'شلتي', icon: Icons.groups_rounded),
    ShlaNavDestination(
        index: 2, label: '1234', icon: Icons.smartphone_rounded),
    ShlaNavDestination(
        index: 4, label: 'الكأس', icon: Icons.emoji_events_rounded),
    ShlaNavDestination(
        index: 3, label: 'الترتيب', icon: Icons.leaderboard_rounded),
  ];

  const seven = <ShlaNavDestination>[
    ...six,
    ShlaNavDestination(
        index: 6, label: 'بلوتوث', icon: Icons.bluetooth_rounded),
  ];

  testWidgets('footer light and dark', (tester) async {
    tester.view.physicalSize = const Size(824, 400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    Widget bar(bool dark, int cur) => ShlaBottomNav(
        destinations: seven, current: cur, onSelect: (_) {}, dark: dark);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
        data: const MediaQueryData(
            size: Size(412, 200), viewPadding: EdgeInsets.only(bottom: 20)),
        child: RepaintBoundary(
          key: boundaryKey,
          child: Container(
            width: 412,
            height: 200,
            color: FlatColors.bg,
            child: Column(children: [
              const Spacer(),
              bar(false, 0),
              const SizedBox(height: 12),
              Container(color: const Color(0xFF120F1C), child: bar(true, 6)),
            ]),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() async {
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/footer_new.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    debugPrint('SHOT footer');
  });
}
