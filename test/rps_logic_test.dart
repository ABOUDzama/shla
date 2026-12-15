import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/rps_logic.dart';

void main() {
  test('every pair has one winner and ties stay ties', () {
    for (final a in RpsMove.values) {
      expect(rpsResult(a, a), 0, reason: '${a.label} vs ${a.label}');
      for (final b in RpsMove.values) {
        if (a == b) continue;
        expect(rpsResult(a, b), -rpsResult(b, a));
      }
    }
  });

  test('rock beats scissors, paper beats rock, scissors beat paper', () {
    expect(rpsResult(RpsMove.rock, RpsMove.scissors), 1);
    expect(rpsResult(RpsMove.paper, RpsMove.rock), 1);
    expect(rpsResult(RpsMove.scissors, RpsMove.paper), 1);
    expect(rpsResult(RpsMove.scissors, RpsMove.rock), -1);
  });

  test('a match ends at three wins and ties do not score', () {
    final m = RpsMatch(target: 3);
    expect(m.play(RpsMove.rock, RpsMove.rock), 0);
    expect(m.rounds, 1);
    expect(m.playerWins, 0);
    expect(m.otherWins, 0);
    m.play(RpsMove.rock, RpsMove.scissors);
    m.play(RpsMove.paper, RpsMove.rock);
    expect(m.isOver, isFalse);
    m.play(RpsMove.scissors, RpsMove.paper);
    expect(m.playerWins, 3);
    expect(m.isOver, isTrue);
    expect(m.playerWon, isTrue);
  });

  test('a finished match ignores more rounds until reset', () {
    final m = RpsMatch(target: 1);
    m.play(RpsMove.rock, RpsMove.scissors);
    expect(m.isOver, isTrue);
    expect(m.play(RpsMove.rock, RpsMove.paper), 0);
    expect(m.rounds, 1);
    m.reset();
    expect(m.isOver, isFalse);
    expect(m.playerWins, 0);
    expect(m.rounds, 0);
  });

  test('the bot always returns a legal move', () {
    final r = Random(7);
    for (var i = 0; i < 200; i++) {
      expect(RpsMove.values.contains(botMove(r)), isTrue);
    }
  });
}
