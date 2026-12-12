import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/mascot_controller.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/services/settings_service.dart';

/// Proves the two triggers wired this round actually fire from the home
/// screen: the idle nudge and the return after an absence.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    MascotController.instance.reset();
  });

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: const HomeScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('idle nudge fires after 25s untouched', (tester) async {
    await pumpHome(tester);
    MascotController.instance.toIdle();
    await tester.pump(const Duration(seconds: 24));
    expect(MascotController.instance.trigger, isNot('idle_nudge'));
    // step just past the 25s mark so the nudge is read before its hold expires
    await tester.pump(const Duration(seconds: 2));
    expect(MascotController.instance.trigger, 'idle_nudge');
    expect(MascotController.instance.state, MascotState.thinking);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    // a late system-fonts-changed message can schedule one more frame after
    // the tree is gone; drain it so teardown sees no transient callback
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump();
    MascotController.instance.reset();
  });

  testWidgets('a touch resets the idle nudge timer', (tester) async {
    await pumpHome(tester);
    MascotController.instance.toIdle();
    await tester.pump(const Duration(seconds: 20));
    await tester.tapAt(const Offset(180, 300));
    await tester.pump(const Duration(seconds: 20));
    expect(MascotController.instance.trigger, isNot('idle_nudge'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    // a late system-fonts-changed message can schedule one more frame after
    // the tree is gone; drain it so teardown sees no transient callback
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump();
    MascotController.instance.reset();
  });

  testWidgets('return after a long absence', (tester) async {
    final old = DateTime.now().subtract(const Duration(minutes: 40));
    SharedPreferences.setMockInitialValues({
      'farfoush_last_seen': old.millisecondsSinceEpoch,
    });
    await pumpHome(tester);
    MascotController.instance.toIdle();
    // coming back from a 40 minute absence: no pause event here, the stored
    // stamp is what the resume handler reads
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(MascotController.instance.trigger, 'back_after_absence');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    // a late system-fonts-changed message can schedule one more frame after
    // the tree is gone; drain it so teardown sees no transient callback
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump();
    MascotController.instance.reset();
  });
}
