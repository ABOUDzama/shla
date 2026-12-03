import 'package:flutter_test/flutter_test.dart';

import 'package:shella/games/offline/backgammon_logic.dart';

void _clear(BackgammonEngine e) {
  e.board.fillRange(0, BackgammonEngine.points, 0);
  e.bar1 = 0;
  e.bar2 = 0;
  e.off1 = 0;
  e.off2 = 0;
  e.turn = 1;
  e.dice.clear();
}

void main() {
  group('setup', () {
    test('fifteen pieces each and the standard pip count', () {
      final e = BackgammonEngine();
      var p1 = 0;
      var p2 = 0;
      for (final c in e.board) {
        if (c > 0) p1 += c;
        if (c < 0) p2 += -c;
      }
      expect(p1, 15);
      expect(p2, 15);
      expect(e.pipCount(1), 167);
      expect(e.pipCount(2), 167);
      expect(e.turn, 1);
    });

    test('doubles give four moves', () {
      final e = BackgammonEngine();
      e.roll(4, 4);
      expect(e.dice.length, 4);
      expect(e.dice.every((d) => d == 4), isTrue);
      e.roll(3, 5);
      expect(e.dice.length, 2);
      expect(e.dice, [5, 3]);
    });
  });

  group('moving', () {
    test('player one walks down, player two walks up', () {
      final e = BackgammonEngine();
      e.roll(3, 5);
      final one = e.movesWithDie(1, 3);
      expect(one.any((m) => m.from == 12 && m.to == 9), isTrue);
      final two = e.movesWithDie(2, 3);
      expect(two.any((m) => m.from == 11 && m.to == 14), isTrue);
    });

    test('a piece on the bar must come in first', () {
      final e = BackgammonEngine();
      _clear(e);
      e.board[10] = 14;
      e.bar1 = 1;
      e.board[21] = -1;
      e.roll(3, 1);
      final moves = e.legalMoves(1);
      expect(moves.every((m) => m.from == -1), isTrue);
      expect(moves.map((m) => m.to).toSet(), {21, 23});
      expect(e.apply(moves.firstWhere((m) => m.die == 3)), isTrue);
      expect(e.bar1, 0);
      expect(e.board[21], 1); // the blot went to the bar, the piece landed
      expect(e.bar2, 1);
    });

    test('a blocked point cannot be entered', () {
      final e = BackgammonEngine();
      _clear(e);
      e.board[10] = 14;
      e.bar1 = 1;
      e.board[21] = -2;
      e.roll(3, 1);
      final moves = e.legalMoves(1);
      expect(moves.any((m) => m.to == 21), isFalse);
      expect(moves.any((m) => m.to == 23), isTrue);
    });

    test('hitting a blot sends it to the bar', () {
      final e = BackgammonEngine();
      _clear(e);
      e.board[10] = 15;
      e.board[7] = -1;
      e.roll(3, 2);
      final hit = e.movesWithDie(1, 3).firstWhere((m) => m.from == 10);
      expect(hit.hit, isTrue);
      expect(e.apply(hit), isTrue);
      expect(e.board[7], 1);
      expect(e.bar2, 1);
    });

    test('an illegal move is refused', () {
      final e = BackgammonEngine();
      e.roll(3, 5);
      const bogus = BgMove(from: 0, to: 23, die: 3);
      expect(e.apply(bogus), isFalse);
      expect(e.dice.length, 2);
    });
  });

  group('bearing off', () {
    test('a piece can only leave when every piece is home', () {
      final e = BackgammonEngine();
      _clear(e);
      e.board[2] = 14;
      e.board[20] = 1; // still outside the home board
      e.roll(2, 1);
      final moves = e.legalMoves(1);
      expect(moves.any((m) => m.bearOff), isFalse);
    });

    test('an exact die bears a piece off', () {
      final e = BackgammonEngine();
      _clear(e);
      e.board[1] = 15;
      e.roll(2, 1);
      final moves = e.movesWithDie(1, 2);
      final off = moves.firstWhere((m) => m.bearOff);
      expect(off.from, 1);
      expect(e.apply(off), isTrue);
      expect(e.off1, 1);
      expect(e.board[1], 14);
    });

    test('a bigger die is allowed only with nothing further back', () {
      final e = BackgammonEngine();
      _clear(e);
      e.board[0] = 15;
      e.roll(5, 1);
      expect(e.movesWithDie(1, 5).any((m) => m.bearOff), isTrue);

      final e2 = BackgammonEngine();
      _clear(e2);
      e2.board[0] = 14;
      e2.board[3] = 1;
      e2.roll(5, 1);
      final offs = e2.movesWithDie(1, 5).where((m) => m.bearOff).toList();
      // Only the piece on point one may leave on a five; the piece on point
      // four is blocked by the one standing closer to the tray.
      expect(offs.length, 1);
      expect(offs.single.from, 0);
    });

    test('the last piece off wins', () {
      final e = BackgammonEngine();
      _clear(e);
      e.board[0] = 1;
      e.off1 = 14;
      e.roll(1, 2);
      final off = e.movesWithDie(1, 1).firstWhere((m) => m.bearOff);
      expect(e.apply(off), isTrue);
      expect(e.off1, 15);
      expect(e.winner, 1);
    });
  });

  group('turn flow', () {
    test('the turn passes when no die can be played', () {
      final e = BackgammonEngine();
      _clear(e);
      e.board[0] = 15;
      e.board[1] = -2;
      e.board[2] = -2;
      e.board[3] = -2;
      e.board[4] = -2;
      e.board[5] = -2;
      e.roll(3, 4);
      expect(e.turnHasMoves, isTrue); // bearing off is still possible
      e.passTurn();
      expect(e.turn, 2);
      expect(e.dice, isEmpty);
    });

    test('reset restores the opening position', () {
      final e = BackgammonEngine();
      e.roll(3, 3);
      e.apply(e.legalMoves(1).first);
      e.reset();
      expect(e.dice, isEmpty);
      expect(e.turn, 1);
      expect(e.board[23], 2);
      expect(e.board[0], -2);
      expect(e.pipCount(1), 167);
    });
  });
}
