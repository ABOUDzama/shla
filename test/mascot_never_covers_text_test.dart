import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/drifting_mascot.dart';
import 'package:shella/mascot/mascot_perches.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/settings_service.dart';

/// فرفوش ممنوع يقف على نص.
///
/// الشاشة الرئيسية بتسجّل مستطيلات النصوص (الهيدر، كارت «مش عارفين»، صف
/// الباكات، عنوان القسم، وأسماء الألعاب)، والطبقة بتسجّل مكانها الحقيقي كل
/// فريم في MascotPerches.lastPlaced. الاختبار بيلف وقت كافي عشان الطير يطير
/// ويهبط كذا مرة، وبيتحقق إن ولا لحظة قطع فيها نص.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    AudioService.mutedForTests = true;
  });

  testWidgets('the mascot never covers a registered text area', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Builder(
            builder: (context) => DriftingMascotLayer(
              bottomReserve: 66 + 18 + MediaQuery.of(context).viewPadding.bottom,
              child: const HomeScreen(),
            ),
          ),
        ),
      ),
    );

    var samples = 0;
    var clashes = 0;
    final offenders = <String>[];
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      final r = MascotPerches.lastPlaced.value;
      if (i < 3) {
        // ignore: avoid_print
        print('SAMPLE $i rects=${MascotPerches.avoid.value}');
      }
      if (r == null) continue;
      samples++;
      for (final a in MascotPerches.avoid.value) {
        if (a.overlaps(r)) {
          clashes++;
          if (offenders.length < 3) {
            offenders.add('mascot $r overlaps text $a');
            // ignore: avoid_print
            print('CLASH mascot=$r text=$a');
          }
          break;
        }
      }
    }
    // ignore: avoid_print
    print('MASCOT samples=$samples avoid=${MascotPerches.avoid.value.length} '
        'clashes=$clashes');
    // إسقاط الشجرة وتفريغ مؤقتات الخطوط قبل نهاية الاختبار.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    tester.takeException();
    expect(MascotPerches.avoid.value, isNotEmpty);
    expect(samples, greaterThan(20));
    expect(clashes, 0, reason: offenders.join(' | '));
  });
}
