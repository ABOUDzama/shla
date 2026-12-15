import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/number_order_logic.dart';

void main() {
  test('the board holds every number once', () {
    final run = NumberOrderRun(random: Random(4));
    expect(run.tiles.length, 16);
    expect(run.tiles.toSet().length, 16);
    expect(run.tiles.reduce(min), 1);
    expect(run.tiles.reduce(max), 16);
  });

  test('only the next number counts', () {
    final run = NumberOrderRun(random: Random(5));
    expect(run.tap(2), isFalse);
    expect(run.mistakes, 1);
    expect(run.tap(1), isTrue);
    expect(run.next, 2);
    expect(run.done, <int>{1});
    expect(run.tap(2), isTrue);
    expect(run.next, 3);
  });

  test('finishing stops the clock and scores', () {
    final run = NumberOrderRun(random: Random(6));
    for (var i = 1; i <= 16; i++) {
      expect(run.tap(i), isTrue);
    }
    expect(run.isDone, isTrue);
    expect(run.score, greaterThanOrEqualTo(10));
    expect(run.score, lessThanOrEqualTo(100));
    expect(run.elapsedLabel, contains('ث'));
    expect(run.tap(1), isFalse, reason: 'no taps after the run is done');
  });

  test('reset deals a fresh board', () {
    final run = NumberOrderRun(random: Random(7));
    for (var i = 1; i <= 16; i++) {
      run.tap(i);
    }
    run.reset();
    expect(run.isDone, isFalse);
    expect(run.next, 1);
    expect(run.mistakes, 0);
    expect(run.done, isEmpty);
    expect(run.tiles.length, 16);
  });

  test('mistakes cost score', () {
    final clean = NumberOrderRun(random: Random(8));
    for (var i = 1; i <= 16; i++) {
      clean.tap(i);
    }
    final messy = NumberOrderRun(random: Random(8));
    messy.tap(16);
    messy.tap(15);
    for (var i = 1; i <= 16; i++) {
      messy.tap(i);
    }
    expect(messy.mistakes, 2);
    expect(messy.score, lessThan(clean.score));
  });
}
