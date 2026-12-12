import 'dart:async';
import 'package:flutter/foundation.dart';
import 'link_protocol.dart';
import 'link_transport.dart';

/// A joined guest: the endpoint it connects from and the seat it was given.
class HubGuest {
  final String endpoint;
  final String name;
  final String? avatar;
  final int seat;
  const HubGuest(this.endpoint, this.name, this.avatar, this.seat);
}

/// Host side of a room with several guests (the four-phone game). The
/// guests use the ordinary [LinkSession]: they connect, say hello and get a
/// welcome, exactly as in the two-phone room. The hub accepts up to
/// [maxGuests] connections, gives each one the next free seat (1, 2, 3) and
/// can address every phone on its own, which is what a game with hidden
/// hands needs. The radio under it is the same [LinkTransport]; Nearby's
/// star topology allows one host with several guests.
class LinkHub extends ChangeNotifier {
  final LinkTransport transport;
  final String myName;
  final String? myAvatar;
  final int maxGuests;
  final int protocolVersion;

  LinkHub(
    this.transport, {
    required this.myName,
    this.myAvatar,
    this.maxGuests = 3,
    this.protocolVersion = kLinkProtocolVersion,
  }) {
    _sub = transport.events.listen(_onEvent);
  }

  late final StreamSubscription<LinkEvent> _sub;
  final List<HubGuest> guests = [];
  final Set<String> _linked = {}; // connected, not yet greeted
  final Set<String> _accepting = {};
  final _game = StreamController<Map<String, dynamic>>.broadcast();
  bool hosting = false;
  bool failed = false;
  bool _disposed = false;

  /// True once a guest that had joined went away.
  bool lostGuest = false;

  /// Seats whose guest dropped, by the name they had. A guest who comes back
  /// with the same name gets the same seat.
  final Map<int, String> vacant = {};

  /// Set once a game is running: then only a returning guest may take a seat.
  bool locked = false;

  bool get full => guests.length >= maxGuests;

  /// Game messages from a guest; `seat` says which one.
  Stream<Map<String, dynamic>> get gameMessages => _game.stream;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<bool> host() async {
    final ok = await transport.startHosting(myName);
    hosting = ok;
    failed = !ok;
    _changed();
    return ok;
  }

  Future<void> _send(String endpoint, LinkMessage m) =>
      transport.send(endpoint, m.encode());

  Future<void> sendTo(int seat, Map<String, dynamic> body) async {
    final g = guests.where((g) => g.seat == seat);
    if (g.isEmpty) return;
    await _send(g.first.endpoint, LinkMessage('game', body));
  }

  int? _freeSeat() {
    for (var s = 1; s <= maxGuests; s++) {
      if (!guests.any((g) => g.seat == s)) return s;
    }
    return null;
  }

  void _onEvent(LinkEvent e) {
    switch (e) {
      case ConnectionInitiated():
        if (guests.length + _accepting.length >= maxGuests &&
            !_accepting.contains(e.id)) {
          transport.reject(e.id);
        } else {
          _accepting.add(e.id);
          transport.accept(e.id);
        }
      case LinkConnected():
        _linked.add(e.id);
      case LinkFailed():
        _accepting.remove(e.id);
        _linked.remove(e.id);
      case LinkDisconnected():
        _accepting.remove(e.id);
        _linked.remove(e.id);
        final before = guests.length;
        final gone = guests.where((g) => g.endpoint == e.id).toList();
        guests.removeWhere((g) => g.endpoint == e.id);
        if (guests.length != before) {
          lostGuest = true;
          for (final g in gone) {
            vacant[g.seat] = g.name;
          }
          // Open the room again so the same friend can come back.
          if (!hosting) {
            transport.startHosting(myName).then((ok) => hosting = ok);
          }
          _changed();
        }
      case LinkData():
        _onData(e.id, LinkMessage.decode(e.bytes));
      case EndpointFound():
      case EndpointLost():
        break;
    }
  }

  void _onData(String id, LinkMessage? m) {
    if (m == null) return;
    switch (m.type) {
      case 'hello':
        if (!_linked.contains(id) || guests.any((g) => g.endpoint == id)) {
          return;
        }
        final reply = LinkMessage('welcome', {
          'ver': protocolVersion,
          'name': myName,
          if (myAvatar != null && myAvatar!.length <= kMaxAvatarChars)
            'avatar': myAvatar,
        });
        if (m.body['ver'] != protocolVersion) {
          // Tell the guest why; it shows the version message itself.
          _send(id, reply);
          return;
        }
        final name = '${m.body['name'] ?? ''}';
        final back = vacant.entries.where((v) => v.value == name);
        int? seat;
        if (back.isNotEmpty) {
          seat = back.first.key;
          vacant.remove(seat);
        } else if (!locked) {
          seat = _freeSeat();
          // A new friend took an empty seat: nobody is coming back to it.
          if (seat != null) vacant.remove(seat);
        }
        if (seat == null) {
          _accepting.remove(id);
          _linked.remove(id);
          transport.disconnect(id);
          return;
        }
        final a = m.body['avatar'];
        guests.add(
          HubGuest(id, '${m.body['name'] ?? ''}', a is String ? a : null, seat),
        );
        guests.sort((x, y) => x.seat.compareTo(y.seat));
        _accepting.remove(id);
        _send(id, reply);
        if (full) {
          transport.stopHosting();
          hosting = false;
        }
        if (guests.length == maxGuests) lostGuest = false;
        _changed();
      case 'game':
        final g = guests.where((g) => g.endpoint == id);
        if (g.isEmpty) return;
        _game.add({...m.body, 'seat': g.first.seat});
      case 'bye':
        break;
    }
  }

  Future<void> leave() async {
    for (final g in List.of(guests)) {
      await _send(g.endpoint, const LinkMessage('bye'));
      await transport.disconnect(g.endpoint);
    }
    guests.clear();
    await transport.stopHosting();
    hosting = false;
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub.cancel();
    _game.close();
    transport.shutdown();
    super.dispose();
  }
}
