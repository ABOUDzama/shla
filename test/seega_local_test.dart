import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/games/offline/seega_game.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/resume_service.dart';
import 'package:shella/services/settings_service.dart';

/// السيجة في اللعب المحلي: توزيع، تحريك، فوز، وإعادة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => AudioService.mutedForTests = true);
  tearDown(() => AudioService.mutedForTests = false);

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    for (final name in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black',
    ]) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      final loader = FontLoader('Cairo')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    final emoji = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader(
      'Noto Color Emoji',
    )..addFont(Future.value(ByteData.sublistView(emoji)))).load();
    final icons = await File(
      '${Platform.environment['HOME']}/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(Future.value(ByteData.sublistView(icons)))).load();
  });

  Future<void> pump(WidgetTester t) async {
    t.view.physicalSize = const Size(412, 900);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    await t.pumpWidget(
      const MaterialApp(debugShowCheckedModeBanner: false, home: SeegaGame()),
    );
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await t.pump(const Duration(milliseconds: 300));
  }

  /// سيب أنيميشن flutter_animate يخلص واقفل الشجرة، وإلا التست بيقع
  /// بـ pending timers.
  Future<void> end(WidgetTester t) async {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 1));
    await t.pump(const Duration(milliseconds: 1));
  }

  Future<void> tapCell(WidgetTester t, int i) async {
    await t.tap(find.byKey(ValueKey('seega_cell_$i')));
    await t.pump(const Duration(milliseconds: 60));
  }

  testWidgets('توزيع ٣ لكل لاعب، وبعدها مرحلة التحريك', (t) async {
    await pump(t);
    await t.tap(find.text('ابدأ اللعبة'));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('مرحلة التوزيع'), findsOneWidget);

    // ٣ لكل واحد من غير أي خط فايز
    for (final i in <int>[0, 3, 1, 4, 6, 8]) {
      await tapCell(t, i);
    }
    expect(find.text('مرحلة التحريك'), findsOneWidget);
    await end(t);
  });

  testWidgets('التحريك بيغيّر مكان الحجر فعلًا', (t) async {
    await pump(t);
    await t.tap(find.text('ابدأ اللعبة'));
    await t.pump(const Duration(milliseconds: 200));
    for (final i in <int>[0, 3, 1, 4, 6, 8]) {
      await tapCell(t, i);
    }
    expect(find.text('مرحلة التحريك'), findsOneWidget);

    await tapCell(t, 6); // اختيار حجر الأحمر
    await tapCell(t, 7); // نقله لمربع فاضي جنبه
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );

    final saved = await ResumeService.instance.loadGame('السيجة');
    expect(saved, isNotNull);
    final board = (saved!['b'] as List).cast<int>();
    expect(board[6], 0, reason: 'الحجر ساب المربع القديم');
    expect(board[7], 1, reason: 'الحجر وصل المربع الجديد');
    await end(t);
  });

  testWidgets('ثلاثة على خط واحد = فوز وإعادة التحدي', (t) async {
    await pump(t);
    await t.tap(find.text('ابدأ اللعبة'));
    await t.pump(const Duration(milliseconds: 200));
    // الأحمر ٠ ١ ٢ والأزرق ٣ ٤
    for (final i in <int>[0, 3, 1, 4, 2]) {
      await tapCell(t, i);
    }
    expect(find.textContaining('المنتصر'), findsOneWidget);
    expect(find.text('إعادة التحدي'), findsOneWidget);

    await t.tap(find.text('إعادة التحدي'));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('مرحلة التوزيع'), findsOneWidget);
    expect(find.textContaining('المنتصر'), findsNothing);
    await end(t);
  });
}
