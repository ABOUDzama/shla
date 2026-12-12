import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// MOCKUP of the planned Android home-screen widgets (3 times of day side by
/// side). Drawn in Flutter at phone-widget proportions with placeholder data;
/// NOT a screenshot of a real phone. Output: test/goldens/widgets_mockup.png
const _gold = Color(0xFFFFD25C);
const _ink = Color(0xFF2B2140);

TextStyle _t(double s, {Color c = Colors.white, FontWeight w = FontWeight.w800}) =>
    TextStyle(fontFamily: 'Cairo', fontSize: s, fontWeight: w, color: c,
        fontFamilyFallback: const ['Noto Color Emoji'], height: 1.25);

Widget _scene(String img, {required Widget child, double radius = 22}) => ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(fit: StackFit.expand, children: [
        Image.asset(img, fit: BoxFit.cover, alignment: Alignment.centerRight),
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Colors.black.withValues(alpha: 0.52), Colors.transparent],
              stops: const [0, 0.78],
            ),
          ),
        ),
        child,
      ]),
    );

Widget _btn(String label, IconData icon) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(18)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: _ink),
        const SizedBox(width: 4),
        Text(label, style: _t(13, c: _ink, w: FontWeight.w900), textDirection: TextDirection.rtl),
      ]),
    );

Widget _chip(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: _t(11, w: FontWeight.w700), textDirection: TextDirection.rtl),
    );

/// Wide streak widget: time-of-day scene + character, streak, day progress.
Widget _streakWide(String img, String title, int done, int goal, int streak,
    {bool finished = false}) {
  return SizedBox(
    height: 150,
    child: _scene(img,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(children: [
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: _t(14), maxLines: 2, textDirection: TextDirection.rtl),
                  const SizedBox(height: 6),
                  _chip(finished
                      ? 'اليوم خلص ✅   🔥 $streak'
                      : 'اليوم $done/$goal جولات   🔥 $streak'),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                        value: done / goal,
                        minHeight: 6,
                        backgroundColor: Colors.white24,
                        valueColor: const AlwaysStoppedAnimation(_gold)),
                  ),
                  const Spacer(),
                  if (!finished) _btn('العب', Icons.play_arrow_rounded),
                ],
              ),
            ),
            const Expanded(flex: 4, child: SizedBox()),
          ]),
          ),
        )),
  );
}

Widget _square({required Widget child, Color? color, String? img}) => SizedBox(
      width: 158,
      height: 158,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(fit: StackFit.expand, children: [
          if (img != null) Image.asset(img, fit: BoxFit.cover),
          if (color != null) Container(color: color),
          child,
        ]),
      ),
    );

Widget _playNow() => _square(
      img: 'assets/covers/air_hockey.webp',
      child: Stack(children: [
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black.withValues(alpha: 0.7)],
              stops: const [0.4, 1],
            ),
          ),
        ),
        Positioned(
          top: 8, right: 10,
          child: Text('العب دلوقتي ✨', style: _t(11, w: FontWeight.w900)),
        ),
        Positioned(
          left: 10, right: 10, bottom: 8,
          child: Row(children: [
            Container(
              width: 34, height: 34,
              decoration: const BoxDecoration(color: _gold, shape: BoxShape.circle),
              child: const Icon(Icons.play_arrow_rounded, color: _ink, size: 22),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text('هوكي الشلة', style: _t(14), textDirection: TextDirection.rtl),
            ),
          ]),
        ),
      ]),
    );

Widget _board() {
  Widget row(String medal, String avatar, String name, int pts) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text('$pts', style: _t(13, c: _gold, w: FontWeight.w900)),
          const Spacer(),
          Text(name, style: _t(12), textDirection: TextDirection.rtl),
          const SizedBox(width: 6),
          CircleAvatar(radius: 13, backgroundImage: AssetImage(avatar)),
          const SizedBox(width: 4),
          Text(medal, style: _t(14)),
        ]),
      );
  return _square(
    color: const Color(0xFF2A2760),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('لوحة الشلة 🏆', style: _t(13, w: FontWeight.w900), textDirection: TextDirection.rtl),
        const SizedBox(height: 4),
        row('🥇', 'assets/avatars/card_blue.webp', 'أحمد', 14),
        row('🥈', 'assets/avatars/card_hijab.webp', 'سلمى', 11),
        row('🥉', 'assets/avatars/card_glasses.webp', 'عمر', 9),
      ]),
    ),
  );
}

