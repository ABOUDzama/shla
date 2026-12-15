

import 'pet_wallet_service.dart';
import 'results_service.dart';
import 'streak_service.dart';

/// أرقام اللاعب اللي بتغذّي البروفايل: عدد الماتشات، الانتصارات، نسبة الفوز،
/// أكتر لعبة اتلعبت، أكتر لعبة كسب فيها، أيام اللعب، وأطول سلسلة.
/// كلها بتتحسب من سجل الماتشات المحلي (ResultsService) + السلسلة، مفيش
/// شبكة ومفيش تخزين زيادة.
class PlayerStats {
  const PlayerStats({
    required this.matches,
    required this.wins,
    required this.daysPlayed,
    required this.gamesPlayed,
    required this.topGame,
    required this.topGameCount,
    required this.topWonGame,
    required this.topWonCount,
    required this.bestStreak,
    required this.coins,
    required this.streak,
  });

  final int matches;
  final int wins;
  final int daysPlayed;
  final int gamesPlayed;
  final String? topGame;
  final int topGameCount;
  final String? topWonGame;
  final int topWonCount;
  final int bestStreak;
  final int coins;
  final int streak;

  double get winRate => matches == 0 ? 0 : wins / matches;

  static const empty = PlayerStats(
    matches: 0,
    wins: 0,
    daysPlayed: 0,
    gamesPlayed: 0,
    topGame: null,
    topGameCount: 0,
    topWonGame: null,
    topWonCount: 0,
    bestStreak: 0,
    coins: 0,
    streak: 0,
  );
}

class StatsService {
  StatsService._();

  /// هل السطر ده انتصار للاعب المحلي؟ المقعد صفر بيتسجل باسم اللاعب لو
  /// عنده اسم، وغير كده «لاعب 1»، وألعاب الأركيد بتسجل الاسم برضه.
  static bool isLocalWin(String winnerLabel, String userName) {
    for (final w in ResultsService.splitWinners(winnerLabel)) {
      if (w == kBotsWinnerLabel) continue;
      if (w == 'لاعب 1') return true;
      if (userName.isNotEmpty && w == userName) return true;
    }
    return false;
  }

  static PlayerStats compute(
    List<MatchResult> results, {
    required String userName,
    required int bestStreak,
    required int streak,
    required int coins,
    DateTime? now,
  }) {
    if (results.isEmpty) {
      return PlayerStats.empty.copyWithNumbers(
        bestStreak: bestStreak,
        streak: streak,
        coins: coins,
      );
    }
    final perGame = <String, int>{};
    final winsPerGame = <String, int>{};
    final days = <String>{};
    var wins = 0;
    for (final r in results) {
      perGame[r.game] = (perGame[r.game] ?? 0) + 1;
      final at = DateTime.fromMillisecondsSinceEpoch(r.at);
      days.add(StreakService.dayKey(at));
      if (isLocalWin(r.winner, userName)) {
        wins += 1;
        winsPerGame[r.game] = (winsPerGame[r.game] ?? 0) + 1;
      }
    }
    final top = _top(perGame);
    final topWon = _top(winsPerGame);
    return PlayerStats(
      matches: results.length,
      wins: wins,
      daysPlayed: days.length,
      gamesPlayed: perGame.length,
      topGame: top?.key,
      topGameCount: top?.value ?? 0,
      topWonGame: topWon?.key,
      topWonCount: topWon?.value ?? 0,
      bestStreak: bestStreak,
      coins: coins,
      streak: streak,
    );
  }

  static MapEntry<String, int>? _top(Map<String, int> counts) {
    if (counts.isEmpty) return null;
    final list = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    return list.first;
  }

  /// الأرقام الحالية من الخدمات المحلية.
  static Future<PlayerStats> current({String userName = ''}) async {
    final results = await ResultsService.instance.load();
    await StreakService.instance.load();
    final s = StreakService.instance;
    return compute(
      results,
      userName: userName,
      bestStreak: s.best,
      streak: s.streak,
      coins: PetWalletService.coins.value,
    );
  }
}

extension on PlayerStats {
  PlayerStats copyWithNumbers({
    int? bestStreak,
    int? streak,
    int? coins,
  }) => PlayerStats(
    matches: matches,
    wins: wins,
    daysPlayed: daysPlayed,
    gamesPlayed: gamesPlayed,
    topGame: topGame,
    topGameCount: topGameCount,
    topWonGame: topWonGame,
    topWonCount: topWonCount,
    bestStreak: bestStreak ?? this.bestStreak,
    coins: coins ?? this.coins,
    streak: streak ?? this.streak,
  );
}
