// Generates simple code-drawn covers (flat gradient scene + emoji art) for
// arcade games without hand-made art. Run: flutter test tool/gen_covers_test.dart
// Output: assets/covers/<id>.png (512x512).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const items = <List<Object>>[
  ['stack_tower', 0xFFFF6B57, '🧱', '⬆️', '✨'],
  ['color_match', 0xFFFF5CD0, '🎨', '🔴', '🔵'],
  ['timing_bar', 0xFFFFC233, '⏱️', '🎯', '✨'],
  ['pattern_memory', 0xFF8B5CFF, '🧠', '🔁', '✨'],
  ['tap_race', 0xFFFF8A00, '👆', '⏱️', '🏆'],
  ['balloon_pop', 0xFF4DA6FF, '🎈', '💥', '✨'],
  ['fish_catch', 0xFF4DA6FF, '🐟', '🎣', '🌊'],
  ['crab_snap', 0xFFFF6B57, '🦀', '🔴', '✨'],
  ['snail_trail', 0xFF3DFFC0, '🐌', '🎨', '🌈'],
  ['cash_dash', 0xFFFFC233, '💰', '💵', '🪙'],
  ['true_false', 0xFF8B5CFF, '❓', '✅', '❌'],
  ['knife_throw', 0xFF00B8D4, '🎯', '💥', '⭐'],
  ['fuse_pass', 0xFFFF6B57, '💣', '🔥', '💨'],
  ['bone_bandits', 0xFFFFC233, '🦴', '💰', '✨'],
  ['keepy_kick', 0xFF3DFFC0, '⚽', '👟', '✨'],
  ['flip_runner', 0xFFFF8A00, '🏃', '🔁', '💨'],
  ['bomb_tennis', 0xFFFF6B57, '🧨', '🎾', '💥'],
  ['knockout_arena', 0xFF8B5CFF, '🥊', '💥', '🏆'],
  ['vanishing_floor', 0xFF4DA6FF, '🧱', '💨', '🌊'],
  ['snowball_fight', 0xFF00B8D4, '❄️', '💥', '✨'],
  ['twin_lanes', 0xFF8BC34A, '🛣️', '🚦', '💨'],
  ['lava_escape', 0xFFFF6B57, '🌋', '🔥', '🏃'],
  ['tank_fight', 0xFFFF6B57, '🚜', '💥', '🔥'],
  ['rebound', 0xFF4DA6FF, '🎾', '🔁', '✨'],
  ['swish_shot', 0xFFFF8A00, '🏀', '🥅', '✨'],
];

Widget cover(int c, String main, String a1, String a2) {
  final base = Color(c);
  Color shade(double t) => Color.lerp(base, Colors.black, t)!;
  Color tint(double t) => Color.lerp(base, Colors.white, t)!;
  TextStyle e(double s) => TextStyle(
    fontSize: s,
    fontFamily: 'Noto Color Emoji',
    shadows: const [Shadow(color: Color(0x55000000), blurRadius: 14, offset: Offset(0, 8))],
  );
  return SizedBox(
    width: 512,
    height: 512,
    child: Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [tint(0.55), base],
              ),
            ),
          ),
        ),
        Positioned(left: -90, top: -90, child: _circle(330, tint(0.75).withValues(alpha: 0.55))),
        Positioned(right: -120, top: 120, child: _circle(300, tint(0.35).withValues(alpha: 0.5))),
        Positioned(left: 40, top: 60, child: _circle(60, Colors.white.withValues(alpha: 0.5))),
        Positioned(
          left: 0, right: 0, bottom: 0, height: 120,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: shade(0.28),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(60)),
            ),
          ),
        ),
        Positioned(
          left: 0, right: 0, bottom: 0, height: 36,
          child: ColoredBox(color: shade(0.4)),
        ),
        Positioned(left: 0, right: 0, top: 120, child: Center(child: Text(main, style: e(250)))),
        Positioned(left: 36, top: 300, child: Transform.rotate(angle: -0.2, child: Text(a1, style: e(96)))),
        Positioned(right: 36, top: 60, child: Transform.rotate(angle: 0.2, child: Text(a2, style: e(88)))),
      ],
    ),
  );
}

Widget _circle(double d, Color c) =>
    Container(width: d, height: d, decoration: BoxDecoration(shape: BoxShape.circle, color: c));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('generate covers', (tester) async {
    tester.view.physicalSize = const Size(512, 512);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final eb = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
      await (FontLoader('Noto Color Emoji')..addFont(Future.value(ByteData.sublistView(eb)))).load();
    });
    final key = GlobalKey();
    for (final it in items) {
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: cover(it[1] as int, it[2] as String, it[3] as String, it[4] as String),
        ),
      ));
      await tester.pump();
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await tester.runAsync(() => b.toImage(pixelRatio: 1.0));
      final d = await tester.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
      File('assets/covers/${it[0]}.png').writeAsBytesSync(d!.buffer.asUint8List());
    }
  });
}
