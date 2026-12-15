import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/coup_logic.dart';

void main() {
  test('a started match survives a save and restore', () {
    final engine = CoupEngine(seed: 4)..startGame(<String>['أحمد', 'سارة', 'كريم']);
    final restored = CoupEngine.fromJson(engine.toJson());
    expect(restored, isNotNull);
    expect(restored!.players.length, 3);
    expect(restored.players.map((p) => p.name), engine.players.map((p) => p.name));
    expect(restored.players.map((p) => p.coins), engine.players.map((p) => p.coins));
    expect(restored.players.map((p) => p.hand.length), engine.players.map((p) => p.hand.length));
    expect(restored.phase, engine.phase);
    expect(restored.actorName, engine.actorName);
    expect(restored.deck.length, engine.deck.length);
  });

  test('an action in flight keeps its actor and action', () {
    final engine = CoupEngine(seed: 2)..startGame(<String>['أحمد', 'سارة']);
    engine.chooseAction(CoupAction.tax);
    final restored = CoupEngine.fromJson(engine.toJson());
    expect(restored, isNotNull);
    expect(restored!.action, engine.action);
    expect(restored.claimedRole, engine.claimedRole);
    expect(restored.phase, engine.phase);
  });

  test('junk and unknown roles are refused', () {
    expect(CoupEngine.fromJson(<String, dynamic>{}), isNull);
    expect(
      CoupEngine.fromJson(<String, dynamic>{
        'p': <dynamic>[
          <String, dynamic>{'n': 'أحمد', 'c': 2, 'h': <String>['nonsense'], 'r': <String>[]},
        ],
        'ph': 'action',
      }),
      isNull,
    );
  });
}
