import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/bluetooth/link_game_controller.dart';
import 'package:shella/bluetooth/link_session.dart';
import 'package:shella/games/shared/domino_link_engine.dart';
import 'package:shella/screens/bluetooth_domino_room.dart';
import 'package:shella/services/settings_service.dart';
import 'package:shella/widgets/domino_tile.dart';

import 'star_fake.dart';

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
      await (FontLoader(
        'Cairo',
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  testWidgets(
    'host room: four seats, start only when three friends are in, then own hand shown',
    (t) async {
      SharedPreferences.setMockInitialValues({'current_user_name': 'Aboud'});
      await SettingsService.init();
      await t.binding.setSurfaceSize(const Size(900, 1700));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final net = StarNet();
      await t.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: BluetoothDominoRoom(transportFactory: () => net.node('H')),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 50));
      for (var s = 0; s < 4; s++) {
        expect(find.byKey(Key('bt4_seat_$s')), findsOneWidget);
      }
      FilledButton start() =>
          t.widget<FilledButton>(find.byKey(const Key('bt4_start')));
      expect(start().onPressed, isNull);

      final guests = <LinkGameController<DominoLinkEngine>>[];
      for (var i = 1; i <= 3; i++) {
        final s = LinkSession(net.node('G$i'), myName: 'ضيف$i');
        guests.add(LinkGameController(s, DominoLinkEngine()));
        await t.runAsync(() async {
          await s.search();
          await s.join(s.rooms.first);
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await t.pump(const Duration(milliseconds: 50));
        if (i < 3) expect(start().onPressed, isNull);
      }
      expect(find.text('ضيف2'), findsOneWidget);
      expect(start().onPressed, isNotNull);
      await t.tap(find.byKey(const Key('bt4_start')));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await t.pump(const Duration(milliseconds: 100));
      // The host sees its own seven stones, upright, and nobody else's.
      expect(find.byKey(const Key('bt_domino_tile_6')), findsOneWidget);
      expect(find.byKey(const Key('bt_domino_tile_7')), findsNothing);
      expect(find.byType(DominoHiddenHand), findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        expect(guests[i].started, true);
        expect(guests[i].mySeat, i + 1);
      }
    },
  );
}
