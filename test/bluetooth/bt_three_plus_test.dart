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
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.init();
  });

  testWidgets('الجاسوس (٣ موبايلات) عليه بادچ وبيفتح الغرفة الجماعية', (
    t,
  ) async {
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
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 40));
      }
    }

    await t.pumpWidget(
      MaterialApp(
        home: Row(
          children: <Widget>[
            Expanded(
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Navigator(
                  onGenerateRoute: (_) =>
                      MaterialPageRoute<void>(builder: (_) => hostW),
                ),
              ),
            ),
            Expanded(
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Navigator(
                  onGenerateRoute: (_) =>
                      MaterialPageRoute<void>(builder: (_) => guestW),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await settle();
    await t.tap(find.byKey(const Key('bt_host')).first);
    await settle();
    await t.tap(find.byKey(const Key('bt_join')).last);
    await settle();
    await t.tap(find.byKey(const Key('bt_room_A')));
    await settle();

    // اللعبة العادية بتفضل بموبايلين
    expect(find.text('لاعبين اتنين · بلوتوث'), findsWidgets);

    final grid = find.byType(GridView).first;

    // الدومينو بيتلعب بموبايلين عادي، فمفيش عليه بادچ
    await t.dragUntilVisible(
      find.byKey(const Key('bt_start_domino')).first,
      grid,
      const Offset(0, -220),
    );
    await settle();
    expect(find.text('محتاج ٤ موبايلات'), findsNothing);

    // الجاسوس (٣) عليه بادچ، ودوسه بيفتح الغرفة الجماعية
    await t.dragUntilVisible(
      find.byKey(const Key('bt_start_spy')).first,
      grid,
      const Offset(0, -220),
    );
    await settle();
    expect(find.text('محتاج ٣ موبايلات'), findsWidgets);

    await t.tap(find.byKey(const Key('bt_start_spy')).first);
    await settle();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('غرفة جماعية'), findsWidgets);
    expect(find.byKey(const Key('bt_group_back')), findsOneWidget);

    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await t.pump(const Duration(milliseconds: 100));
  });
}
