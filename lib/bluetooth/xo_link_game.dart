import 'dart:async';
import 'package:flutter/foundation.dart';
import 'link_session.dart';
import 'xo_engine.dart';

/// XO over a [LinkSession]. Host is authoritative: it owns the engine,
/// validates every move (its own and the guest's) and broadcasts the full
/// state after each change. The guest only sends move requests and renders
/// the state it receives.
class XoLinkGame extends ChangeNotifier {
  final LinkSession session;
  final XoEngine engine = XoEngine();
  late final StreamSubscription<Map<String, dynamic>> _sub;
  bool started = false;

  XoLinkGame(this.session) {
    _sub = session.gameMessages.listen(_onMsg);
  }

  int get mySeat => session.isHost ? 0 : 1;
  String get myMark => mySeat == 0 ? 'X' : 'O';
  bool get myTurn => started && !engine.over && engine.turnSeat == mySeat;

  /// Host only: begin (or restart) a round on both phones.
  Future<void> start() async {
    if (!session.isHost) return;
    engine.reset();
    started = true;
    notifyListeners();
    await _broadcast();
  }

  Future<void> _broadcast() =>
      session.sendGame({'g': 'xo', 'a': 'state', 'state': engine.toJson()});

  /// Local tap.
  Future<void> tap(int index) async {
    if (!myTurn) return;
    if (session.isHost) {
      if (engine.play(0, index)) {
        notifyListeners();
        await _broadcast();
      }
    } else {
      // Guest waits for the host's state; no optimistic update, so the two
      // boards can never disagree.
      await session.sendGame({'g': 'xo', 'a': 'move', 'i': index});
    }
  }

  void _onMsg(Map<String, dynamic> m) {
    if (m['g'] != 'xo') return;
    switch (m['a']) {
      case 'move':
        if (!session.isHost) return;
        final i = m['i'];
        if (i is int && started && engine.play(1, i)) {
          notifyListeners();
          _broadcast();
        } else {
          // Illegal or stale: resend truth so the guest resyncs.
          _broadcast();
        }
      case 'state':
        if (session.isHost) return;
        final s = m['state'];
        if (s is Map) {
          engine.loadJson(Map<String, dynamic>.from(s));
          started = true;
          notifyListeners();
        }
    }
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
