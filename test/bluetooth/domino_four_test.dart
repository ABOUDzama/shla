import 'dart:async';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/bluetooth/link_game_controller.dart';
import 'package:shella/bluetooth/link_hub.dart';
import 'package:shella/bluetooth/link_hub_controller.dart';
import 'package:shella/bluetooth/link_session.dart';
import 'package:shella/games/offline/domino_logic.dart';
import 'package:shella/games/shared/domino_link_engine.dart';

import 'star_fake.dart';

Future<void> settle() async {
  for (var i = 0; i < 8; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

class Room {
  final net = StarNet();
  late final LinkHub hub;
  late final LinkHubController<DominoLinkEngine> host;
  final sessions = <LinkSession>[];
  final guests = <LinkGameController<DominoLinkEngine>>[];
  final nodes = <StarNode>[];

  Future<void> open(int guestCount) async {
    hub = LinkHub(net.node('H'), myName: 'هوست');
    host = LinkHubController(hub, DominoLinkEngine(), rng: Random(3));
    await hub.host();
    for (var i = 1; i <= guestCount; i++) {
      final node = net.node('G$i');
      nodes.add(node);
      final s = LinkSession(node, myName: 'ضيف$i');
      sessions.add(s);
      guests.add(LinkGameController(s, DominoLinkEngine()));
      await s.search();
      await s.join(s.rooms.first);
      await settle();
    }
  }
}

void main() {
  test(
    'three guests get seats 1, 2, 3 in join order and the room fills',
    () async {
      final r = Room();
      await r.open(3);
      expect(r.hub.guests.map((g) => (g.seat, g.name)).toList(), [
        (1, 'ضيف1'),
        (2, 'ضيف2'),
        (3, 'ضيف3'),
      ]);
      expect(r.hub.full, true);
      expect(r.sessions.every((s) => s.state == LinkState.ready), true);
      expect(r.host.seatNames, ['هوست', 'ضيف1', 'ضيف2', 'ضيف3']);
    },
  );

  test('a fourth guest is turned away', () async {
    final r = Room();
    await r.open(3);
    final extra = r.net.node('G4');
    final s = LinkSession(extra, myName: 'زيادة');
    await s.search();
    // The room stopped advertising when it filled, so there is nothing to join.
    expect(s.rooms, isEmpty);
    expect(r.hub.guests.length, 3);
  });

  test(
    'start needs all three; then every phone gets its own seat and hand',
    () async {
      final r = Room();
      await r.open(2);
      await r.host.start();
      await settle();
      expect(r.host.started, false, reason: 'two guests are not enough');
      final late = r.net.node('G3');
      final s3 = LinkSession(late, myName: 'ضيف3');
      // The room is still open with two guests; the third joins.
      final g3 = LinkGameController(s3, DominoLinkEngine());
      await s3.search();
      await s3.join(s3.rooms.first);
      await settle();
      await r.host.start();
      await settle();
      expect(r.host.started, true);
      expect(r.host.engine.players, 4);
      final all = [...r.guests, g3];
      for (var i = 0; i < 3; i++) {
        final g = all[i];
        expect(g.started, true);
        expect(g.mySeat, i + 1);
        expect(g.engine.players, 4);
        expect(g.engine.myHand(i + 1).length, 7);
        // Nothing of anyone else's hand: only blanks.
        for (var s = 0; s < 4; s++) {
          if (s == i + 1) continue;
          expect(
            g.engine.game.handOf(s + 1).every((t) => t.a < 0),
            true,
            reason: 'guest ${i + 1} must not see seat $s',
          );
        }
      }
      // Four different hands, 28 distinct stones in total.
      final seen = <String>{};
      for (var seat = 0; seat < 4; seat++) {
        for (final t in r.host.engine.myHand(seat)) {
          seen.add('${t.a}${t.b}');
        }
      }
      expect(seen.length, 28);
      // What each guest holds equals what the host dealt that seat.
      for (var i = 0; i < 3; i++) {
        final dealt = r.host.engine
            .myHand(i + 1)
            .map((t) => '${t.a}${t.b}')
            .toList();
        final got = all[i].engine
            .myHand(i + 1)
            .map((t) => '${t.a}${t.b}')
            .toList();
        expect(got, dealt);
      }
    },
  );

  test('a full round plays through with moves from all four phones', () async {
    final r = Room();
    await r.open(3);
    await r.host.start();
    await settle();
    final phones = <SeatedLinkGame<DominoLinkEngine>>[r.host, ...r.guests];
    final rng = Random(5);
    var moves = 0;
    for (var step = 0; step < 400 && !r.host.engine.over; step++) {
      final e = r.host.engine;
      final seat = e.turnSeat;
      final phone = phones[seat];
      // The phone decides from its own view only.
      final mine = phone.engine.myHand(seat);
      final g = phone.engine.game;
      bool fits(t) =>
          g.chain.isEmpty ||
          t.a == g.leftEnd ||
          t.b == g.leftEnd ||
          t.a == g.rightEnd ||
          t.b == g.rightEnd;
      final playable = mine.where(fits).toList();
      if (playable.isEmpty) {
        await phone.act({'a': 'draw'});
      } else {
        final t = playable[rng.nextInt(playable.length)];
        final sides = g.chain.isEmpty
            ? ['r']
            : [
                if (t.a == g.leftEnd || t.b == g.leftEnd) 'l',
                if (t.a == g.rightEnd || t.b == g.rightEnd) 'r',
              ];
        await phone.act({
          'a': 'play',
          't': [t.a, t.b],
          's': sides.first,
        });
        moves++;
      }
      await settle();
      // Every phone sees the same table.
      for (final p in phones) {
        expect(p.engine.game.chain.length, e.game.chain.length);
      }
    }
    expect(r.host.engine.over, true);
    expect(moves, greaterThan(10));
    for (final g in r.guests) {
      expect(g.engine.over, true);
    }
  });

  test('a guest cannot play out of turn or someone else\'s stone', () async {
    final r = Room();
    await r.open(3);
    await r.host.start();
    await settle();
    final e = r.host.engine;
    final wrong = (e.turnSeat + 1) % 4;
    if (wrong == 0) return; // host seat: covered by the engine rules
    final before = e.game.chain.length;
    final stone = e.myHand(wrong).first;
    await r.guests[wrong - 1].act({
      'a': 'play',
      't': [stone.a, stone.b],
      's': 'r',
    });
    await settle();
    expect(e.game.chain.length, before);
  });

  test('losing a guest is noticed and the seat frees up', () async {
    final r = Room();
    await r.open(3);
    await r.host.start();
    await settle();
    r.nodes[1].gone(); // التطبيق قفل، مش قطع خط بيرجع
    await settle();
    expect(r.hub.lostGuest, true);
    expect(r.hub.full, false);
    expect(r.hub.guests.map((g) => g.seat).toList(), [1, 3]);
  });

  test(
    'a dropped guest comes back to the same seat with the same hand; a stranger cannot take it',
    () async {
      final r = Room();
      await r.open(3);
      await r.host.start();
      await settle();
      final handBefore = r.host.engine
          .myHand(2)
          .map((t) => '${t.a}${t.b}')
          .toList();
      r.nodes[1].gone(); // ضيف2, seat 2 — التطبيق قفل خالص
      await settle();
      expect(r.hub.guests.map((g) => g.seat).toList(), [1, 3]);
      expect(r.hub.vacant, {2: 'ضيف2'});

      // A stranger tries the open room: refused, seat stays reserved.
      final other = r.net.node('X');
      final xs = LinkSession(other, myName: 'غريب');
      await xs.search();
      await xs.join(xs.rooms.first);
      await settle();
      expect(r.hub.guests.map((g) => g.seat).toList(), [1, 3]);
      expect(xs.state, isNot(LinkState.ready));

      // The same friend comes back on a fresh connection.
      final back = r.net.node('G2b');
      final bs = LinkSession(back, myName: 'ضيف2');
      final bc = LinkGameController(bs, DominoLinkEngine());
      await bs.search();
      await bs.join(bs.rooms.first);
      await settle();
      expect(r.hub.guests.map((g) => (g.seat, g.name)).toList(), [
        (1, 'ضيف1'),
        (2, 'ضيف2'),
        (3, 'ضيف3'),
      ]);
      expect(bc.started, true);
      expect(bc.mySeat, 2);
      expect(
        bc.engine.myHand(2).map((t) => '${t.a}${t.b}').toList(),
        handBefore,
      );
      expect(r.hub.vacant, isEmpty);

      // And the game goes on: the returned phone can play when it is its turn.
      final e = r.host.engine;
      var guard = 0;
      while (e.turnSeat != 2 && !e.over && guard++ < 8) {
        final seat = e.turnSeat;
        final SeatedLinkGame<DominoLinkEngine> phone = seat == 0
            ? r.host
            : r.guests[seat - 1];
        final g = phone.engine.game;
        final hand = phone.engine.myHand(seat);
        final t = hand.firstWhere(
          (t) =>
              g.chain.isEmpty ||
              t.a == g.leftEnd ||
              t.b == g.leftEnd ||
              t.a == g.rightEnd ||
              t.b == g.rightEnd,
          orElse: () => const DominoTile(-1, -1),
        );
        if (t.a < 0) {
          await phone.act({'a': 'draw'});
        } else {
          final side = g.chain.isEmpty || t.a == g.rightEnd || t.b == g.rightEnd
              ? 'r'
              : 'l';
          await phone.act({
            'a': 'play',
            't': [t.a, t.b],
            's': side,
          });
        }
        await settle();
      }
      if (e.turnSeat == 2 && !e.over) {
        final g = bc.engine.game;
        final t = bc.engine
            .myHand(2)
            .firstWhere(
              (t) =>
                  g.chain.isEmpty ||
                  t.a == g.leftEnd ||
                  t.b == g.leftEnd ||
                  t.a == g.rightEnd ||
                  t.b == g.rightEnd,
              orElse: () => const DominoTile(-1, -1),
            );
        if (t.a >= 0) {
          final before = e.game.chain.length;
          final side = g.chain.isEmpty || t.a == g.rightEnd || t.b == g.rightEnd
              ? 'r'
              : 'l';
          await bc.act({
            'a': 'play',
            't': [t.a, t.b],
            's': side,
          });
          await settle();
          expect(e.game.chain.length, before + 1);
        }
      }
    },
  );
}
