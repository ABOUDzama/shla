import 'dart:async';
import 'dart:typed_data';
import 'package:shella/bluetooth/link_transport.dart';

/// In-memory radio for one host and several guests (a star), for tests.
/// This is a simulation: it proves the hub, seats and hidden-hand logic, not
/// that Nearby Connections carries three guests on real phones.
class StarNet {
  final Map<String, StarNode> nodes = {};
  StarNode node(String id) => nodes.putIfAbsent(id, () => StarNode(this, id));
}

class StarNode implements LinkTransport {
  StarNode(this.net, this.id);
  final StarNet net;
  final String id;
  final _c = StreamController<LinkEvent>.broadcast();
  bool hosting = false;
  String name = '';

  /// Test: this phone is gone for good (app closed, walked away). It never
  /// answers discovery again, so its seat really does stay empty.
  bool dead = false;
  final Set<String> connected = {};
  final Set<String> _acceptedHere = {};

  @override
  Stream<LinkEvent> get events => _c.stream;

  void _emit(LinkEvent e) {
    if (!_c.isClosed) _c.add(e);
  }

  @override
  Future<bool> startHosting(String n) async {
    if (dead) return false;
    hosting = true;
    name = n;
    return true;
  }

  @override
  Future<bool> startDiscovery(String n) async {
    if (dead) return false;
    name = n;
    for (final h in net.nodes.values.where((x) => x.hosting)) {
      _emit(EndpointFound(h.id, h.name));
    }
    return true;
  }

  @override
  Future<void> stopHosting() async => hosting = false;
  @override
  Future<void> stopDiscovery() async {}

  @override
  Future<bool> connect(String myName, String endpointId) async {
    if (dead) return false;
    final h = net.nodes[endpointId];
    if (h == null || !h.hosting) return false;
    name = myName;
    _emit(ConnectionInitiated(h.id, h.name, '1'));
    h._emit(ConnectionInitiated(id, myName, '1'));
    return true;
  }

  @override
  Future<bool> accept(String endpointId) async {
    if (dead) return false;
    _acceptedHere.add(endpointId);
    final o = net.nodes[endpointId]!;
    if (o._acceptedHere.contains(id)) {
      connected.add(endpointId);
      o.connected.add(id);
      _emit(LinkConnected(endpointId));
      o._emit(LinkConnected(id));
    }
    return true;
  }

  @override
  Future<void> reject(String endpointId) async {
    _emit(LinkFailed(endpointId, rejected: true));
    net.nodes[endpointId]?._emit(LinkFailed(id, rejected: true));
  }

  @override
  Future<void> send(String endpointId, Uint8List bytes) async {
    if (!connected.contains(endpointId)) return;
    net.nodes[endpointId]?._emit(LinkData(id, bytes));
  }

  @override
  Future<void> disconnect(String endpointId) async {
    if (!connected.remove(endpointId)) return;
    final o = net.nodes[endpointId]!;
    o.connected.remove(id);
    o._emit(LinkDisconnected(id));
  }

  /// Test: the app on this phone closed. Unlike [drop] it never comes back.
  void gone() {
    dead = true;
    hosting = false;
    drop();
  }

  /// Test: this phone goes out of range (it may come back by itself).
  void drop() {
    for (final e in connected.toList()) {
      final o = net.nodes[e]!;
      o.connected.remove(id);
      o._emit(LinkDisconnected(id));
      _emit(LinkDisconnected(e));
    }
    connected.clear();
  }

  @override
  Future<void> shutdown() async {
    await _c.close();
  }
}
