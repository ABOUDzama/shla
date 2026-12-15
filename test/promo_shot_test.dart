import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/drifting_mascot.dart';
import 'package:shella/mascot/farfoush_rig.dart';
import 'package:shella/mascot/floating_mascot.dart';
import 'package:shella/screens/arcade_section_screen.dart';
import 'package:shella/screens/home_screen.dart';
import 'package:shella/screens/pet_house_screen.dart';
import 'package:shella/services/audio_service.dart';
import 'package:shella/services/pet_house_service.dart';
import 'package:shella/services/game_registry.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/widgets/game_intro_widget.dart';

/// لقطات حقيقية من التطبيق لبرومو الشلة: ٣٦٠×٦٤٠ ×٣ = ١٠٨٠×١٩٢٠ (٩:١٦).
/// كل لقطة بتطلع بالكابشن العربي محروق عليها، والكابشن جاي من بيانات اللعبة
/// الحقيقية في الريجستري — مفيش أرقام ولا ادعاءات مكتوبة بإيدي.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final outDir = Directory('${Directory.systemTemp.path}/shla_promo');

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    AudioService.mutedForTests = true;
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      await (FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    for (final f in ['Tajawal-Bold.ttf', 'Tajawal-ExtraBold.ttf']) {
      final tb = await File('assets/fonts/$f').readAsBytes();
      await (FontLoader('Tajawal')..addFont(Future.value(ByteData.sublistView(tb)))).load();
    }
    final icons = await File(Platform.environment['HOME']! +
            '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
    final emojiBytes = await File('test/fonts_NotoColorEmoji.ttf').readAsBytes();
    await (FontLoader('Noto Color Emoji')
          ..addFont(Future.value(ByteData.sublistView(emojiBytes))))
        .load();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
      'plugins.flutter.io/share',
      'flutter.baseflow.com/permissions/methods',
      'com.llbhandit.record/messages',
      'com.llfbandit.record/messages',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  tearDownAll(() => AudioService.mutedForTests = false);

  /// كابشن عربي قصير محروق على اللقطة، فوق شريط سفلي داكن.
  Widget caption(String text, {bool big = false}) => Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 78),
          child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 26),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0x00000000), Color(0xE6100C1E)],
            ),
          ),
          child: Text(
            text,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: big ? 30 : 21,
              height: 1.25,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              shadows: const <Shadow>[Shadow(blurRadius: 12, color: Color(0x99000000))],
            ),
          ),
          ),
        ),
      );

  Widget topPill(String text) => Align(
        alignment: Alignment.topCenter,
        child: Container(
          margin: const EdgeInsets.only(top: 54),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xD91A1330),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            text,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      );

  Future<void> shot(WidgetTester tester, String name, Widget screen, String cap,
      {bool big = false, int rounds = 10, bool pill = false}) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamilyFallback: const ['Noto Color Emoji']),
        navigatorObservers: <NavigatorObserver>[FloatingMascotRouteObserver()],
        home: RepaintBoundary(
          key: boundaryKey,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[screen, pill ? topPill(cap) : caption(cap, big: big)],
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < rounds; i++) {
      await tester.pump(const Duration(milliseconds: 180));
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
    for (var i = 0; i < rounds; i++) {
      await tester.pump(const Duration(milliseconds: 180));
    }
    tester.takeException();
    final b = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final layer = b.debugLayer! as OffsetLayer;
    final image = await tester.runAsync(() => layer.toImage(b.paintBounds, pixelRatio: 3.0));
    final data = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
    File('${outDir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('PROMO $name');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('promo stills', (tester) async {
    FarfoushRig.skin = '';
    floatingMascotTabAllowed.value = true;
    floatingMascotRouteDepth.value = 1;

    await shot(
      tester,
      '00_title',
      const HomeScreen(),
      'شِلَّة — ألعاب جماعية على نفس الموبايل',
      big: true,
      rounds: 14,
    );

    await shot(
      tester,
      '01_home',
      Builder(
        builder: (context) => DriftingMascotLayer(
          bottomReserve: 84,
          bandHeight: kFloatingMascotBand,
          child: const HomeScreen(),
        ),
      ),
      'كل ألعاب الشلة في مكان واحد',
      rounds: 14,
    );

    await shot(tester, '02_arcade', const ArcadeSectionScreen(embedded: true),
        'سكشن أركيد سريع');

    // ٨ ألعاب من الريجستري نفسه: الاسم والوصف الحقيقيين.
    final wanted = <String>[
      'كود نيمز',
      'مافيا',
      'ارسم وخمّن',
      'خمّنها',
      'تحدي خمس ثواني',
      'إيموجي إيه؟',
      'حجر ورقة مقص',
      'خمّن الرقم',
    ];
    var i = 3;
    for (final title in wanted) {
      final g = GameRegistry.games.firstWhere((e) => e.title == title);
      await shot(
        tester,
        '${i.toString().padLeft(2, '0')}_game_$i',
        GameIntroWidget(
          title: g.title,
          description: g.description,
          icon: '',
          onStart: () {},
        ),
        g.title,
        rounds: 8,
        pill: true,
      );
      i++;
    }

    FarfoushRig.skin = '';
    await shot(
      tester,
      '20_pet',
      const PetHouseScreen(initialRoom: PetRoom.living, initialReaction: 'tickle'),
      'فرافوش معاك في كل لعبة',
      rounds: 10,
    );

  });

  testWidgets('promo still: penguin skin', (tester) async {
    floatingMascotTabAllowed.value = true;
    floatingMascotRouteDepth.value = 1;
    FarfoushRig.skin = 'penguin';
    await shot(
      tester,
      '21_pet_penguin',
      const PetHouseScreen(initialRoom: PetRoom.living, initialReaction: 'laugh'),
      'وغيّر شكله زي ما تحب',
      rounds: 12,
    );
    FarfoushRig.skin = '';
  });
}
