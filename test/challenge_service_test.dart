import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/services/challenge_service.dart';
import 'package:shella/services/results_service.dart';

MatchResult r(String game, String winner) => MatchResult(
  game,
  winner,
  const <String>[],
  DateTime.now().millisecondsSinceEpoch,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('a challenge code survives the round trip', () {
    final c = Challenge(
      game: 'إكس أو',
      from: 'أحمد',
      wins: 3,
      at: 1700000000000,
      id: 'abc',
    );
    final code = ChallengeService.encode(c);
    expect(code.startsWith(ChallengeService.prefix), isTrue);
    expect(code.contains(' '), isFalse);

    final back = ChallengeService.decode(code)!;
    expect(back.game, 'إكس أو');
    expect(back.from, 'أحمد');
    expect(back.wins, 3);
    expect(back.id, 'abc');
  });

  test('messy input is still read: spaces and lowercase prefix', () {
    final code = ChallengeService.encode(
      const Challenge(game: 'كوب', from: 'سارة', wins: 1, at: 1, id: 'x'),
    );
    final messy = '  ${code.toLowerCase().substring(0, 5)}'
        '${code.substring(5)}  ';
    final back = ChallengeService.decode(messy);
    expect(back, isNotNull);
    expect(back!.game, 'كوب');
  });

  test('junk is rejected instead of crashing', () {
    expect(ChallengeService.decode(''), isNull);
    expect(ChallengeService.decode('hello'), isNull);
    expect(ChallengeService.decode('SHLA1-!!!!'), isNull);
  });

  test('wins are counted for the local player only', () {
    final results = <MatchResult>[
      r('إكس أو', 'أحمد'),
      r('إكس أو', 'لاعب 1'),
      r('إكس أو', 'سارة'),
      r('إكس أو', kBotsWinnerLabel),
      r('كوب', 'أحمد'),
    ];
    expect(ChallengeService.winsIn(results, 'إكس أو', 'أحمد'), 2);
    expect(ChallengeService.winsIn(results, 'كوب', 'أحمد'), 1);
  });

  test('the outcome names the right winner', () {
    const challenge = Challenge(
      game: 'كوب',
      from: 'سارة',
      wins: 5,
      at: 0,
      id: 'z',
    );
    expect(ChallengeService.outcome(challenge: challenge, myWins: 2), 1);
    expect(ChallengeService.outcome(challenge: challenge, myWins: 9), -1);
    expect(ChallengeService.outcome(challenge: challenge, myWins: 5), 0);
  });
}
