import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:nearby_connections/nearby_connections.dart';
import 'link_protocol.dart';
import 'link_transport.dart';

/// Real radio: Google Nearby Connections (BLE discovery, Bluetooth/Wi-Fi
/// data, no internet). Star topology: host advertises, guests discover.
/// Android only; needs Google Play services on both phones.
class NearbyTransport implements LinkTransport {
  final _c = StreamController<LinkEvent>.broadcast();
  final Nearby _n = Nearby();
  static const _strategy = Strategy.P2P_STAR;

  @override
  Stream<LinkEvent> get events => _c.stream;

  void _emit(LinkEvent e) {
    if (!_c.isClosed) _c.add(e);
  }

  void _initiated(String id, ConnectionInfo info) => _emit(
    ConnectionInitiated(id, info.endpointName, info.authenticationToken),
  );

  void _result(String id, Status s) {
    if (s == Status.CONNECTED) {
      _emit(LinkConnected(id));
    } else {
      _emit(LinkFailed(id, rejected: s == Status.REJECTED));
    }
  }

  void _gone(String id) => _emit(LinkDisconnected(id));

  @override
  Future<bool> startHosting(String name) async {
    try {
      return await _n.startAdvertising(
        name,
        _strategy,
        serviceId: kLinkServiceId,
        onConnectionInitiated: _initiated,
        onConnectionResult: _result,
        onDisconnected: _gone,
      );
    } catch (e) {
      debugPrint('Nearby startAdvertising failed: $e');
      return false;
    }
  }

  @override
  Future<bool> startDiscovery(String name) async {
    try {
      return await _n.startDiscovery(
        name,
        _strategy,
        serviceId: kLinkServiceId,
        onEndpointFound: (id, n, _) => _emit(EndpointFound(id, n)),
        onEndpointLost: (id) {
          if (id != null) _emit(EndpointLost(id));
        },
      );
    } catch (e) {
      debugPrint('Nearby startDiscovery failed: $e');
      return false;
    }
  }

  @override
  Future<void> stopHosting() async {
    try {
      await _n.stopAdvertising();
    } catch (_) {}
  }

  @override
  Future<void> stopDiscovery() async {
    try {
      await _n.stopDiscovery();
    } catch (_) {}
  }

  @override
  Future<bool> connect(String myName, String endpointId) async {
    try {
      return await _n.requestConnection(
        myName,
        endpointId,
        onConnectionInitiated: _initiated,
        onConnectionResult: _result,
        onDisconnected: _gone,
      );
    } catch (e) {
      debugPrint('Nearby requestConnection failed: $e');
      return false;
    }
  }

  @override
  Future<bool> accept(String endpointId) async {
    try {
      return await _n.acceptConnection(
        endpointId,
        onPayLoadRecieved: (id, p) {
          if (p.type == PayloadType.BYTES && p.bytes != null) {
            _emit(LinkData(id, p.bytes!));
          }
        },
      );
    } catch (e) {
      debugPrint('Nearby acceptConnection failed: $e');
      return false;
    }
  }

  @override
  Future<void> reject(String endpointId) async {
    try {
      await _n.rejectConnection(endpointId);
    } catch (_) {}
  }

  @override
  Future<void> send(String endpointId, Uint8List bytes) async {
    try {
      await _n.sendBytesPayload(endpointId, bytes);
    } catch (e) {
      debugPrint('Nearby send failed: $e');
    }
  }

  @override
  Future<void> disconnect(String endpointId) async {
    try {
      await _n.disconnectFromEndpoint(endpointId);
    } catch (_) {}
  }

  @override
  Future<void> shutdown() async {
    try {
      await _n.stopAdvertising();
      await _n.stopDiscovery();
      await _n.stopAllEndpoints();
    } catch (_) {}
    await _c.close();
  }
}
