import 'dart:math';

/// حركة في حجر ورقة مقص.
enum RpsMove { rock, paper, scissors }

extension RpsMoveX on RpsMove {
  String get label => switch (this) {
    RpsMove.rock => 'حجر',
    RpsMove.paper => 'ورقة',
    RpsMove.scissors => 'مقص',
  };

  String get emoji => switch (this) {
    RpsMove.rock => '🪨',
    RpsMove.paper => '📄',
    RpsMove.scissors => '✂️',
  };
}

/// نتيجة الجولة: 1 للاعب، -1 للخصم، 0 تعادل.
int rpsResult(RpsMove player, RpsMove other) {
  if (player == other) return 0;
  final wins = switch (player) {
    RpsMove.rock => other == RpsMove.scissors,
    RpsMove.paper => other == RpsMove.rock,
    RpsMove.scissors => other == RpsMove.paper,
  };
  return wins ? 1 : -1;
}

/// مباراة أفضل من [target] جولات: الجولات المتعادلة مش بتتحسب لحد.
class RpsMatch {
  RpsMatch({this.target = 3});

  final int target;
  int playerWins = 0;
  int otherWins = 0;
  int rounds = 0;

  bool get isOver => playerWins >= target || otherWins >= target;
  bool get playerWon => playerWins >= target;

  /// بيسجل جولة ويرجّع نتيجتها (1/-1/0). بعد نهاية المباراة مش بيسجل.
  int play(RpsMove player, RpsMove other) {
    if (isOver) return 0;
    rounds += 1;
    final r = rpsResult(player, other);
    if (r > 0) playerWins += 1;
    if (r < 0) otherWins += 1;
    return r;
  }

  void reset() {
    playerWins = 0;
    otherWins = 0;
    rounds = 0;
  }
}

/// اختيار الخصم: عشوائي بس مش بيرد نفس حركة اللاعب كل مرة.
RpsMove botMove(Random random, {RpsMove? avoid}) {
  final all = RpsMove.values;
  final pick = all[random.nextInt(all.length)];
  if (avoid != null && pick == avoid && random.nextBool()) {
    return all[(pick.index + 1) % all.length];
  }
  return pick;
}