Widget _cup() => _square(
      color: const Color(0xFF1E3A6B),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('كأس الشلة 🏆', style: _t(13, w: FontWeight.w900), textDirection: TextDirection.rtl),
          Text('جولة 3 من 5', style: _t(11, c: Colors.white70, w: FontWeight.w700), textDirection: TextDirection.rtl),
          const SizedBox(height: 6),
          Row(children: [
            Text('2', style: _t(18, c: _gold, w: FontWeight.w900)),
            const Spacer(),
            Text('أحمد متصدر', style: _t(12), textDirection: TextDirection.rtl),
          ]),
          Row(children: [
            Text('1', style: _t(16, c: Colors.white70, w: FontWeight.w900)),
            const Spacer(),
            Text('سلمى', style: _t(12, c: Colors.white70), textDirection: TextDirection.rtl),
          ]),
          const Spacer(),
          Align(alignment: Alignment.centerLeft, child: _btn('كمّل', Icons.play_arrow_rounded)),
        ]),
      ),
    );

/// Fifth widget (the user's pick): نرد الشلة. One tap rolls the dice and
/// opens a random game — for the "مش عارفين نلعب إيه" moments.
Widget _randomDice() => _square(
      color: const Color(0xFF5B2A86),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('نرد الشلة 🎲', style: _t(13, w: FontWeight.w900), textDirection: TextDirection.rtl),
          Text('مش عارفين تلعبوا إيه؟', style: _t(10, c: Colors.white70, w: FontWeight.w700), textDirection: TextDirection.rtl),
          const Spacer(),
          Center(
            child: Container(
              width: 46, height: 46,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Stack(children: [
                for (final p in const [[8.0, 8.0], [30.0, 8.0], [19.0, 19.0], [8.0, 30.0], [30.0, 30.0]])
                  Positioned(
                    left: p[0], top: p[1],
                    child: Container(
                      width: 8, height: 8,
                      decoration: const BoxDecoration(color: Color(0xFF5B2A86), shape: BoxShape.circle),
                    ),
                  ),
              ]),
            ),
          ),
          const Spacer(),
          Align(alignment: Alignment.centerLeft, child: _btn('جرّب حظك', Icons.casino_rounded)),
        ]),
      ),
    );

Widget _icon() => Container(
      width: 58, height: 58,
      decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(16)),
    );

Widget _panel(String time, List<Color> wall, Widget wide, Widget square,
        {Widget? square2}) => Container(
      width: 380,
      height: 640,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: wall),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text(time, style: _t(13, w: FontWeight.w700)),
          const Spacer(),
          const Icon(Icons.signal_cellular_alt, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          const Icon(Icons.battery_full, size: 14, color: Colors.white),
        ]),
        const SizedBox(height: 28),
        wide,
        const SizedBox(height: 16),
        if (square2 != null)
          Row(children: [square, const SizedBox(width: 10), square2])
        else
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Column(children: [
              Row(children: [_icon(), const SizedBox(width: 10), _icon()]),
              const SizedBox(height: 12),
              Row(children: [_icon(), const SizedBox(width: 10), _icon()]),
            ]),
            const Spacer(),
            square,
          ]),
      ]),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      final l = FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)));
      await l.load();
    }
    final e = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    final l = FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(e)));
    await l.load();
    final mi = await File('${Platform.environment['HOME']}/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytes();
    final il = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(mi)));
    await il.load();
  });

  testWidgets('render widgets mockup (3 times of day)', (tester) async {
    tester.view.physicalSize = const Size(1180, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: const Color(0xFF111111),
          body: RepaintBoundary(
            key: key,
            child: Container(
              color: const Color(0xFF111111),
              padding: const EdgeInsets.all(10),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                _panel('08:10', const [Color(0xFF5FA8E8), Color(0xFF2E5C9A)],
                    _streakWide('assets/widgets/morning.jpg', 'صباح الفل! ابدأ يومك بجولة', 0, 3, 6),
                    _playNow()),
                _panel('20:45', const [Color(0xFF4A3A8C), Color(0xFF1C1F4F)],
                    _streakWide('assets/widgets/evening.jpg', 'السلسلة هتقع! جولة واحدة تنقذها', 0, 3, 6),
                    _board()),
                _panel('23:30', const [Color(0xFF1B2A55), Color(0xFF0A1030)],
                    _streakWide('assets/widgets/night.jpg', 'تصبح على خير.. بكرة نكمّل', 3, 3, 7, finished: true),
                    _cup(), square2: _randomDice()),
              ]),
            ),
          ),
        ),
      ),
    ));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 600)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 600)));
    await tester.pump(const Duration(milliseconds: 100));
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1.5));
    final data = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
    File('test/goldens/widgets_mockup.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}
