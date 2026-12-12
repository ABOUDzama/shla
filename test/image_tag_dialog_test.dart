import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/data/user_packs.dart';
import 'package:shella/screens/image_tag_dialog.dart';
import 'package:shella/screens/packs_screen.dart';
import 'package:shella/services/settings_service.dart';

/// The add-pack flow for image games asks for a label per image, so a user's
/// photos are not all counted as "real".

class _FakePathProvider extends PathProviderPlatform {
  final String root;
  _FakePathProvider(this.root);
  @override
  Future<String?> getApplicationDocumentsPath() async => root;
  @override
  Future<String?> getTemporaryPath() async => root;
}

class _FakePicker extends ImagePickerPlatform {
  final List<String> paths;
  _FakePicker(this.paths);
  @override
  Future<List<XFile>> getMultiImageWithOptions({MultiImagePickerOptions? options}) async =>
      paths.map((p) => XFile(p)).toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('shla_tag_');
    File('test/fixtures/pick_a.png').copySync('${tmp.path}/one.png');
    File('test/fixtures/pick_b.png').copySync('${tmp.path}/two.png');
    ImagePickerPlatform.instance =
        _FakePicker(['${tmp.path}/one.png', '${tmp.path}/two.png']);
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Cairo-$name.ttf').readAsBytes();
      final loader = FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    final icons = await File(
      Platform.environment['HOME']! +
          '/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytes();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['none'],
    );
  });

  testWidgets('each picked image gets its own real/AI label', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await UserPacks.clear();

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const PacksScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('باك من عندك'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.textContaining('حقيقي ولا خدعة').last);
    await tester.pump(const Duration(milliseconds: 300));

    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.first, 'صور الشلة');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('احفظ'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    // the label step shows both picked images, both real by default
    expect(find.text('الصور دي حقيقية ولا مولّدة؟'), findsOneWidget);
    expect(find.text('2 حقيقي / 0 AI'), findsOneWidget);
    // ignore: avoid_print
    print('TAGDIALOG opened with ${find.textContaining('صورة ').evaluate().length} rows');

    // mark only the second image as AI
    await tester.tap(find.text('AI').last);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('1 حقيقي / 1 AI'), findsOneWidget);

    await tester.tap(find.text('احفظ الباك'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
    }
    // ignore: avoid_print
    print('AFTER SAVE dialogs=${find.byType(ImageTagDialog).evaluate().length} '
        'packs=${UserPacks.packs.length} '
        'snack=${find.byType(SnackBar).evaluate().length}');

    expect(UserPacks.packs.length, 1);
    final pack = UserPacks.packs.first;
    final flags = pack.items.map((e) => e['isReal']).toList();
    // ignore: avoid_print
    print('SAVED pack=${pack.name} game=${pack.gameId} isReal=$flags');
    expect(flags, [true, false]);
    expect(pack.items[1]['isAI'], isTrue);

    // cancel leaves nothing behind
    await UserPacks.clear();
  });
}
