import 'dart:math';

/// A pure, host-authoritative game. The host owns the one real instance and
/// applies every action (its own and the guest's). The guest holds a mirror
/// that is only ever loaded from [view]. Hidden information (a secret word)
/// must never appear in [view] for a seat that may not see it.
abstract class LinkEngine {
  /// Stable id used on the wire.
  String get id;

  /// Start a fresh game for these seat names (seat 0 = host).
  void begin(Random rng, List<String> names, {List<int>? poolOrder});

  /// Apply [action] from [seat]. Returns false and changes nothing when the
  /// action is illegal (wrong seat, wrong turn, stale, bad data).
  bool apply(int seat, Map<String, dynamic> action);

  /// State as [seat] is allowed to see it.
  Map<String, dynamic> view(int seat);

  /// Guest side: replace local state with the host's view.
  void loadView(Map<String, dynamic> v);

  bool get over;
}

List<String> asNames(dynamic v) =>
    v is List ? v.map((e) => '$e').toList() : <String>[];

List<int> asInts(dynamic v) =>
    v is List ? v.whereType<int>().toList() : <int>[];
