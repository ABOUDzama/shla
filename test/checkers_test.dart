import 'package:flutter_test/flutter_test.dart';

import 'package:shella/games/offline/checkers_logic.dart';

/// Empties the board so a test can build its own position.
void _clear(CheckersEngine e) {
  for (final row in e.board) {
    row.fillRange(0, CheckersEngine.size, 0);
  }
}

CheckersMove _jump(int fr, int fc, int tr, int tc) => CheckersMove(
      fromRow: fr,
      fromCol: fc,
      toRow: tr,
      toCol: tc,
      capturedRow: (fr + tr) ~/ 2,
      capturedCol: (fc + tc) ~/ 2,
    );

CheckersMove _step(int fr, int fc, int tr, int tc) =>
    CheckersMove(fromRow: fr, fromCol: fc, toRow: tr, toCol: tc);

void main() {
  group('opening position', () {
    test('twelve pieces each on the dark squares', () {
      final e = CheckersEngine();
      expect(e.countOf(1), 12);
      expect(e.countOf(2), 12);
      expect(e.turn, 1);
      // Player one sits on the bottom three rows, player two on the top three.
      expect(e.board[7][0], 1);
      expect(e.board[5][0], 1);
      expect(e.board[4][0], 0);
      expect(e.board[2][1], -1);
      expect(e.board[0][1], -1);
    });

    test('player one starts with seven legal moves', () {
      final e = CheckersEngine();
      expect(e.allLegalMoves().length, 7);
      expect(e.hasCapture(1), isFalse);
    });
  });

  group('men', () {
    test('a man only steps diagonally forward', () {
      final e = CheckersEngine();
      _clear(e);
      e.board[5][2] = 1;
      final moves = e.legalMovesFrom(5, 2);
      expect(moves.length, 2);
      expect(moves.every((m) => m.toRow == 4), isTrue);
      expect(e.legalMovesFrom(5, 2).map((m) => m.toCol).toSet(), {1, 3});
    });

    test('player two men step down the board', () {
      final e = CheckersEngine();
      _clear(e);
      e.board[2][3] = -1;
      final moves = e.legalMovesFrom(2, 3);
      expect(moves.every((m) => m.toRow == 3), isTrue);
    });

    test('a man captures backwards as well as forwards', () {
      final e = CheckersEngine();
      _clear(e);
      e.board[3][3] = 1;
      e.board[4][4] = -1; // behind the player one man
      final jumps = e.capturesFrom(3, 3);
      expect(jumps.length, 1);
      expect(jumps.single.toRow, 5);
      expect(jumps.single.toCol, 5);
      expect(jumps.single.isCapture, isTrue);
    });
  });

  group('capturing', () {
    test('capturing is compulsory', () {
      final e = CheckersEngine();
      _clear(e);
      e.board[3][3] = 1;
      e.board[2][2] = -1; // jump available
      e.board[6][0] = 1; // a quiet piece that could otherwise step
      expect(e.hasCapture(1), isTrue);
      expect(e.legalMovesFrom(6, 0), isEmpty);
      expect(e.legalMovesFrom(3, 3).length, 1);
      expect(e.allLegalMoves().length, 1);
    });

    test('a jump removes the enemy piece and hands over the turn', () {
      final e = CheckersEngine();
      _clear(e);
      e.board[3][3] = 1;
      e.board[2][2] = -1;
      e.board[0][0] = -1;
      expect(e.apply(_jump(3, 3, 1, 1)), isTrue);
      expect(e.board[3][3], 0);
      expect(e.board[2][2], 0);
      expect(e.board[1][1], 1);
      expect(e.countOf(2), 1);
      expect(e.turn, 2);
      expect(e.inChain, isFalse);
    });

    test('a jump that can continue must continue with the same piece', () {
      final e = CheckersEngine();
      _clear(e);
      e.board[5][1] = 1;
      e.board[4][2] = -1;
      e.board[2][2] = -1;
      e.board[7][7] = 1; // another piece that must not be allowed to move
      expect(e.apply(_jump(5, 1, 3, 3)), isTrue);
      expect(e.inChain, isTrue);
      expect(e.chainRow, 3);
      expect(e.chainCol, 3);
      expect(e.turn, 1);
      expect(e.legalMovesFrom(7, 7), isEmpty);
      expect(e.legalMovesFrom(3, 3).length, 1);
      expect(e.apply(_jump(3, 3, 1, 1)), isTrue);
      expect(e.board[2][2], 0);
      expect(e.inChain, isFalse);
      expect(e.turn, 2);
    });

    test('an illegal move is rejected', () {
      final e = CheckersEngine();
      _clear(e);
      e.board[5][2] = 1;
      expect(e.apply(_step(5, 2, 3, 2)), isFalse); // not diagonal
      expect(e.board[5][2], 1);
      expect(e.turn, 1);
    });
  });

  group('kings', () {
    test('a man that reaches the far row becomes a king', () {
      final e = CheckersEngine();
      _clear(e);
      e.board[1][2] = 1;
      e.board[7][6] = -1;
      expect(e.apply(_step(1, 2, 0, 1)), isTrue);
      expect(e.board[0][1], 2);
      expect(CheckersEngine.isKing(e.board[0][1]), isTrue);
    });

    test('a king steps in every diagonal direction', () {
      final e = CheckersEngine();
      _clear(e);
      e.board[4][4] = 2;
      final moves = e.legalMovesFrom(4, 4);
      expect(moves.length, 4);
      expect(moves.map((m) => m.toRow).toSet(), {3, 5});
    });
  });

  group('ending', () {
    test('taking the last enemy piece wins', () {
      final e = CheckersEngine();
      _clear(e);
      e.board[2][2] = 2; // player one king
      e.board[1][1] = -1; // player two's last piece
      expect(e.apply(_jump(2, 2, 0, 0)), isTrue);
      expect(e.countOf(2), 0);
      expect(e.winner, 1);
      expect(e.isOver, isTrue);
      expect(e.legalMovesFrom(0, 0), isEmpty);
    });

    test('a player with no legal move loses', () {
      final e = CheckersEngine();
      _clear(e);
      // Player two is boxed in at the corner: its only forward diagonal is
      // occupied and the square it would jump onto is occupied too.
      e.board[7][0] = -1;
      e.board[6][1] = 1;
      e.board[5][2] = 1;
      e.board[4][3] = 1;
      e.turn = 2;
      expect(e.allLegalMoves(), isEmpty);

      // Player one makes a quiet move; player two then has nothing to play.
      e.turn = 1;
      expect(e.apply(_step(4, 3, 3, 4)), isTrue);
      expect(e.turn, 2);
      expect(e.allLegalMoves(), isEmpty);
      expect(e.winner, 1);
    });

    test('reset puts the opening position back', () {
      final e = CheckersEngine();
      _clear(e);
      e.board[3][3] = 2;
      e.turn = 2;
      e.reset();
      expect(e.countOf(1), 12);
      expect(e.countOf(2), 12);
      expect(e.turn, 1);
      expect(e.winner, isNull);
    });
  });
}
