import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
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
    // من غير الجلب الأونلاين: تحميل الخطوط وقت التشغيل بيسيب مؤقت نظامي
    // بيفضل شغال بعد ما الشجرة تتقفل.
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    AudioService.mutedForTests = true;
  });

  _solverTests();

  testWidgets('the mascot never covers a registered text area', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // صفحة بسيطة من غير خطوط: مستطيلين مسجّلين كـ«نص»، والطير لازم يلف
    // حواليهم. من غير نصوص مفيش تحميل خطوط، فالاختبار مابيسيبش مؤقتات.
    MascotPerches.avoid.value = const <Rect>[
      Rect.fromLTRB(20, 100, 370, 360),
      Rect.fromLTRB(20, 380, 370, 500),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Builder(
            builder: (context) => DriftingMascotLayer(
              bottomReserve: 84,
              child: Container(color: const Color(0xFFF6EFE2)),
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
      tester.takeException();
      final r = MascotPerches.lastPlaced.value;
      if (r == null) continue;
      samples++;
      for (final a in MascotPerches.avoid.value) {
        if (a.overlaps(r)) {
          clashes++;
          if (offenders.length < 3) {
            offenders.add('mascot $r overlaps text $a');
          }
          break;
        }
      }
    }
    // ignore: avoid_print
    print('MASCOT samples=$samples clashes=$clashes');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    expect(samples, greaterThan(20));
    expect(clashes, 0, reason: offenders.join(' | '));
  });

}

/// نفس منطق الحل بشكل حتمي: مستطيلات نص مصطنعة، ومكان مطلوب فوقها بالظبط.
void _solverTests() {
  test('the placement solver always finds a spot clear of text', () {
    final rects = <Rect>[
      const Rect.fromLTRB(20, 100, 370, 362),
      const Rect.fromLTRB(20, 378, 370, 496),
      const Rect.fromLTRB(20, 508, 370, 570),
      const Rect.fromLTRB(20, 774, 370, 822),
    ];
    const size = Size(88, 88);
    var solved = 0;
    for (var y = 100.0; y < 800; y += 20) {
      for (var x = 10.0; x < 300; x += 40) {
        final p = MascotPerches.nudgeClearIn(
          rects,
          Offset(x, y),
          size,
          minY: 112,
          maxY: 740,
          maxX: 390,
        );
        if (p == null) continue;
        solved++;
        expect(
          MascotPerches.clashesIn(rects, p, size),
          isFalse,
          reason: 'حل عند $p بيقطع نص',
        );
      }
    }
    expect(solved, greaterThan(100));
  });
}
