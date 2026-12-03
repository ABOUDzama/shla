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
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emoji))))
        .load();
  });

  const six = <ShlaNavDestination>[
    ShlaNavDestination(
        index: 0, label: 'الألعاب', emoji: '🎮', color: Color(0xFFFF8A5C)),
    ShlaNavDestination(
        index: 5, label: 'أونلاين', emoji: '🌐', color: Color(0xFF4D8DFF)),
    ShlaNavDestination(
        index: 1, label: 'شلتي', emoji: '👥', color: Color(0xFF35C99E)),
    ShlaNavDestination(
        index: 2, label: '1234', emoji: '⚡', color: Color(0xFFFFC233)),
    ShlaNavDestination(
        index: 4, label: 'الكأس', emoji: '🏆', color: Color(0xFFFF6FA5)),
    ShlaNavDestination(
        index: 3, label: 'الترتيب', emoji: '🥇', color: Color(0xFF8B7CFF)),
  ];

  const seven = <ShlaNavDestination>[
    ...six,
    ShlaNavDestination(
        index: 6, label: 'بلوتوث', emoji: '📶', color: Color(0xFF2BB3C0)),
  ];

  Future<void> shoot(
    WidgetTester tester,
    List<ShlaNavDestination> destinations,
    String path,
  ) async {
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
        data: const MediaQueryData(
          size: Size(412, 900),
          viewPadding: EdgeInsets.only(bottom: 34),
        ),
        child: RepaintBoundary(
          key: boundaryKey,
          child: Container(
            width: 412,
            height: 900,
            color: FlatColors.bg,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ShlaBottomNav(
                destinations: destinations,
                current: destinations[0].index,
                onSelect: (_) {},
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() async {
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    debugPrint('SHOT $path');
  }

  testWidgets('footer six', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    await shoot(tester, six, '/downloads/footer_six.png');
  });

  testWidgets('footer seven', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    await shoot(tester, seven, '/downloads/footer_seven.png');
  });
}
