/// Room seating for online games.
///
/// Seat 0 is the host, seat 1 the first guest. In games built for two
/// players, anyone seated beyond 1 is a spectator: with 3+ people in a
/// room, extra guests used to share the guest side and could move pieces,
/// desyncing both players.
library;

/// Resolves the caller's seat in [players] (the server-ordered room list).
///
/// Matches by socket id first; when the id is unavailable (disconnected,
/// widget tests), falls back to a unique [playerName] match, then to the
/// coarse [isHost] split.
int roomSeatFor(
  List<dynamic>? players,
  String? myId, {
  required bool isHost,
  String? playerName,
}) {
  if (players != null) {
    if (myId != null) {
      final idx = players.indexWhere((p) => p is Map && p['id'] == myId);
      if (idx >= 0) return idx;
    }
    if (playerName != null && playerName.isNotEmpty) {
      final matches = players
          .where(
            (p) =>
                p is Map &&
                (p['name'] ?? p['playerName'])?.toString() == playerName,
          )
          .length;
      if (matches == 1) {
        return players.indexWhere(
          (p) =>
              p is Map &&
              (p['name'] ?? p['playerName'])?.toString() == playerName,
        );
      }
    }
  }
  return isHost ? 0 : 1;
}
