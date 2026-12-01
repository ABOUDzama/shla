import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/services/pool_deck.dart';

/// The user's rule: reopening the app must not show questions he already saw.
/// These tests simulate a restart by dropping the cached prefs handle and
/// building a fresh deck over the same stored key.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PoolDeck.resetCache();
    await PoolDeck.init();
  });

  Future<void> restart() async {
    PoolDeck.resetCache();
    await PoolDeck.init();
  }

  test('a pool never repeats until it is exhausted', () {
    final deck = PoolDeck(key: 't.basic', size: 8, random: Random(7));
    final drawn = <int>[];
    for (var i = 0; i < 8; i++) {
      drawn.add(deck.next());
    }
    expect(drawn.toSet().length, 8);
  });

  test('seen items survive an app restart', () async {
    final first = PoolDeck(key: 't.restart', size: 6, random: Random(3));
    final seen = [for (var i = 0; i < 4; i++) first.next()];
    await restart();
    final second = PoolDeck(key: 't.restart', size: 6, random: Random(99));
    final afterRestart = [for (var i = 0; i < 2; i++) second.next()];
    // The two left in the cycle are exactly the ones not seen before.
    final all = {...seen, ...afterRestart};
    expect(all.length, 6, reason: 'a repeat came back after the restart');
  });

  test('an exhausted pool resets and avoids the last few', () async {
    final deck = PoolDeck(
      key: 't.reset',
      size: 8,
      recentGuard: 3,
      random: Random(11),
    );
    final g = deck.guard;
    expect(g, greaterThan(0));
    final cycle1 = [for (var i = 0; i < 8; i++) deck.next()];
    final tail = cycle1.sublist(cycle1.length - g);
    final cycle2 = [for (var i = 0; i < 8 - g; i++) deck.next()];
    expect(cycle2.any(tail.contains), isFalse,
        reason: 'the new cycle repeated one of the last $g');
    expect(cycle2.toSet().length, 8 - g, reason: 'cycle two repeated itself');
    expect({...cycle2, ...tail}.length, 8,
        reason: 'cycle two plus the kept tail did not cover the pool');
  });

  test('restart right after an exhausted pool still avoids the tail', () async {
    final deck = PoolDeck(
      key: 't.reset.restart',
      size: 4,
      recentGuard: 2,
      random: Random(5),
    );
    final cycle1 = [for (var i = 0; i < 4; i++) deck.next()];
    final tail = cycle1.sublist(2);
    await restart();
    final after = PoolDeck(
      key: 't.reset.restart',
      size: 4,
      recentGuard: 2,
      random: Random(1),
    ).next();
    expect(tail.contains(after), isFalse);
  });

  test('a grown or shrunk pool never returns an out-of-range index', () async {
    final deck = PoolDeck(key: 't.grow', size: 10, random: Random(2));
    for (var i = 0; i < 10; i++) {
      deck.next();
    }
    await restart();
    final smaller = PoolDeck(key: 't.grow', size: 4, random: Random(8));
    for (var i = 0; i < 12; i++) {
      final idx = smaller.next();
      expect(idx, inInclusiveRange(0, 3));
    }
  });

  test('forget clears the deck', () async {
    final deck = PoolDeck(key: 't.forget', size: 3, random: Random(4));
    final a = deck.next();
    await PoolDeck.forget('t.forget');
    await restart();
    final again = PoolDeck(key: 't.forget', size: 3, random: Random(4));
    final b = again.next();
    expect(b, a, reason: 'a forgotten deck starts over');
  });
}
