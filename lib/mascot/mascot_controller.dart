import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'mascot_lines.dart';

/// The mascot's name, used wherever فرفوش speaks or is named in the UI.
const String kMascotName = 'فرفوش';

/// فرفوش's states. Each one maps to one exported animation.
enum MascotState {
  idle,
  happy,
  excited,
  sad,
  sleepy,
  thinking,
  bounce,
  sag,
  pop,
  tilt,
  lean,
}

extension MascotStateAnim on MascotState {
  String get anim {
    switch (this) {
      case MascotState.idle:
        return 'idle';
      case MascotState.happy:
        return 'laugh';
      case MascotState.excited:
        return 'celebrate';
      case MascotState.sad:
        return 'shy';
      case MascotState.sleepy:
        return 'sleep';
      case MascotState.thinking:
        return 'look_left';
      case MascotState.bounce:
        return 'bounce';
      case MascotState.sag:
        return 'sag';
      case MascotState.pop:
        return 'pop';
      case MascotState.tilt:
        return 'tilt';
      case MascotState.lean:
        return 'lean';
    }
  }

  /// How long the state holds before the mascot settles back to idle.
  Duration get hold {
    switch (this) {
      case MascotState.idle:
        return Duration.zero;
      case MascotState.happy:
        return const Duration(milliseconds: 2400);
      case MascotState.excited:
        return const Duration(milliseconds: 3000);
      case MascotState.sad:
        return const Duration(milliseconds: 2800);
      case MascotState.sleepy:
        return const Duration(milliseconds: 4000);
      case MascotState.thinking:
        return const Duration(milliseconds: 2600);
      case MascotState.bounce:
        return const Duration(milliseconds: 2000);
      case MascotState.sag:
        return const Duration(milliseconds: 3300);
      case MascotState.pop:
        return const Duration(milliseconds: 1200);
      case MascotState.tilt:
        return const Duration(milliseconds: 1800);
      case MascotState.lean:
        return const Duration(milliseconds: 2700);
    }
  }
}

/// Owns the mascot's current state, how long it holds, and its line.
///
/// One state at a time. A new trigger replaces the current state instead of
/// queueing behind it, so a fast series of taps can never build a backlog.
class MascotController extends ChangeNotifier {
  MascotController._();

  static final MascotController instance = MascotController._();

  MascotState _state = MascotState.idle;
  String? _line;
  String? _trigger;
  Timer? _timer;
  final Random _rng = Random();
  final Map<String, String> _lastLine = <String, String>{};

  MascotState get state => _state;
  String? get line => _line;
  String? get trigger => _trigger;

  /// Moves to [next], holds it for its own duration, then settles to idle.
  Future<void> _ensureLines() async {
    if (!MascotLines.loaded) await MascotLines.load();
  }

  void pulse(MascotState next, {String? trigger}) {
    _timer?.cancel();
    _trigger = trigger;
    _line = trigger == null ? null : _pick(trigger);
    if (trigger != null && !MascotLines.loaded) {
      _ensureLines().then((_) {
        if (_trigger == trigger && _line == null) {
          _line = _pick(trigger);
          notifyListeners();
        }
      });
    }
    _state = next;
    notifyListeners();
    if (next == MascotState.idle) return;
    _timer = Timer(next.hold, toIdle);
  }

  /// Holds a state until something else moves it (used while waiting).
  void hold(MascotState next, {String? trigger}) {
    _timer?.cancel();
    _trigger = trigger;
    _line = trigger == null ? null : _pick(trigger);
    if (trigger != null && !MascotLines.loaded) {
      _ensureLines().then((_) {
        if (_trigger == trigger && _line == null) {
          _line = _pick(trigger);
          notifyListeners();
        }
      });
    }
    _state = next;
    notifyListeners();
  }

  void toIdle() {
    _timer?.cancel();
    if (_state == MascotState.idle && _line == null) return;
    _state = MascotState.idle;
    _line = null;
    _trigger = null;
    notifyListeners();
  }

  String? _pick(String trigger) {
    final pool = MascotLines.pool(trigger);
    if (pool.isEmpty) return null;
    if (pool.length == 1) return pool.first;
    final last = _lastLine[trigger];
    String choice;
    var guard = 0;
    do {
      choice = pool[_rng.nextInt(pool.length)];
      guard++;
    } while (choice == last && guard < 12);
    _lastLine[trigger] = choice;
    return choice;
  }

  // ---- triggers -----------------------------------------------------------
  /// Opening the app: first ever open, or a return.
  void onAppOpen({required bool first}) => pulse(
        MascotState.happy,
        trigger: first ? 'app_open_first' : 'app_open_again',
      );

  void onRoundStart() => pulse(MascotState.excited, trigger: 'round_start');

  void onWin() => pulse(MascotState.excited, trigger: 'win');

  void onLoss() => pulse(MascotState.sad, trigger: 'lose');

  void onDraw() => pulse(MascotState.thinking, trigger: 'draw');

  /// Waiting on the other players: thinking, held until the round moves on.
  void onWaiting() => hold(MascotState.thinking, trigger: 'waiting_for_players');

  /// Waiting long enough to say so.
  void onLongWait() => pulse(MascotState.sleepy, trigger: 'long_wait');

  /// Back after a while away: sleepy for a beat, then pleased to see you.
  void onBackAfterAbsence() {
    pulse(MascotState.sleepy, trigger: 'back_after_absence');
    _timer?.cancel();
    _timer = Timer(MascotState.sleepy.hold, () {
      pulse(MascotState.happy, trigger: 'back_after_absence');
    });
  }

  /// Nothing happening for a while on the home screen: sleepy sag.
  void onIdleNudge() => pulse(MascotState.sag, trigger: 'idle_nudge');

  /// السلسلة اليومية شغالة: فرفوش يفرح مع اللاعب.
  void onStreakAlive() => pulse(MascotState.happy, trigger: 'streak_alive');

  /// السلسلة اتقطعت: فرفوش يزعل.
  void onStreakBroken() => pulse(MascotState.sad, trigger: 'streak_broken');

  void onFriendJoined() => pulse(MascotState.happy, trigger: 'friend_joined');

  /// إجابة صح في أي لعبة: نطة فرح.
  void onCorrect() => pulse(MascotState.bounce, trigger: 'correct');

  /// إجابة غلط: هبوط هادي، مش رجّة.
  void onWrong() => pulse(MascotState.sag, trigger: 'wrong');

  /// أي إجابة، بتتنادى من الصوت: النجاح نطة والغلط هبوط.
  void onAnswer({required bool correct}) => correct ? onCorrect() : onWrong();

  /// لمسة على فرفوش: ظهور مفاجئ خفيف.
  void onTapHello() => pulse(MascotState.pop, trigger: 'tap_hello');

  /// ميل لطيف من غير لفة.
  void onGreetLean() => pulse(MascotState.lean, trigger: 'greet_lean');

  /// تفكير هادي: ميل دماغ أوضح من look_left.
  void onPonder() => pulse(MascotState.tilt, trigger: 'ponder');

  /// A finished match. [localWon] is the local player's outcome.
  void matchOver({required bool localWon, bool draw = false}) =>
      draw ? onDraw() : (localWon ? onWin() : onLoss());

  @visibleForTesting
  void reset() {
    _timer?.cancel();
    _state = MascotState.idle;
    _line = null;
    _trigger = null;
    _lastLine.clear();
  }
}
