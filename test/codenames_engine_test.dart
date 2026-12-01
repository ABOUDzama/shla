import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shella/data/codenames_data.dart';
import 'package:shella/games/online/codenames_engine.dart';

CodenamesEngine mk([int seed = 1]) => CodenamesEngine.fresh(
  teams: [
    [2],
    [3],
  ],
  spies: [0, 1],
  wordPool: codenamesWords,
  rng: Random(seed),
);

int firstOf(CodenamesEngine e, CnKind k) => e.kinds.indexOf(k);
int firstOfNot(CodenamesEngine e, bool Function(CnKind) f) =>
    e.kinds.indexWhere(f);

void main() {
  test('board has the official 9/8/7/1 split and 25 unique words', () {
    final e = mk();
    expect(e.words.toSet().length, 25);
    int c(CnKind k) => e.kinds.where((x) => x == k).length;
    expect([c(CnKind.red), c(CnKind.blue), c(CnKind.neutral), c(CnKind.assassin)],
        [9, 8, 7, 1]);
    expect(e.team, 0);
    expect(e.phase, 'clue');
  });

  test('only the spymaster on turn may clue; one word, 0-9 or unlimited', () {
    final e = mk();
    expect(e.giveClue(1, 'بحر', 2), isNotNull, reason: 'other spymaster');
    expect(e.giveClue(2, 'بحر', 2), isNotNull, reason: 'a guesser');
    expect(e.giveClue(0, 'بحر كبير', 2), isNotNull, reason: 'two words');
    expect(e.giveClue(0, '  ', 2), isNotNull);
    expect(e.giveClue(0, 'بحر', 12), isNotNull);
    expect(e.giveClue(0, e.words.first, 1), isNotNull, reason: 'on the board');
    expect(e.giveClue(0, 'zzz', 2), isNull);
    expect(e.phase, 'guessing');
    expect(e.guessesLeft, 3);
    expect(e.giveClue(0, 'again', 1), isNotNull, reason: 'already guessing');
  });

  test('own agent continues; bystander ends the turn', () {
    final e = mk();
    e.giveClue(0, 'a', 1);
    expect(e.guess(3, firstOf(e, CnKind.red)), isNotNull, reason: 'wrong team');
    expect(e.guess(0, firstOf(e, CnKind.red)), isNotNull, reason: 'spy cannot');
    expect(e.guess(2, firstOf(e, CnKind.red)), isNull);
    expect(e.phase, 'guessing');
    expect(e.guessesLeft, 1);
    expect(e.guess(2, firstOf(e, CnKind.neutral)), isNull);
    expect(e.phase, 'clue');
    expect(e.team, 1);
    expect(e.clueWord, isNull);
  });

  test('guess count runs out after number+1', () {
    final e = mk();
    e.giveClue(0, 'a', 0); // one guess
    expect(e.guess(2, firstOf(e, CnKind.red)), isNull);
    expect(e.phase, 'clue');
    expect(e.team, 1);
  });

  test('assassin loses instantly for the guessing team', () {
    final e = mk();
    e.giveClue(0, 'a', 3);
    e.guess(2, firstOf(e, CnKind.assassin));
    expect(e.phase, 'over');
    expect(e.winner, 1);
    expect(e.assassinEnd, isTrue);
  });

  test('revealing every agent wins; an opponent agent can finish their board', () {
    final e = mk();
    e.giveClue(0, 'a', -1);
    for (var i = 0; i < 25; i++) {
      if (e.kinds[i] == CnKind.red) e.guess(2, i);
    }
    expect(e.phase, 'over');
    expect(e.winner, 0);

    final f = mk(2);
    // Reveal all but one blue agent by hand, then red touches the last one.
    final blues = [for (var i = 0; i < 25; i++) if (f.kinds[i] == CnKind.blue) i];
    for (final i in blues.take(7)) {
      f.revealed[i] = true;
    }
    f.giveClue(0, 'a', 1);
    expect(f.guess(2, blues.last), isNull);
    expect(f.phase, 'over');
    expect(f.winner, 1);
  });

  test('end turn passes play; spectators and wrong phase are rejected', () {
    final e = mk();
    expect(e.endTurn(2), isNotNull, reason: 'clue phase');
    e.giveClue(0, 'a', 2);
    expect(e.endTurn(3), isNotNull, reason: 'other team');
    expect(e.endTurn(2), isNull);
    expect(e.team, 1);
    expect(e.teamOf(9), -1);
  });

  test('the public snapshot never leaks the key before game over', () {
    final e = mk();
    e.giveClue(0, 'a', 2);
    final idx = firstOf(e, CnKind.red);
    e.guess(2, idx);
    final s = e.publicState();
    expect(s.containsKey('key'), isFalse);
    expect((s['revealed'] as Map).keys.toList(), ['$idx']);
    // Unrevealed kinds appear nowhere in the serialised snapshot.
    expect(s['revealed'].length, 1);
    final assassin = firstOf(e, CnKind.assassin);
    e.giveClue(0, 'b', 3); // may be a no-op if turn passed; force to over below
    if (e.phase != 'over') {
      e.phase = 'guessing';
      e.team = 0;
      e.guess(2, assassin);
    }
    expect(e.publicState()['key'], e.keyIndexes());
  });
}
