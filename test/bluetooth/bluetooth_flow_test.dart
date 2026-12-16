import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/bluetooth/bt_permissions.dart';
import 'package:shella/bluetooth/fake_transport.dart';
import 'package:shella/screens/bluetooth_screen.dart';
import 'package:shella/services/settings_service.dart';

class FakePlatform implements BtPlatform {
  int sdk;
  bool grant;
  bool permanent;
  bool btOn;
  int requests = 0;
  List<Permission> lastAsked = [];
  bool settingsOpened = false;
  bool throwOnSdk = false;
  FakePlatform({
    this.sdk = 34,
    this.grant = true,
    this.permanent = false,
    this.btOn = true,
  });
  @override
  Future<int> sdkInt() async {
    if (throwOnSdk) throw StateError('no plugin');
    return sdk;
  }

  @override
  Future<bool> request(List<Permission> p) async {
    requests++;
    lastAsked = p;
    return grant;
  }

  @override
  Future<bool> anyPermanentlyDenied(List<Permission> p) async => permanent;
  @override
  Future<bool> bluetoothOn() async => btOn;
  @override
  Future<void> openAppSettings() async => settingsOpened = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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
    final emojiBytes = await File(
      'test/fonts_NotoColorEmoji.ttf',
    ).readAsBytes();
    final l = FontLoader('Noto Color Emoji')
      ..addFont(Future.value(ByteData.sublistView(emojiBytes)));
    await l.load();
  });
  group('permission flow (logic)', () {
    test('Android 14: scan/advertise/connect + nearby wifi, no location', () {
      final p = requiredPermissions(34);
      expect(
        p,
        containsAll([
          Permission.bluetoothScan,
          Permission.bluetoothAdvertise,
          Permission.bluetoothConnect,
          Permission.nearbyWifiDevices,
        ]),
      );
      expect(p, isNot(contains(Permission.locationWhenInUse)));
    });
    test('Android 12: bt trio + location, no nearby wifi', () {
      final p = requiredPermissions(31);
      expect(p, contains(Permission.bluetoothScan));
      expect(p, contains(Permission.locationWhenInUse));
      expect(p, isNot(contains(Permission.nearbyWifiDevices)));
    });
    test('Android 11: only location', () {
      expect(requiredPermissions(30), [Permission.locationWhenInUse]);
    });
    test('gate results', () async {
      expect(await BtPermissionFlow(FakePlatform()).check(), BtGate.ok);
      expect(
        await BtPermissionFlow(FakePlatform(grant: false)).check(),
        BtGate.permissionDenied,
      );
      expect(
        await BtPermissionFlow(
          FakePlatform(grant: false, permanent: true),
        ).check(),
        BtGate.permanentlyDenied,
      );
      expect(
        await BtPermissionFlow(FakePlatform(btOn: false)).check(),
        BtGate.bluetoothOff,
      );
    });
    test('platform plugin failure -> unsupported, no crash', () async {
      final f = FakePlatform()..throwOnSdk = true;
      expect(await BtPermissionFlow(f).check(), BtGate.unsupported);
    });
    test(
      'permission is asked before the Bluetooth switch is checked',
      () async {
        final f = FakePlatform(grant: false, btOn: false);
        expect(await BtPermissionFlow(f).check(), BtGate.permissionDenied);
      },
    );
  });

  group('screens', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({'current_user_name': 'Aboud'});
      await SettingsService.init();
    });

    Future<void> pumpScreen(WidgetTester t, BluetoothScreen s) async {
      await t.pumpWidget(MaterialApp(home: s));
      await t.pump(const Duration(milliseconds: 50));
    }

    testWidgets('warm-up (absorbs the test binding font-change callback)', (
      t,
    ) async {
      await t.pumpWidget(const MaterialApp(home: Text('x')));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await t.pump(const Duration(milliseconds: 300));
    });

    testWidgets('permission denied shows explanation + retry that re-asks', (
      t,
    ) async {
      final f = FakePlatform(grant: false);
      await pumpScreen(
        t,
        BluetoothScreen(
          platform: f,
          transportFactory: () => FakeTransport('x'),
        ),
      );
      expect(find.text('محتاجين صلاحية'), findsOneWidget);
      expect(find.byKey(const Key('bt_host')), findsNothing);
      f.grant = true;
      await t.tap(find.byKey(const Key('bt_retry')));
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('bt_host')), findsOneWidget);
      expect(f.requests, 2);
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await t.pump(const Duration(milliseconds: 200));
    });

    testWidgets('permanently denied offers app settings', (t) async {
      final f = FakePlatform(grant: false, permanent: true);
      await pumpScreen(
        t,
        BluetoothScreen(
          platform: f,
          transportFactory: () => FakeTransport('x'),
        ),
      );
      expect(find.text('الصلاحية مرفوضة'), findsOneWidget);
      await t.tap(find.byKey(const Key('bt_settings')));
      expect(f.settingsOpened, isTrue);
    });

    testWidgets('Bluetooth off shows turn-on message, retry works once on', (
      t,
    ) async {
      final f = FakePlatform(btOn: false);
      await pumpScreen(
        t,
        BluetoothScreen(
          platform: f,
          transportFactory: () => FakeTransport('x'),
        ),
      );
      expect(find.text('البلوتوث مقفول'), findsOneWidget);
      f.btOn = true;
      await t.tap(find.byKey(const Key('bt_retry')));
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('bt_join')), findsOneWidget);
    });

    testWidgets('two screens on a fake link play a full XO game', (t) async {
      final link = FakeLink();
      await t.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final hostW = BluetoothScreen(
        platform: FakePlatform(),
        transportFactory: () => link.a,
      );
      final guestW = BluetoothScreen(
        platform: FakePlatform(),
        transportFactory: () => link.b,
      );

      Future<void> settle() async {
        for (var i = 0; i < 5; i++) {
          await t.pump(const Duration(milliseconds: 30));
        }
      }

      // Both screens side by side in one tree.
      await t.pumpWidget(
        MaterialApp(
          home: Row(
            children: [
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Navigator(
                    onGenerateRoute: (_) =>
                        MaterialPageRoute(builder: (_) => hostW),
                  ),
                ),
              ),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Navigator(
                    onGenerateRoute: (_) =>
                        MaterialPageRoute(builder: (_) => guestW),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await settle();
      final hostHostBtn = find.byKey(const Key('bt_host'));
      final guestJoinBtn = find.byKey(const Key('bt_join'));
      expect(hostHostBtn, findsNWidgets(2));
      await t.tap(hostHostBtn.first);
      await settle();
      await t.tap(guestJoinBtn.last);
      await settle();
      expect(find.byKey(const Key('bt_room_A')), findsOneWidget);
      await t.tap(find.byKey(const Key('bt_room_A')));
      await settle();
      expect(
        find.text('اتوصلت مع Aboud'),
        findsNWidgets(2),
      ); // same profile name on both fake phones
      await t.tap(find.byKey(const Key('bt_start_xo')).first);
      await settle();
      expect(find.byKey(const Key('bt_status')), findsNWidgets(2));
      // host = left, guest = right. X wins on top row.
      Finder cell(int i, int side) => find.byKey(Key('bt_cell_$i')).at(side);
      Future<void> mv(int i, int side) async {
        await t.tap(cell(i, side), warnIfMissed: false);
        await settle();
      }

      await mv(0, 0);
      await mv(3, 1);
      await mv(1, 0);
      await mv(4, 1);
      await mv(2, 0);
      expect(find.text('كسبت!'), findsOneWidget);
      expect(find.text('خسرت'), findsOneWidget);

      // A dropped line comes back by itself: no «الاتصال اتقطع» notice, and
      // the result is still on both phones.
      link.a.dropLink();
      await settle();
      expect(find.text('الاتصال اتقطع'), findsNothing);
      expect(find.text('كسبت!'), findsOneWidget);
      expect(find.text('خسرت'), findsOneWidget);
      // سيب أي شغل async حقيقي (إشعار تغيير الخطوط) يخلص الأول
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await t.pump(const Duration(milliseconds: 120));
    });
  });
}
