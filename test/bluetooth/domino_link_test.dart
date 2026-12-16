import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/shared/domino_link_engine.dart';
import 'package:shella/games/offline/domino_logic.dart';

Map<String, dynamic> _firstPlay(DominoLinkEngine e, int seat) {
  final hand = e.myHand(seat);
  for (final t in hand) {
    if (e.game.canPlay(t)) {
      return {
        'a': 'play',
        't': [t.a, t.b],
        's': e.game.sidesFor(t).first == DominoSide.left ? 'l' : 'r',
      };
    }
  }
  throw StateError('no play');
}

void main() {
  group('two seats', () {
    test('deal, turn order, wrong seat rejected, hidden hand in the view', () {
      final e = DominoLinkEngine()..begin(Random(3), ['أ', 'ب']);
      expect(e.players, 2);
      expect(e.game.stock.length, 14);
      expect(e.apply(1, _firstPlay(e, 0)), isFalse, reason: 'not seat 1 turn');
      final host = e.view(0);
      final guest = e.view(1);
      expect((host['hand'] as List).length, 7);
      expect((guest['hand'] as List).length, 7);
      expect(host['hand'], isNot(guest['hand']));
      expect(host.toString().contains(guest['hand'].toString()), isFalse);
      expect(e.apply(0, _firstPlay(e, 0)), isTrue);
      expect(e.turnSeat, 1);
    });

    test('guest mirror shows own hand, counts only for the other seat', () {
      final e = DominoLinkEngine()..begin(Random(5), ['أ', 'ب']);
      e.apply(0, _firstPlay(e, 0));
      final m = DominoLinkEngine()..loadView(e.view(1));
      expect(m.viewSeat, 1);
      expect(
        m.myHand(1).map((t) => '$t').join(),
        e.myHand(1).map((t) => '$t').join(),
      );
      expect(m.game.handOf(1).length, 6);
      expect(m.game.handOf(1).every((t) => t.a == -1), isTrue);
      expect(m.game.chain.length, 1);
      expect(m.turnSeat, 1);
    });

    test('drawing is refused when a tile can be played', () {
      final e = DominoLinkEngine()..begin(Random(3), ['أ', 'ب']);
      final canPlay = e.game.hasPlay(1);
      expect(e.apply(0, {'a': 'draw'}), !canPlay && e.game.stock.isNotEmpty);
    });
  });

  group('four seats, two teams', () {
    test('seven each, no stock, per-seat views never leak another hand', () {
      final e = DominoLinkEngine()..begin(Random(9), ['أ', 'ب', 'ج', 'د']);
      expect(e.players, 4);
      expect(e.game.stock, isEmpty);
      final hands = [for (var s = 0; s < 4; s++) e.view(s)['hand'] as List];
      for (final h in hands) {
        expect(h.length, 7);
      }
      for (var i = 0; i < 4; i++) {
        for (var j = i + 1; j < 4; j++) {
          expect(hands[i].toString() == hands[j].toString(), isFalse);
        }
      }
      expect(e.view(0)['counts'], [7, 7, 7, 7]);
    });

    test('a full round plays out to a team win and scores the other team', () {
      final e = DominoLinkEngine()..begin(Random(11), ['أ', 'ب', 'ج', 'د']);
      var moves = 0;
      while (!e.over && moves++ < 200) {
        final seat = e.turnSeat;
        expect(
          e.game.hasPlay(seat + 1),
          isTrue,
          reason: 'auto pass skips players with no move',
        );
        expect(e.apply(seat, _firstPlay(e, seat)), isTrue);
      }
      expect(e.over, isTrue);
      final team = e.game.winnerTeam;
      if (team != null) {
        expect(e.teamScore[team], e.roundPoints);
        expect(e.teamScore[1 - team], 0);
      }
      final m = DominoLinkEngine()..loadView(e.view(2));
      expect(m.over, isTrue);
      expect(m.roundPoints, e.roundPoints);
    });

    test('next round keeps team scores', () {
      final e = DominoLinkEngine()..begin(Random(11), ['أ', 'ب', 'ج', 'د']);
      e.teamScore = [10, 4];
      e.nextRound(Random(2));
      expect(e.teamScore, [10, 4]);
      expect(e.game.chain, isEmpty);
    });
  });
}
