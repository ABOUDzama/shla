import 'dart:async';
import 'dart:typed_data';
import 'link_transport.dart';

/// In-memory radio for tests: two phones in one process.
/// `FakeLink.pair()` returns (host phone, guest phone).
class FakeLink {
  final FakeTransport a = FakeTransport('A');
  final FakeTransport b = FakeTransport('B');
  FakeLink() {
    a.other = b;
    b.other = a;
  }
}

class FakeTransport implements LinkTransport {
  final String id;
  FakeTransport(this.id);
  late FakeTransport other;
  final _c = StreamController<LinkEvent>.broadcast();

  bool hosting = false;
  bool discovering = false;
  String _name = '';
  bool connected = false;

  /// Test knobs
  bool failStart = false;
  bool rejectConnections = false;
  bool dropData = false;

  @override
  Stream<LinkEvent> get events => _c.stream;

  void _emit(LinkEvent e) {
    if (!_c.isClosed) _c.add(e);
  }

  @override
  Future<bool> startHosting(String name) async {
    if (failStart) return false;
    hosting = true;
    _name = name;
    if (other.discovering) other._emit(EndpointFound(id, name));
    return true;
  }

  @override
  Future<bool> startDiscovery(String name) async {
    if (failStart) return false;
    discovering = true;
    _name = name;
    if (other.hosting) _emit(EndpointFound(other.id, other._name));
    return true;
  }

  @override
  Future<void> stopHosting() async => hosting = false;
  @override
  Future<void> stopDiscovery() async => discovering = false;

  bool _acceptedHere = false;
  bool _acceptedThere = false;

  @override
  Future<bool> connect(String myName, String endpointId) async {
    if (!other.hosting) return false;
    _emit(ConnectionInitiated(other.id, other._name, '1234'));
    other._emit(ConnectionInitiated(id, myName, '1234'));
    return true;
  }

  void _maybeFinish() {
    if (_acceptedHere && _acceptedThere) {
      connected = other.connected = true;
      _emit(LinkConnected(other.id));
      other._emit(LinkConnected(id));
    }
  }

  @override
  Future<bool> accept(String endpointId) async {
    _acceptedHere = true;
    other._acceptedThere = true;
    if (rejectConnections || other.rejectConnections) {
      _emit(LinkFailed(other.id, rejected: true));
      other._emit(LinkFailed(id, rejected: true));
      return true;
    }
    if (_acceptedHere && other._acceptedHere) {
      _maybeFinish();
    }
    return true;
  }

  @override
  Future<void> reject(String endpointId) async {
    _emit(LinkFailed(endpointId, rejected: true));
  }

  @override
  Future<void> send(String endpointId, Uint8List bytes) async {
    if (!connected || dropData) return;
    other._emit(LinkData(id, bytes));
  }

  @override
  Future<void> disconnect(String endpointId) async {
    if (!connected) return;
    connected = other.connected = false;
    other._emit(LinkDisconnected(id));
  }

  /// Test: simulate the radio dying (out of range / Bluetooth turned off).
  void dropLink() {
    if (!connected) return;
    connected = other.connected = false;
    _emit(LinkDisconnected(other.id));
    other._emit(LinkDisconnected(id));
  }

  @override
  Future<void> shutdown() async {
    await _c.close();
  }
}
