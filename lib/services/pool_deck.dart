import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Persistent "what has already been shown" deck for every game that draws
/// questions, cards or words from a fixed pool.
///
/// The user's rule: closing and reopening the app must not bring back
/// questions he has already seen. So the drawn indices are kept in
/// SharedPreferences per pool and survive a restart. When a pool runs out the
/// deck resets, but the last [recentGuard] items stay out of the first draws of
/// the new cycle so nothing comes back immediately.
class PoolDeck {
  PoolDeck({
    required this.key,
    required this.size,
    this.recentGuard = 3,
    Random? random,
  }) : _random = random ?? Random();

  /// Stable, app-wide unique name for the pool, e.g. `would_rather.questions`.
  final String key;
  final int size;
  final int recentGuard;
  final Random _random;

  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  /// Test hook: forget the cached prefs instance (a "fresh app start").
  static void resetCache() => _prefs = null;

  String get _storageKey => 'pool_seen.$key';

  /// The tail kept out of the new cycle. Scaled down for small pools so a
  /// short pool still gets a usefully long cycle.
  int get guard {
    final scaled = (size / 4).floor();
    final g = recentGuard < scaled ? recentGuard : scaled;
    return g.clamp(0, size > 0 ? size - 1 : 0);
  }

  List<int> _read() {
    final raw = _prefs?.getString(_storageKey);
    if (raw == null || raw.isEmpty) return <int>[];
    try {
      final list = (jsonDecode(raw) as List).cast<num>().map((n) => n.toInt());
      return list.where((i) => i >= 0 && i < size).toList();
    } catch (_) {
      return <int>[];
    }
  }

  void _write(List<int> seen) {
    _prefs?.setString(_storageKey, jsonEncode(seen));
  }

  /// The next index to show. Never repeats an index until the pool is
  /// exhausted; after a reset the last few stay out of the first draws.
  int next() {
    if (size <= 0) return 0;
    var seen = _read();

    if (seen.length >= size) {
      seen = guard == 0 ? <int>[] : seen.sublist(seen.length - guard);
    }

    final free = [
      for (var i = 0; i < size; i++)
        if (!seen.contains(i)) i,
    ];
    if (free.isEmpty) {
      // Defensive: identical to a full reset.
      seen = <int>[];
      free.addAll(List<int>.generate(size, (i) => i));
    }
    final pick = free[_random.nextInt(free.length)];
    seen.add(pick);
    _write(seen);
    return pick;
  }

  /// A whole session's order of [count] indices, taken from the persistent
  /// deck so a reopened app continues where the last session stopped.
  List<int> takeOrder(int count) {
    final out = <int>[];
    for (var i = 0; i < count; i++) {
      out.add(next());
    }
    return out;
  }

  /// How many items of the current cycle are still unseen.
  int get remaining {
    if (size <= 0) return 0;
    return size - _read().length;
  }

  /// Forgets the deck (tests, or a deliberate "start fresh").
  static Future<void> forget(String key) async {
    await _prefs?.remove('pool_seen.$key');
  }
}
