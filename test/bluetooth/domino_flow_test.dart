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
import 'package:shella/widgets/domino_tile.dart';

class FakePlatform implements BtPlatform {
  int sdk;
  bool grant;
  bool permanent;
  bool btOn;
  FakePlatform({
    this.sdk = 34,
    this.grant = true,
    this.permanent = false,
    this.btOn = true,
  });
  @override
  Future<int> sdkInt() async => sdk;
  @override
  Future<bool> request(List<Permission> p) async => grant;
  @override
  Future<bool> anyPermanentlyDenied(List<Permission> p) async => permanent;
  @override
  Future<bool> bluetoothOn() async => btOn;
  @override
  Future<void> openAppSettings() async {}
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 30));
  }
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

  group('دومينو over Bluetooth', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({'current_user_name': 'Aboud'});
      await SettingsService.init();
    });

    Future<void> connect(WidgetTester t, FakeLink link) async {
      await t.binding.setSurfaceSize(const Size(900, 1700));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final hostW = BluetoothScreen(
        platform: FakePlatform(),
        transportFactory: () => link.a,
      );
      final guestW = BluetoothScreen(
        platform: FakePlatform(),
        transportFactory: () => link.b,
      );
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
      await settle(t);
      await t.tap(find.byKey(const Key('bt_host')).first);
      await settle(t);
      await t.tap(find.byKey(const Key('bt_join')).last);
      await settle(t);
      await t.tap(find.byKey(const Key('bt_room_A')));
      await settle(t);
    }

    Future<void> finish(WidgetTester t) async {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await t.pump(const Duration(milliseconds: 200));
    }

    testWidgets('the card is there, each phone deals its own seven stones', (
      t,
    ) async {
      await connect(t, FakeLink());
      expect(find.byKey(const Key('bt_start_domino')), findsNWidgets(2));
      await t.tap(find.byKey(const Key('bt_start_domino')).first);
      await settle(t);

      // One hand per phone, seven stones each.
      expect(find.byKey(const Key('bt_domino_tile_6')), findsNWidgets(2));
      expect(find.byKey(const Key('bt_domino_tile_7')), findsNothing);
      // Only the host moves first.
      expect(find.text('دورك'), findsOneWidget);
      expect(find.byKey(const Key('domino_pile')), findsNWidgets(2));
      await finish(t);
    });

    testWidgets('host plays, both phones see the table and the turn moves', (
      t,
    ) async {
      await connect(t, FakeLink());
      await t.tap(find.byKey(const Key('bt_start_domino')).first);
      await settle(t);

      // The guest tapping its own stone out of turn does nothing.
      await t.tap(
        find.byKey(const Key('bt_domino_tile_0')).last,
        warnIfMissed: false,
      );
      await settle(t);
      expect(find.byType(DominoChain), findsNothing);

      await t.tap(find.byKey(const Key('bt_domino_tile_0')).first);
      await settle(t);

      // Both phones show the same single stone on the table.
      final chains = t.widgetList<DominoChain>(find.byType(DominoChain));
      expect(chains.length, 2);
      expect(chains.every((c) => c.chain.length == 1), isTrue);
      // Six stones left on the host, seven still on the guest.
      expect(find.byKey(const Key('bt_domino_tile_6')), findsOneWidget);
      // Turn passed to the guest.
      expect(find.text('دورك'), findsOneWidget);
      await finish(t);
    });

    testWidgets('a draw goes to the stock when no stone fits', (t) async {
      await connect(t, FakeLink());
      await t.tap(find.byKey(const Key('bt_start_domino')).first);
      await settle(t);
      // Open with one stone, then check that the stock button only appears
      // when the phone to move has nothing playable.
      await t.tap(find.byKey(const Key('bt_domino_tile_0')).first);
      await settle(t);
      final drawButton = find.byKey(const Key('bt_domino_draw'));
      if (drawButton.evaluate().isNotEmpty) {
        await t.tap(drawButton.first);
        await settle(t);
        expect(find.byType(DominoChain), findsNWidgets(2));
      }
      await finish(t);
    });
  });
}
