import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/domino_logic.dart';
import 'package:shella/widgets/domino_tile.dart';

/// Which half of a placed stone faces [other]: its first number or its second.
int touching(List<DominoTile> chain, DominoPlacement p, DominoPlacement other) {
  final t = chain[p.index];
  const aDir = [Offset(-1, 0), Offset(0, -1), Offset(1, 0), Offset(0, 1)];
  final d = other.center - p.center;
  final dot = d.dx * aDir[p.turns].dx + d.dy * aDir[p.turns].dy;
  return dot > 0 ? t.a : t.b;
}

void checkChain(List<DominoTile> chain, double fieldW, double fieldH) {
  // 1. data: every neighbour pair matches.
  for (var i = 0; i + 1 < chain.length; i++) {
    expect(chain[i].b, chain[i + 1].a, reason: 'data pair $i');
  }
  // 2. picture: the numbers that touch on the table are equal, including
  // after the chain turns at the edge, and doubles lie crosswise.
  final l = layoutDominoChain(
    chain,
    w: 72,
    gap: 3,
    fieldW: fieldW,
    fieldH: fieldH,
  );
  final byIndex = {for (final p in l.placed) p.index: p};
  for (var i = 0; i + 1 < chain.length; i++) {
    final p = byIndex[i]!, q = byIndex[i + 1]!;
    final a = chain[i].a == chain[i].b ? chain[i].a : touching(chain, p, q);
    final b = chain[i + 1].a == chain[i + 1].b
        ? chain[i + 1].a
        : touching(chain, q, p);
    expect(a, b, reason: 'touching ends $i/${i + 1} at width $fieldW');
    expect(a, chain[i].b, reason: 'shown value is the data value $i');
  }
  for (final p in l.placed) {
    final t = chain[p.index];
    if (t.a == t.b) {
      // A double lies across the line of travel: its long side is
      // perpendicular to the direction the chain moves there.
      expect(p.turns.isOdd == p.horizontal, true, reason: 'double crosswise');
    }
  }
  // 3. no two stones overlap.
  Rect r(DominoPlacement p) => Rect.fromCenter(
        center: p.center,
        width: p.horizontal ? (p.dbl ? 36 : 72) : (p.dbl ? 72 : 36),
        height: p.horizontal ? (p.dbl ? 72 : 36) : (p.dbl ? 36 : 72),
      );
  for (var i = 0; i < l.placed.length; i++) {
    for (var j = i + 1; j < l.placed.length; j++) {
      final x = r(l.placed[i]).intersect(r(l.placed[j]));
      expect(x.width > 1 && x.height > 1, false,
          reason: 'stones ${l.placed[i].index} and ${l.placed[j].index} overlap');
    }
  }
}

void main() {
  main2();
  main3();
  for (final players in [2, 4]) {
    test('$players players: touching ends match in every chain, before and after wraps', () {
      final rng = Random(players);
      var longest = 0;
      for (var g = 0; g < 40; g++) {
        final e = DominoEngine(players: players)..deal(seed: 1 + rng.nextInt(9999));
        for (var step = 0; step < 200 && !e.isOver; step++) {
          final hand = e.playableTiles(e.turn);
          if (hand.isEmpty) {
            if (e.stock.isNotEmpty) {
              e.drawTile();
            } else {
              e.pass();
            }
            continue;
          }
          final t = hand[rng.nextInt(hand.length)];
          final sides = e.sidesFor(t);
          e.play(t, sides[rng.nextInt(sides.length)]);
          if (e.chain.length >= 2) {
            for (final size in [const Size(360, 420), const Size(400, 600), const Size(300, 300)]) {
              checkChain(List.of(e.chain), size.width, size.height);
            }
          }
          longest = max(longest, e.chain.length);
        }
      }
      expect(longest, greaterThan(14));
    });
  }
}

