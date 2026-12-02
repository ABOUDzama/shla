import 'dart:math';

/// هوكي الشلة: table-top air hockey. Table is [fieldW] x [fieldH] units,
/// seat 0 defends the bottom goal, seat 1 the top goal. Each seat drags a
/// mallet inside its own half. First to [goalsToWin] wins; when [maxSeconds]
/// run out the higher score wins (equal = draw).
class AirHockeyMatch {
  AirHockeyMatch({Random? random}) : random = random ?? Random() {
    reset();
  }

  static const double fieldW = 100;
  static const double fieldH = 160;
  static const double goalHalf = 18;
  static const double puckR = 4.5;
  static const double malletR = 8;
  static const double maxPuckSpeed = 230;
  static const double malletSpeed = 330;
  static const double friction = 0.35; // per second velocity loss fraction
  static const int goalsToWin = 5;
  static const double maxSeconds = 150;
  static const double serveDelay = 0.9;

  static const int seats = 2;
  final Random random;
  final Set<int> botSeats = {};

  double puckX = fieldW / 2, puckY = fieldH / 2;
  double puckVx = 0, puckVy = 0;
  final List<double> mx = [fieldW / 2, fieldW / 2];
  final List<double> my = [fieldH - 24, 24];
  final List<double> mvx = [0, 0];
  final List<double> mvy = [0, 0];
  final List<double?> targetX = [null, null];
  final List<double?> targetY = [null, null];
  final List<int> scores = [0, 0];
  double time = 0;
  double _serveWait = serveDelay;
  int? lastScorer;
  int? winner;
  bool over = false;
  bool get timeUp => time >= maxSeconds;

  void reset() {
    scores[0] = scores[1] = 0;
    time = 0;
    winner = null;
    over = false;
    lastScorer = null;
    mx[0] = mx[1] = fieldW / 2;
    my[0] = fieldH - 24;
    my[1] = 24;
    _placePuck(null);
  }

  void _placePuck(int? servedAgainst) {
    puckX = fieldW / 2;
    puckY = fieldH / 2;
    puckVx = puckVy = 0;
    _serveWait = serveDelay;
    // a tiny drift toward the side that just conceded (random at kick-off) keeps rounds moving
    final side = servedAgainst ?? random.nextInt(2);
    puckVy = side == 0 ? 18 : -18;
  }

  void setTarget(int seat, double x, double y) {
    targetX[seat] = x;
    targetY[seat] = y;
  }

  void clearTarget(int seat) {
    targetX[seat] = null;
    targetY[seat] = null;
  }

  double _minY(int seat) => seat == 0 ? fieldH / 2 + malletR : malletR;
  double _maxY(int seat) => seat == 0 ? fieldH - malletR : fieldH / 2 - malletR;

  void _moveMallet(int s, double dt) {
    var tx = targetX[s], ty = targetY[s];
    if (tx == null || ty == null) {
      mvx[s] = mvy[s] = 0;
      return;
    }
    tx = tx.clamp(malletR, fieldW - malletR).toDouble();
    ty = ty.clamp(_minY(s), _maxY(s)).toDouble();
    final dx = tx - mx[s], dy = ty - my[s];
    final d = sqrt(dx * dx + dy * dy);
    final maxStep = malletSpeed * dt;
    final step = min(d, maxStep);
    if (d < 1e-6) {
      mvx[s] = mvy[s] = 0;
      return;
    }
    final nx = dx / d * step, ny = dy / d * step;
    mx[s] += nx;
    my[s] += ny;
    mvx[s] = nx / dt;
    mvy[s] = ny / dt;
  }

  void _botThink(int s, double dt) {
    final defendY = s == 0 ? fieldH - 22 : 22.0;
    final mine = s == 0 ? puckY > fieldH / 2 : puckY < fieldH / 2;
    final towardMe = s == 0 ? puckVy > 0 : puckVy < 0;
    final slow = sqrt(puckVx * puckVx + puckVy * puckVy) < 60;
    // Imperfect: aims with a small lag error, never reads the puck exactly.
    final err = sin(time * 2.1 + s) * 4;
    if (mine && (slow || !towardMe)) {
      // go behind the puck and push it toward the opponent goal
      final behind = s == 0 ? puckY + 10 : puckY - 10;
      if ((s == 0 ? my[s] > puckY : my[s] < puckY) &&
          (mx[s] - puckX).abs() < malletR + puckR + 6) {
        setTarget(s, puckX + err, puckY + (s == 0 ? -14 : 14));
      } else {
        setTarget(s, puckX + err, behind);
      }
    } else {
      final px = mine || towardMe ? puckX : fieldW / 2;
      setTarget(s, px + err, defendY);
    }
  }

  void step(double dt) {
    if (over) return;
    time += dt;
    for (final s in botSeats) {
      _botThink(s, dt);
    }
    for (var s = 0; s < 2; s++) {
      _moveMallet(s, dt);
    }
    if (_serveWait > 0) {
      _serveWait -= dt;
      if (_serveWait > 0) return;
    }
    // sub-steps keep the fast puck from tunnelling through a mallet
    const sub = 4;
    final h = dt / sub;
    for (var i = 0; i < sub; i++) {
      _stepPuck(h);
      if (over) return;
    }
    if (timeUp && !over) _finish();
  }

  void _stepPuck(double h) {
    puckX += puckVx * h;
    puckY += puckVy * h;
    final damp = max(0.0, 1 - friction * h);
    puckVx *= damp;
    puckVy *= damp;
    // side walls
    if (puckX < puckR) {
      puckX = puckR;
      puckVx = puckVx.abs();
    } else if (puckX > fieldW - puckR) {
      puckX = fieldW - puckR;
      puckVx = -puckVx.abs();
    }
    final inGoal = (puckX - fieldW / 2).abs() < goalHalf;
    // ends: goal mouth or wall
    if (puckY < puckR) {
      if (inGoal) {
        _goal(0);
        return;
      }
      puckY = puckR;
      puckVy = puckVy.abs();
    } else if (puckY > fieldH - puckR) {
      if (inGoal) {
        _goal(1);
        return;
      }
      puckY = fieldH - puckR;
      puckVy = -puckVy.abs();
    }
    for (var s = 0; s < 2; s++) {
      _collide(s);
    }
  }

  void _collide(int s) {
    final dx = puckX - mx[s], dy = puckY - my[s];
    final d = sqrt(dx * dx + dy * dy);
    final minD = puckR + malletR;
    if (d >= minD || d < 1e-6) return;
    final nx = dx / d, ny = dy / d;
    puckX = mx[s] + nx * minD;
    puckY = my[s] + ny * minD;
    // relative velocity of puck vs mallet along the normal
    final rvx = puckVx - mvx[s], rvy = puckVy - mvy[s];
    final vn = rvx * nx + rvy * ny;
    if (vn < 0) {
      puckVx -= 1.9 * vn * nx;
      puckVy -= 1.9 * vn * ny;
    }
    final sp = sqrt(puckVx * puckVx + puckVy * puckVy);
    if (sp > maxPuckSpeed) {
      puckVx *= maxPuckSpeed / sp;
      puckVy *= maxPuckSpeed / sp;
    }
  }

  void _goal(int scorer) {
    scores[scorer]++;
    lastScorer = scorer;
    if (scores[scorer] >= goalsToWin) {
      winner = scorer;
      over = true;
      return;
    }
    _placePuck(1 - scorer);
  }

  void _finish() {
    over = true;
    if (scores[0] > scores[1]) {
      winner = 0;
    } else if (scores[1] > scores[0]) {
      winner = 1;
    }
  }
}
