import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/ludo_logic.dart';

void main() {
  test('a mid-game board survives a save and restore', () {
    final game = LudoGame(
      playerCount: 4,
      botSeats: <int>{2, 3},
      random: Random(9),
    );
    // حرّك كام توكن عشان الحالة تبقى حقيقية مش كلها في الجورة.
    game.tokens[0][0] = 7;
    game.tokens[1][2] = 51;
    game.tokens[2][1] = LudoGame.finished;
    game.currentPlayer = 2;
    game.dice = 4;

    final restored = LudoGame.fromJson(game.toJson());
    expect(restored, isNotNull);
    expect(restored!.playerCount, 4);
    expect(restored.botSeats, <int>{2, 3});
    expect(restored.tokens, game.tokens);
    expect(restored.currentPlayer, 2);
    expect(restored.dice, 4);
    expect(restored.winner, isNull);
  });

  test('junk and out-of-range states are refused', () {
    expect(LudoGame.fromJson(<String, dynamic>{}), isNull);
    expect(
      LudoGame.fromJson(<String, dynamic>{
        'n': 5,
        't': <dynamic>[],
      }),
      isNull,
    );
    expect(
      LudoGame.fromJson(<String, dynamic>{
        'n': 2,
        't': <dynamic>[
          <int>[-1, -1, -1, 999],
          <int>[-1, -1, -1, -1],
        ],
      }),
      isNull,
    );
  });
}
