import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'link_engine.dart';
import 'link_game_controller.dart';
import 'link_hub.dart';

/// Host-authoritative game for a room of several phones. The host holds the
/// one real engine, applies every action (its own seat 0 and each guest's),
/// and sends every phone only the view its seat may see. Guests run the
/// ordinary [LinkGameController]; the seat they play comes in with the view.
class LinkHubController<E extends LinkEngine> extends ChangeNotifier
    implements SeatedLinkGame<E> {
  final LinkHub hub;
  @override
  final E engine;
  final Random rng;
  late final StreamSubscription<Map<String, dynamic>> _sub;
  @override
  bool started = false;

  LinkHubController(this.hub, this.engine, {Random? rng})
    : rng = rng ?? Random() {
    _sub = hub.gameMessages.listen(_onMsg);
    hub.addListener(_hubChanged);
  }

  int _known = 0;

  /// A guest came back: bring that phone up to date with the table.
  void _hubChanged() {
    if (started && hub.guests.length > _known) {
      _broadcast();
    }
    _known = hub.guests.length;
    notifyListeners();
  }

  @override
  int get mySeat => 0;

  /// Host first, then the guests in seat order.
  List<String> get seatNames => [
    hub.myName,
    for (final g in hub.guests) g.name,
  ];

  /// Fewest phones the game can start with (host included). A room that is
  /// not full can start once this many are in, but only when the seats are
  /// 0, 1, 2... with no gap, so every seat number the engine uses is a phone.
  int minPlayers = 4;

  bool get canStart {
    final seats = hub.guests.map((g) => g.seat).toList()..sort();
    for (var i = 0; i < seats.length; i++) {
      if (seats[i] != i + 1) return false;
    }
    return hub.guests.length + 1 >= minPlayers && hub.vacant.isEmpty;
  }

  Future<void> start() async {
    if (!canStart) return;
    engine.begin(rng, seatNames);
    started = true;
    hub.locked = true;
    notifyListeners();
    await _broadcast();
  }

  Future<void> _broadcast() async {
    for (final g in hub.guests) {
      await hub.sendTo(g.seat, {
        'g': engine.id,
        'a': 'view',
        'seat': g.seat,
        'view': engine.view(g.seat),
      });
    }
  }

  @override
  Future<void> act(Map<String, dynamic> action) async {
    if (!started) return;
    if (engine.apply(0, action)) notifyListeners();
    await _broadcast();
  }

  void _onMsg(Map<String, dynamic> m) {
    if (m['g'] != engine.id || m['a'] != 'act' || !started) return;
    final seat = m['seat'];
    final act = m['act'];
    if (seat is int && act is Map) {
      engine.apply(seat, Map<String, dynamic>.from(act));
      notifyListeners();
    }
    // Always answer with the truth: resyncs a stale or illegal request.
    _broadcast();
  }

  @override
  void dispose() {
    _sub.cancel();
    hub.removeListener(_hubChanged);
    super.dispose();
  }
}
