import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/domino_logic.dart';

void main() {
  test('a dealt match survives a save and restore', () {
    final engine = DominoEngine(players: 2)..deal(seed: 7);
    final restored = DominoEngine.fromJson(engine.toJson());
    expect(restored, isNotNull);
    expect(restored!.players, 2);
    expect(restored.stock.length, engine.stock.length);
    expect(restored.hand1.length, engine.hand1.length);
    expect(restored.hand2.length, engine.hand2.length);
    expect(restored.chain.length, engine.chain.length);
    expect(restored.turn, engine.turn);
    expect('${restored.hand1}', '${engine.hand1}');
  });

  test('a played tile stays played after a restore', () {
    final engine = DominoEngine(players: 2)..deal(seed: 3);
    final seat = engine.turn;
    final hand = engine.handOf(seat);
    DominoTile? played;
    for (final tile in hand) {
      final sides = engine.sidesFor(tile);
      if (sides.isNotEmpty) {
        engine.play(tile, sides.first);
        played = tile;
        break;
      }
    }
    final restored = DominoEngine.fromJson(engine.toJson());
    expect(restored, isNotNull);
    expect(restored!.chain.length, engine.chain.length);
    if (played != null) {
      expect(restored.chain.length, greaterThan(0));
      expect(restored.handOf(seat).contains(played), isFalse);
    }
  });

  test('junk and half-states are refused', () {
    expect(DominoEngine.fromJson(<String, dynamic>{}), isNull);
    expect(DominoEngine.fromJson(<String, dynamic>{'p': 3}), isNull);
    expect(
      DominoEngine.fromJson(<String, dynamic>{
        'p': 2,
        's': 'nonsense',
        'h': <dynamic>[],
        'c': <dynamic>[],
      }),
      isNull,
    );
  });
}
