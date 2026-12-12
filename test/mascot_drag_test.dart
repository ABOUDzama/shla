import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/floating_mascot.dart';
import 'package:shella/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('drag pins the mascot and the position is saved', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: FloatingMascotLayer(
          bottomReserve: 82,
          child: SizedBox.expand(child: ColoredBox(color: Color(0xFFFFFFFF))),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final before = tester.getRect(find.byType(FloatingMascot));
    // drag it up and to the right
    await tester.drag(find.byType(FloatingMascot), const Offset(120, -260));
    await tester.pump(const Duration(milliseconds: 100));
    final after = tester.getRect(find.byType(FloatingMascot));

    // ignore: avoid_print
    print('BEFORE $before');
    // ignore: avoid_print
    print('AFTER  $after');
    // ignore: avoid_print
    print('SAVED  x=${SettingsService.mascotPosX} y=${SettingsService.mascotPosY}');

    expect(after.left, greaterThan(before.left + 50));
    expect(after.top, lessThan(before.top - 100));
    expect(SettingsService.mascotPosX, isNotNull);
    expect(SettingsService.mascotPosY, isNotNull);
    expect(after.left, greaterThanOrEqualTo(0));
    expect(after.top, greaterThanOrEqualTo(0));
  });

  testWidgets('a saved position is restored on the next launch', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'mascot_pos_x': 0.5,
      'mascot_pos_y': 0.25,
    });
    await SettingsService.init();
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: FloatingMascotLayer(
          bottomReserve: 82,
          child: SizedBox.expand(child: ColoredBox(color: Color(0xFFFFFFFF))),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final r = tester.getRect(find.byType(FloatingMascot));
    // ignore: avoid_print
    print('RESTORED $r');
    // x=0.5 of (360-76.7-12) + 6 = 141.6
    // y=0.25 of (720-82-100*1.14-12) + 6 = 134.0  (١.١٤ = مساحة الريش تحت جسمه)
    expect(r.left, closeTo(141.6, 1.5));
    expect(r.top, closeTo(134.0, 1.5));
  });
}
