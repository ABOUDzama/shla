import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/air_hockey_logic.dart';

void main() {
  AirHockeyMatch match() => AirHockeyMatch(random: Random(3));
  void run(AirHockeyMatch m, double s) {
    for (var t = 0.0; t < s && !m.over; t += 1 / 120) {
      m.step(1 / 120);
    }
  }

  test('puck starts centred, mallets stay in their own half', () {
    final m = match();
    expect(m.puckX, 50);
    m.setTarget(0, 50, 5); // try to cross the line
    m.setTarget(1, 50, 155);
    run(m, 1);
    expect(m.my[0], greaterThanOrEqualTo(AirHockeyMatch.fieldH / 2));
    expect(m.my[1], lessThanOrEqualTo(AirHockeyMatch.fieldH / 2));
  });

  test('puck into the top goal scores for seat 0, bottom for seat 1', () {
    final a = match();
    a.step(1.0); // past serve delay
    a.puckX = 50;
    a.puckY = 6;
    a.puckVx = 0;
    a.puckVy = -150;
    run(a, 0.2);
    expect(a.scores, [1, 0]);
    final b = match();
    b.step(1.0);
    b.puckX = 50;
    b.puckY = 154;
    b.puckVx = 0;
    b.puckVy = 150;
    run(b, 0.2);
    expect(b.scores, [0, 1]);
  });

  test('puck off-goal bounces off the end wall', () {
    final m = match();
    m.step(1.0);
    m.puckX = 10;
    m.puckY = 6;
    m.puckVx = 0;
    m.puckVy = -150;
    run(m, 0.2);
    expect(m.scores, [0, 0]);
    expect(m.puckVy, greaterThan(0));
  });

  test('mallet hit sends the puck away and caps speed', () {
    final m = match();
    m.step(1.0);
    m.puckX = 50;
    m.puckY = 100;
    m.puckVx = 0;
    m.puckVy = 0;
    m.mx[0] = 50;
    m.my[0] = 120;
    m.setTarget(0, 50, 90);
    run(m, 0.12);
    expect(m.puckVy, lessThan(0));
    expect(sqrt(m.puckVx * m.puckVx + m.puckVy * m.puckVy),
        lessThanOrEqualTo(AirHockeyMatch.maxPuckSpeed + 0.01));
  });

  test('first to 5 wins; time-up goes to the higher score, equal = draw', () {
    final m = match();
    m.scores[0] = 4;
    m.step(1.0);
    m.puckX = 50;
    m.puckY = 6;
    m.puckVy = -150;
    run(m, 0.2);
    expect(m.over, true);
    expect(m.winner, 0);

    final t = match();
    t.scores[1] = 2;
    t.time = AirHockeyMatch.maxSeconds;
    t.step(1.0);
    run(t, 0.1);
    expect(t.over, true);
    expect(t.winner, 1);

    final d = match();
    d.time = AirHockeyMatch.maxSeconds;
    d.step(1.0);
    run(d, 0.1);
    expect(d.over, true);
    expect(d.winner, isNull);
  });

  test('bot defends and eventually scores on an idle human', () {
    final m = match()..botSeats.add(1);
    m.mx[0] = 10; // idle human parked off to the side
    run(m, 140);
    expect(m.scores[0] + m.scores[1], greaterThan(0));
  });
}
