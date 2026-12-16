import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/bluetooth/bus_complete_engine.dart';
import 'package:shella/bluetooth/link_game_controller.dart';
import 'package:shella/bluetooth/link_session.dart';
import 'package:shella/bluetooth/ranking_engine.dart';
import 'package:shella/bluetooth/spy_engine.dart';
import 'package:shella/screens/bluetooth_domino_room.dart';
import 'package:shella/services/settings_service.dart';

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

  Future<void> join(WidgetTester t, StarNet net, LinkSession s) async {
    await t.runAsync(() async {
      await s.search();
      await s.join(s.rooms.first);
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await t.pump(const Duration(milliseconds: 50));
  }

  Future<StarNet> open(WidgetTester t, Widget Function(StarNet) home) async {
    SharedPreferences.setMockInitialValues({'current_user_name': 'Aboud'});
    await SettingsService.init();
    await t.binding.setSurfaceSize(const Size(900, 2200));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final net = StarNet();
    await t.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: home(net),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 50));
    return net;
  }

  testWidgets(
    'picker lists the group games; bus room starts with two, fills to four',
    (t) async {
      final net = await open(
        t,
        (n) => BluetoothGroupPicker(transportFactory: () => n.node('H')),
      );
      for (final id in ['domino', 'bus_complete', 'ranking', 'would_rather']) {
        expect(find.byKey(Key('bt_group_$id')), findsOneWidget);
      }
      await t.tap(find.byKey(const Key('bt_group_bus_complete')));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      for (var s = 0; s < 4; s++) {
        expect(find.byKey(Key('bt4_seat_$s')), findsOneWidget);
      }
      FilledButton start() =>
          t.widget<FilledButton>(find.byKey(const Key('bt4_start')));
      expect(start().onPressed, isNull, reason: 'alone');
      final guests = <LinkGameController<BusCompleteEngine>>[];
      for (var i = 1; i <= 3; i++) {
        final s = LinkSession(net.node('G$i'), myName: 'ضيف$i');
        guests.add(LinkGameController(s, BusCompleteEngine()));
        await join(t, net, s);
        expect(start().onPressed, isNotNull, reason: 'with $i friends in');
      }
      await t.tap(find.byKey(const Key('bt4_start')));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await t.pump(const Duration(milliseconds: 100));
      for (final g in guests) {
        expect(g.started, isTrue);
      }
      final e = guests.first.engine;
      final letter = e.letter;
      // Three friends answer from their phones.
      Map<String, String> words(String w) => {for (final c in e.cats) c: w};
      for (var i = 0; i < 3; i++) {
        await t.runAsync(() async {
          await guests[i].act({
            'a': 'submit',
            'round': 0,
            'answers': words('${letter}م'),
          });
          await Future<void>.delayed(const Duration(milliseconds: 40));
        });
      }
      await t.pump(const Duration(milliseconds: 100));
      // The host still has to answer; their screen shows the fields, not results.
      expect(find.byKey(const Key('grp_submit')), findsOneWidget);
      expect(find.byKey(const Key('grp_next')), findsNothing);
      final fields = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('grp_f_'),
      );
      expect(fields, findsNWidgets(6));
      for (var i = 0; i < 6; i++) {
        await t.enterText(fields.at(i), '${letter}ن');
      }
      await t.tap(find.byKey(const Key('grp_submit')));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('grp_next')), findsOneWidget);
      // three friends share one word (5 each x 6), the host has a unique one (10 x 6)
      expect(find.text('Aboud: 60  (+60)'), findsOneWidget);
      expect(find.text('ضيف1: 30  (+30)'), findsOneWidget);
      for (final g in guests) {
        expect(g.engine.phase, 'results');
      }
    },
  );

  testWidgets(
    'ranking room with three phones: host sees the true order only after all lock in',
    (t) async {
      final net = await open(
        t,
        (n) => BluetoothGroupPicker(transportFactory: () => n.node('H')),
      );
      await t.tap(find.byKey(const Key('bt_group_ranking')));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      final guests = <LinkGameController<RankingEngine>>[];
      for (var i = 1; i <= 2; i++) {
        final s = LinkSession(net.node('G$i'), myName: 'ضيف$i');
        guests.add(LinkGameController(s, RankingEngine()));
        await join(t, net, s);
      }
      await t.tap(find.byKey(const Key('bt4_start')));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('grp_topic')), findsOneWidget);
      for (final g in guests) {
        expect(g.engine.truth, isEmpty);
      }
      await t.tap(find.byKey(const Key('grp_submit')));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('grp_waiting')), findsOneWidget);
      expect(find.byKey(const Key('grp_truth_0')), findsNothing);
      await t.tap(find.byKey(const Key('grp_close')));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('grp_truth_0')), findsOneWidget);
      for (final g in guests) {
        expect(g.engine.truth, isNotEmpty);
      }
    },
  );

  testWidgets('spy room with three phones: one spy, the word on the others', (
    t,
  ) async {
    final net = await open(
      t,
      (n) => BluetoothGroupPicker(transportFactory: () => n.node('H')),
    );
    await t.ensureVisible(find.byKey(const Key('bt_group_spy')));
    await t.pumpAndSettle(const Duration(milliseconds: 60));
    await t.tap(find.byKey(const Key('bt_group_spy')));
    await t.pumpAndSettle(const Duration(milliseconds: 100));
    final guests = <LinkGameController<SpyEngine>>[];
    for (var i = 1; i <= 2; i++) {
      final s = LinkSession(net.node('G$i'), myName: 'ضيف$i');
      guests.add(LinkGameController(s, SpyEngine()));
      await join(t, net, s);
    }
    await t.tap(find.byKey(const Key('bt4_start')));
    // Wait until the host screen is showing the game and every guest holds a
    // seat, otherwise the role check below can read an empty room.
    for (var i = 0; i < 12; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await t.pump(const Duration(milliseconds: 40));
      if (find.byKey(const Key('sp_word')).evaluate().isNotEmpty &&
          guests.every((g) => g.engine.names.isNotEmpty)) {
        break;
      }
    }
    expect(find.byKey(const Key('sp_word')), findsOneWidget);
    final hostIsSpy = find.text('انت الجاسوس!').evaluate().isNotEmpty;
    final guestSpies = guests.where((g) => g.engine.isSpy).length;
    expect((hostIsSpy ? 1 : 0) + guestSpies, 1, reason: 'exactly one spy');
    await t.enterText(find.byKey(const Key('sp_input')), 'مفتاح');
    await t.tap(find.byKey(const Key('sp_send')));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await t.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 2; i++) {
      await t.runAsync(() async {
        await guests[i].act({'a': 'clue', 'round': 0, 'text': 'كلمة${i + 1}'});
        await Future<void>.delayed(const Duration(milliseconds: 40));
      });
    }
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('sp_vote_1')), findsOneWidget);
    await t.tap(find.byKey(const Key('sp_vote_1')));
    await t.runAsync(() async {
      await guests[0].act({'a': 'vote', 'round': 0, 'pick': 0});
      await guests[1].act({'a': 'vote', 'round': 0, 'pick': 1});
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('sp_result')), findsOneWidget);
    expect(find.byKey(const Key('sp_word_reveal')), findsOneWidget);
  });
}
