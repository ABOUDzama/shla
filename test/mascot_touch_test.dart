import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/drifting_mascot.dart';
import 'package:shella/mascot/mascot_touch.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

/// The mascot is now touchable, and the home page must keep behaving: a drag
/// that starts on him still scrolls, a tap on the transparent corner of his
/// square still reaches the card underneath, a long press really holds him, and
/// releasing returns him without a jump.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    AudioService.mutedForTests = true;
  });

  Widget host(Widget child) => MaterialApp(
    home: Directionality(textDirection: TextDirection.rtl, child: child),
  );

  testWidgets('a drag that starts on the mascot still scrolls the page',
      (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      host(
        DriftingMascotLayer(
          fixedPos: const Offset(140, 300),
          child: ListView(
            children: [
              for (var i = 0; i < 30; i++)
                SizedBox(height: 80, child: Text('صف $i')),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final scrollable = find.byType(Scrollable).first;
    final before = tester.state<ScrollableState>(scrollable).position.pixels;
    // سحب رأسي يبدأ على الطير نفسه.
    final g = await tester.startGesture(const Offset(180, 340));
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(0, -18));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pump(const Duration(milliseconds: 400));
    final after = tester.state<ScrollableState>(scrollable).position.pixels;
    expect(after, greaterThan(before),
        reason: 'الصفحة لازم تتسكرول حتى لو السحب بدأ على الطير');
  });

  testWidgets('the transparent corner of the mascot square does not eat taps',
      (tester) async {
    var cardTaps = 0;
    await tester.pumpWidget(
      host(
        Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => cardTaps++,
                child: Container(color: const Color(0xFFEEEEEE)),
              ),
            ),
            Positioned(
              left: 120,
              top: 260,
              child: MascotTouch(
                size: 88,
                child: Container(width: 88, height: 88, color: Colors.blue),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    // ركن المربع (خارج بيضاوي الجسم) فوق نص الكارت.
    await tester.tapAt(const Offset(124, 264));
    await tester.pump(const Duration(milliseconds: 100));
    expect(cardTaps, 1, reason: 'الدوسة على الركن الشفاف لازم توصل للكارت');
  });

  testWidgets('a long press holds him, and release returns him smoothly',
      (tester) async {
    final key = GlobalKey<MascotTouchState>();
    await tester.pumpWidget(
      host(
        Center(
          child: MascotTouch(
            key: key,
            size: 88,
            child: Container(width: 88, height: 88, color: Colors.blue),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final center = tester.getCenter(find.byType(MascotTouch));
    final gesture = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 600)); // long press
    expect(key.currentState!.isHeld, isTrue);
    await gesture.moveBy(const Offset(0, 60));
    await tester.pump(const Duration(milliseconds: 60));
    expect(key.currentState!.isHeld, isTrue,
        reason: 'المسكة ما تتفلتش في النص');
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 700));
    expect(key.currentState!.isHeld, isFalse);
  });
}
