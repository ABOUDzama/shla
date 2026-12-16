import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'link_engine.dart';
import 'link_session.dart';

/// Generic host-authoritative controller for any [LinkEngine].
/// Host: validates and applies every action, then sends each seat its own
/// view. Guest: sends action requests and renders the host's view; it never
/// changes its own state optimistically.
/// What a game screen needs from whoever runs the game on this phone: the
/// engine to read, which seat it is, and a way to act.
abstract class SeatedLinkGame<E extends LinkEngine> implements Listenable {
  E get engine;
  int get mySeat;
  bool get started;
  Future<void> act(Map<String, dynamic> action);
}

class LinkGameController<E extends LinkEngine> extends ChangeNotifier
    implements SeatedLinkGame<E> {
  final LinkSession session;
  @override
  final E engine;
  final Random rng;
  List<int>? Function()? poolOrder; // optional persisted-deck order (host)
  late final StreamSubscription<Map<String, dynamic>> _sub;
  late final StreamSubscription<void> _resumeSub;
  @override
  bool started = false;
  int _seat = 1;

  LinkGameController(this.session, this.engine, {Random? rng, this.poolOrder})
    : rng = rng ?? Random() {
    _sub = session.gameMessages.listen(_onMsg);
    // The friend came back after a drop: the host pushes the table again so
    // the guest is not left on a stale board.
    _resumeSub = session.resumed.listen((_) {
      if (session.isHost && started) _broadcast();
    });
  }

  @override
  int get mySeat => session.isHost ? 0 : _seat;
  String get myName => session.myName;
  String get peerName => session.peer?.name ?? '';

  /// Seat names: host first.
  List<String> get seatNames => session.isHost
      ? [session.myName, session.peer?.name ?? '']
      : [session.peer?.name ?? '', session.myName];

  /// Host only: begin a fresh game on both phones.
  Future<void> start() async {
    if (!session.isHost) return;
    engine.begin(rng, seatNames, poolOrder: poolOrder?.call());
    started = true;
    notifyListeners();
    await _broadcast();
  }

  Future<void> _broadcast() =>
      session.sendGame({'g': engine.id, 'a': 'view', 'view': engine.view(1)});

  /// Local player action.
  @override
  Future<void> act(Map<String, dynamic> action) async {
    if (!started) return;
    if (session.isHost) {
      if (engine.apply(0, action)) {
        notifyListeners();
      }
      await _broadcast();
    } else {
      await session.sendGame({'g': engine.id, 'a': 'act', 'act': action});
    }
  }

  void _onMsg(Map<String, dynamic> m) {
    if (m['g'] != engine.id) return;
    switch (m['a']) {
      case 'act':
        if (!session.isHost || !started) return;
        final act = m['act'];
        if (act is Map) {
          engine.apply(1, Map<String, dynamic>.from(act));
          notifyListeners();
        }
        // Always answer with the truth: resyncs a stale or illegal request.
        _broadcast();
      case 'view':
        if (session.isHost) return;
        final v = m['view'];
        if (v is Map) {
          engine.loadView(Map<String, dynamic>.from(v));
          // A host with several guests tells each phone which seat it is.
          if (m['seat'] is int) _seat = m['seat'] as int;
          started = true;
          notifyListeners();
        }
    }
  }

  @override
  void dispose() {
    _sub.cancel();
    _resumeSub.cancel();
    super.dispose();
  }
}
