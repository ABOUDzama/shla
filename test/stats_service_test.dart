import 'package:flutter_test/flutter_test.dart';
import 'package:shella/services/results_service.dart';
import 'package:shella/services/stats_service.dart';

MatchResult r(String game, String winner, {int minutesAgo = 0}) => MatchResult(
  game,
  winner,
  const <String>[],
  DateTime.now()
      .subtract(Duration(minutes: minutesAgo))
      .millisecondsSinceEpoch,
);

void main() {
  test('counts matches, wins, days and the favourite games', () {
    final results = <MatchResult>[
      r('إكس أو', 'أحمد'),
      r('إكس أو', 'لاعب 1', minutesAgo: 10),
      r('إكس أو', 'سارة', minutesAgo: 20),
      r('كوب', 'لاعب 1', minutesAgo: 60 * 30),
      r('كوب', kBotsWinnerLabel, minutesAgo: 60 * 30),
    ];
    final s = StatsService.compute(
      results,
      userName: 'أحمد',
      bestStreak: 9,
      streak: 2,
      coins: 120,
    );
    expect(s.matches, 5);
    expect(s.wins, 3, reason: 'two as أحمد + one as لاعب 1');
    expect(s.gamesPlayed, 2);
    expect(s.topGame, 'إكس أو');
    expect(s.topGameCount, 3);
    expect(s.topWonGame, 'إكس أو');
    expect(s.topWonCount, 2);
    expect(s.bestStreak, 9);
    expect(s.coins, 120);
    expect(s.daysPlayed, 2);
    expect(s.winRate, closeTo(0.6, 0.0001));
  });

  test('bots winning is not a local win', () {
    final s = StatsService.compute(
      <MatchResult>[r('كوب', kBotsWinnerLabel)],
      userName: 'أحمد',
      bestStreak: 0,
      streak: 0,
      coins: 0,
    );
    expect(s.matches, 1);
    expect(s.wins, 0);
    expect(s.winRate, 0);
  });

  test('empty history keeps the streak and coin numbers', () {
    final s = StatsService.compute(
      const <MatchResult>[],
      userName: 'أحمد',
      bestStreak: 4,
      streak: 1,
      coins: 55,
    );
    expect(s.matches, 0);
    expect(s.bestStreak, 4);
    expect(s.coins, 55);
    expect(s.topGame, isNull);
  });

  test('a tie label credits both winners', () {
    final s = StatsService.compute(
      <MatchResult>[r('إكس أو', 'أحمد و سارة')],
      userName: 'أحمد',
      bestStreak: 0,
      streak: 0,
      coins: 0,
    );
    expect(s.wins, 1);
  });
}
