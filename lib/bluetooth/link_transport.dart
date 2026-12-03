import 'dart:async';
import 'dart:typed_data';

/// Events a radio transport reports to the session layer.
sealed class LinkEvent {
  const LinkEvent();
}

class EndpointFound extends LinkEvent {
  final String id;
  final String name;
  const EndpointFound(this.id, this.name);
}

class EndpointLost extends LinkEvent {
  final String id;
  const EndpointLost(this.id);
}

/// A connection is being set up (either side). The session accepts it.
class ConnectionInitiated extends LinkEvent {
  final String id;
  final String name;
  final String token;
  const ConnectionInitiated(this.id, this.name, this.token);
}

class LinkConnected extends LinkEvent {
  final String id;
  const LinkConnected(this.id);
}

class LinkFailed extends LinkEvent {
  final String id;
  final bool rejected;
  const LinkFailed(this.id, {this.rejected = false});
}

class LinkDisconnected extends LinkEvent {
  final String id;
  const LinkDisconnected(this.id);
}

class LinkData extends LinkEvent {
  final String id;
  final Uint8List bytes;
  const LinkData(this.id, this.bytes);
}

/// Abstract radio. Real impl: Nearby Connections. Test impl: in-memory.
abstract class LinkTransport {
  Stream<LinkEvent> get events;

  /// Start advertising this phone as a room (host side).
  Future<bool> startHosting(String name);

  /// Start looking for hosts (guest side).
  Future<bool> startDiscovery(String name);

  Future<void> stopHosting();
  Future<void> stopDiscovery();

  /// Ask a discovered host to connect (guest side).
  Future<bool> connect(String myName, String endpointId);

  Future<bool> accept(String endpointId);
  Future<void> reject(String endpointId);
  Future<void> send(String endpointId, Uint8List bytes);
  Future<void> disconnect(String endpointId);
  Future<void> shutdown();
}
