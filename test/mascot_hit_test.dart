import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/floating_mascot.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/widgets/mascot_fx.dart';

/// فرفوش لازم ياخد اللمسة على جسمه بس. أي لمسة في الجزء الشفاف من طبقته لازم
/// توصل للزرار اللي تحته، والإيفكتات مش بتعترض اللمس خالص.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpLayer(WidgetTester tester, {required Widget child}) async {
    tester.view.physicalSize = const Size(320, 568); // أضيق شاشة
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: FloatingMascotLayer(bottomReserve: 82, child: child),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
  }

  testWidgets('a control under the transparent part of his box still fires',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    var presses = 0;
    await pumpLayer(
      tester,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFFFFFFFF))),
          // زر صغير جوه ركن صندوق فرفوش، بعيد عن جسمه
          Positioned(
            left: 12,
            top: 374,
            child: SizedBox(
              width: 26,
              height: 26,
              child: ElevatedButton(
                onPressed: () => presses++,
                style: ElevatedButton.styleFrom(padding: EdgeInsets.zero),
                child: const Text('x'),
              ),
            ),
          ),
        ],
      ),
    );

    final box = tester.getRect(find.byType(FloatingMascot));
    // ignore: avoid_print
    print('MASCOT BOX $box');

    await tester.tapAt(const Offset(25, 387)); // مركز الزر تحت الركن الشفاف
    await tester.pump(const Duration(milliseconds: 60));
    // ignore: avoid_print
    print('PRESSES after corner tap: $presses');
    expect(presses, 1);
  });

  testWidgets('the handle takes the tap, the app underneath does not',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    var presses = 0;
    await pumpLayer(
      tester,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFFFFFFFF))),
          Positioned(
            left: 12,
            top: 374,
            child: SizedBox(
              width: 26,
              height: 26,
              child: ElevatedButton(
                onPressed: () => presses++,
                style: ElevatedButton.styleFrom(padding: EdgeInsets.zero),
                child: const Text('x'),
              ),
            ),
          ),
        ],
      ),
    );
    final box = tester.getRect(find.byType(FloatingMascot));
    await tester.tapAt(box.center); // جسم فرفوش نفسه
    // الرد على اللمسة بيعمل timer قصير، فبنسيبه يخلص.
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(seconds: 2));
    // ignore: avoid_print
    print('PRESSES after body tap: $presses');
    expect(presses, 0, reason: 'اللمسة على جسمه مش المفروض توصل للزر');
  });

  testWidgets('navigation still works with him on screen', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    final nav = GlobalKey<NavigatorState>();
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        home: FloatingMascotLayer(
          bottomReserve: 82,
          child: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(body: Text('PACKS')),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('NAVIGATED ${find.text('PACKS').evaluate().isNotEmpty}');
    expect(find.text('PACKS'), findsOneWidget);
  });

  testWidgets('an effect never intercepts a tap', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    var presses = 0;
    await pumpLayer(
      tester,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFFFFFFFF))),
          Positioned(
            left: 12,
            top: 374,
            child: SizedBox(
              width: 26,
              height: 26,
              child: ElevatedButton(
                onPressed: () => presses++,
                style: ElevatedButton.styleFrom(padding: EdgeInsets.zero),
                child: const Text('x'),
              ),
            ),
          ),
        ],
      ),
    );
    fireMascotFx(MascotFx.confetti);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tapAt(const Offset(25, 387));
    await tester.pump(const Duration(milliseconds: 60));
    // ignore: avoid_print
    print('PRESSES during effect: $presses');
    expect(presses, 1);
  });
}