/// The real picture, under an RTL screen like the app: read where each
/// stone's two numbers are actually drawn and check the ones that touch.
void renderedCheck(String name, int players) {
  testWidgets('$name: rendered numbers that touch are equal (RTL screen)',
      (tester) async {
    final rng = Random(7 + players);
    final e = DominoEngine(players: players)..deal(seed: 11 + players);
    for (var step = 0; step < 120 && !e.isOver && e.chain.length < 17; step++) {
      final hand = e.playableTiles(e.turn);
      if (hand.isEmpty) {
        e.stock.isNotEmpty ? e.drawTile() : e.pass();
        continue;
      }
      final t = hand[rng.nextInt(hand.length)];
      final sides = e.sidesFor(t);
      e.play(t, sides[rng.nextInt(sides.length)]);
    }
    final chain = List.of(e.chain);
    expect(chain.length, greaterThan(10));
    tester.view.physicalSize = const Size(700, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: SizedBox(
          width: 340,
          height: 420,
          child: Center(child: DominoChain(chain: chain, tileWidth: 72))),
    ));
    // Centres of the two painted halves of each stone, by chain index.
    final halves = <int, (Offset, Offset)>{};
    final tiles = find.byType(DominoTileView);
    for (final el in tiles.evaluate()) {
      final w = el.widget as DominoTileView;
      final idx = chain.indexWhere((t) => t.a == w.tile.a && t.b == w.tile.b);
      final painters = find.descendant(
        of: find.byWidget(w),
        matching: find.byType(CustomPaint),
      );
      final pa = painters.evaluate().where(
          (x) => x.widget is CustomPaint &&
              (x.widget as CustomPaint).painter is DominoPipsPainter).toList();
      expect(pa.length, 2);
      Offset c(Element x) => (x.renderObject as RenderBox)
          .localToGlobal((x.renderObject as RenderBox).size.center(Offset.zero));
      final v0 = ((pa[0].widget as CustomPaint).painter as DominoPipsPainter).value;
      final first = v0 == w.tile.a ? pa[0] : pa[1];
      final second = identical(first, pa[0]) ? pa[1] : pa[0];
      halves[idx] = (c(first), c(second));
    }
    for (var i = 0; i + 1 < chain.length; i++) {
      final (a0, a1) = halves[i]!;
      final (b0, b1) = halves[i + 1]!;
      // The half of stone i closest to stone i+1, and vice versa.
      final aCentre = (a0 + a1) / 2, bCentre = (b0 + b1) / 2;
      final nearA = (a0 - bCentre).distance < (a1 - bCentre).distance
          ? chain[i].a
          : chain[i].b;
      final nearB = (b0 - aCentre).distance < (b1 - aCentre).distance
          ? chain[i + 1].a
          : chain[i + 1].b;
      if (chain[i].a != chain[i].b && chain[i + 1].a != chain[i + 1].b) {
        expect(nearA, nearB, reason: 'drawn ends $i/${i + 1}');
      } else {
        expect(chain[i].b, chain[i + 1].a);
      }
    }
  });
}

void main2() {
  renderedCheck('2 players', 2);
  renderedCheck('4 players', 4);
}

/// All 28 stones in one valid chain (an Euler path over the double-six set).
List<DominoTile> fullChain() {
  final left = <(int, int)>{
    for (var a = 0; a <= 6; a++)
      for (var b = a; b <= 6; b++) (a, b),
  };
  final out = <DominoTile>[];
  bool go(int end) {
    if (left.isEmpty) return true;
    for (final s in left.toList()) {
      if (s.$1 == end || s.$2 == end) {
        final a = s.$1 == end ? s.$1 : s.$2;
        final b = s.$1 == end ? s.$2 : s.$1;
        left.remove(s);
        out.add(DominoTile(a, b));
        if (go(b)) return true;
        out.removeLast();
        left.add(s);
      }
    }
    return false;
  }

  left.remove((0, 0));
  out.add(const DominoTile(0, 0));
  expect(go(0), true);
  return out;
}

void main3() {
  for (final size in [const Size(360, 480), const Size(340, 400), const Size(412, 600)]) {
    testWidgets('all 28 stones fit a ${size.width.toInt()}x${size.height.toInt()} table, nothing clipped or overlapping', (tester) async {
      final chain = fullChain();
      expect(chain.length, 28);
      for (var i = 0; i + 1 < 28; i++) {
        expect(chain[i].b, chain[i + 1].a);
      }
      tester.view.physicalSize = const Size(800, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.rtl,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            key: const Key('table'),
            width: size.width,
            height: size.height,
            child: Center(child: DominoChain(chain: chain, tileWidth: 88)),
          ),
        ),
      ));
      final table = tester.getRect(find.byKey(const Key('table')));
      final rects = <Rect>[
        for (final e in find.byType(DominoTileView).evaluate())
          tester.getRect(find.byWidget(e.widget)),
      ];
      expect(rects.length, 28);
      for (final r in rects) {
        expect(table.inflate(0.5).contains(r.topLeft) && table.inflate(0.5).contains(r.bottomRight), true,
            reason: 'stone $r leaves the table $table');
      }
      // Hit areas: the visible stone body (the drawn depth edge excluded).
      for (var i = 0; i < rects.length; i++) {
        for (var j = i + 1; j < rects.length; j++) {
          final x = rects[i].deflate(2).intersect(rects[j].deflate(2));
          expect(x.width > 1 && x.height > 1, false,
              reason: 'stones $i and $j overlap');
        }
      }
      final shortSide = rects.map((r) => min(r.width, r.height)).reduce(min);
      // ignore: avoid_print
      print('${size.width.toInt()}x${size.height.toInt()}: smallest stone short side ${shortSide.toStringAsFixed(1)} px');
      expect(shortSide, greaterThan(14));
    });
  }
}
