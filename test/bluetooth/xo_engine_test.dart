import 'package:flutter_test/flutter_test.dart';
import 'package:shella/bluetooth/xo_engine.dart';

void main() {
  test('X moves first, turns alternate, wrong turn rejected', () {
    final e = XoEngine();
    expect(e.play(1, 0), isFalse);
    expect(e.play(0, 0), isTrue);
    expect(e.play(0, 1), isFalse);
    expect(e.play(1, 1), isTrue);
  });
  test('taken cell, out of range rejected', () {
    final e = XoEngine()..play(0, 4);
    expect(e.play(1, 4), isFalse);
    expect(e.play(1, 9), isFalse);
    expect(e.play(1, -1), isFalse);
  });
  test('row win, no moves after', () {
    final e = XoEngine();
    for (final m in [
      [0, 0],
      [1, 3],
      [0, 1],
      [1, 4],
      [0, 2],
    ]) {
      expect(e.play(m[0], m[1]), isTrue);
    }
    expect(e.winner, 'X');
    expect(e.line, [0, 1, 2]);
    expect(e.play(1, 8), isFalse);
  });
  test('draw', () {
    final e = XoEngine();
    // X O X / X O O / O X X
    final order = [0, 1, 2, 4, 3, 5, 7, 6, 8];
    for (var i = 0; i < order.length; i++) {
      expect(e.play(i % 2, order[i]), isTrue);
    }
    expect(e.winner, isNull);
    expect(e.isDraw, isTrue);
  });
  test('json round trip, garbage tolerated', () {
    final e = XoEngine()
      ..play(0, 0)
      ..play(1, 4);
    final f = XoEngine()..loadJson(e.toJson());
    expect(f.board, e.board);
    expect(f.xTurn, e.xTurn);
    final g = XoEngine()..loadJson({'board': 5, 'winner': 'Z'});
    expect(g.board.every((c) => c == ''), isTrue);
    expect(g.winner, isNull);
  });
}
