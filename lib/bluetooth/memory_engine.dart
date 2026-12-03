import 'dart:math';
import '../games/offline/memory_game.dart';
import 'link_engine.dart';

/// ذاكرة الشلة over a link: offline rules (2 players = 8 pairs on 4x4; flip
/// two cards, a match scores and you go again, a mismatch flips back after a
/// short pause and the turn passes). The host keeps the hidden faces; a
/// phone only ever receives the faces of cards that are face up or matched.
class MemoryEngine implements LinkEngine {
  @override
  String get id => 'memory';

  List<String> names = [];
  List<String> _faces = []; // host only (empty on a guest)
  List<String?> shown = []; // what both phones see: null = face down
  List<bool> matched = [];
  List<int> scores = [0, 0];
  int first = -1;
  int turn = 0;
  List<int> pending = []; // two mismatched cards waiting to flip back

  @override
  bool get over => matched.isNotEmpty && matched.every((m) => m);
  bool get busy => pending.isNotEmpty;

  /// Host-side faces, for tests only.
  List<String> get debugFaces => _faces;

  @override
  void begin(Random rng, List<String> n, {List<int>? poolOrder}) {
    names = List.of(n);
    final emojis = ([...MemoryGame.emojiPool]..shuffle(rng)).take(8).toList();
    _faces = [...emojis, ...emojis]..shuffle(rng);
    shown = List.filled(16, null);
    matched = List.filled(16, false);
    scores = [0, 0];
    first = -1;
    turn = 0;
    pending = [];
  }

  @override
  bool apply(int seat, Map<String, dynamic> a) {
    if (over) return false;
    switch (a['a']) {
      case 'flip':
        if (seat != turn || busy) return false;
        final i = a['i'];
        if (i is! int || i < 0 || i >= _faces.length) return false;
        if (shown[i] != null || matched[i]) return false;
        shown[i] = _faces[i];
        if (first < 0) {
          first = i;
          return true;
        }
        final f = first;
        first = -1;
        if (_faces[f] == _faces[i]) {
          matched[f] = true;
          matched[i] = true;
          scores[turn]++;
        } else {
          pending = [f, i];
        }
        return true;
      case 'hide':
        // Sent by the host UI after the pause; any seat may ask, only when
        // a mismatch is waiting.
        if (!busy) return false;
        for (final i in pending) {
          shown[i] = null;
        }
        pending = [];
        turn = 1 - turn;
        return true;
    }
    return false;
  }

  List<int> get winners {
    final top = scores.reduce(max);
    return [
      for (var i = 0; i < 2; i++)
        if (scores[i] == top) i,
    ];
  }

  @override
  Map<String, dynamic> view(int seat) => {
    'names': names,
    'shown': shown,
    'matched': matched,
    'scores': scores,
    'turn': turn,
    'pending': pending,
  };

  @override
  void loadView(Map<String, dynamic> v) {
    names = asNames(v['names']);
    final s = v['shown'];
    shown = s is List && s.length == 16
        ? [for (final e in s) e is String ? e : null]
        : List.filled(16, null);
    final m = v['matched'];
    matched = m is List && m.length == 16
        ? [for (final e in m) e == true]
        : List.filled(16, false);
    final sc = asInts(v['scores']);
    scores = sc.length == 2 ? sc : [0, 0];
    turn = v['turn'] == 1 ? 1 : 0;
    pending = asInts(v['pending']);
  }
}
