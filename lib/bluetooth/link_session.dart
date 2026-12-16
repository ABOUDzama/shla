import 'dart:async';
import 'package:flutter/foundation.dart';
import 'link_protocol.dart';
import 'link_transport.dart';

enum LinkState {
  idle,
  hosting, // advertising, waiting for a friend
  discovering, // looking for rooms
  connecting, // connection being set up
  handshaking, // connected, exchanging hello
  ready, // both sides verified, same version
  versionMismatch,
  reconnecting, // the radio dropped; we are trying to bring the friend back
  disconnected, // lost after being ready, and the retry window is over
  failed, // could not connect / rejected
}

class LinkPeer {
  final String name;
  final String? avatar;
  const LinkPeer(this.name, this.avatar);
}

class FoundRoom {
  final String id;
  final String name;
  const FoundRoom(this.id, this.name);
}

/// Lobby state machine + message layer over a [LinkTransport].
/// Host-authoritative: exactly one guest (2 phones) in stage 0.
class LinkSession extends ChangeNotifier {
  final LinkTransport transport;
  final String myName;
  final String? myAvatar;
  final int protocolVersion;

  LinkSession(
    this.transport, {
    required this.myName,
    this.myAvatar,
    this.protocolVersion = kLinkProtocolVersion,
    this.reconnectWindow = const Duration(seconds: 30),
  }) {
    _sub = transport.events.listen(_onEvent);
  }

  late final StreamSubscription<LinkEvent> _sub;
  LinkState _state = LinkState.idle;
  LinkState get state => _state;
  bool isHost = false;
  String? peerEndpoint;
  LinkPeer? peer;
  int? peerVersion;
  final List<FoundRoom> rooms = [];
  bool _disposed = false;

  /// How long a dropped room keeps trying to come back before it gives up.
  final Duration reconnectWindow;

  /// Why the room ended, once it did: 'hostLeft' when the host said goodbye,
  /// 'lost' when the radio just dropped. Null while everything is fine.
  String? droppedReason;

  Timer? _reconnectTimer;
  String? _lastPeerName;
  bool _wasReady = false;
  int _reconnectTries = 0;

  /// Most times a dropped room is retried before it is called off. A room
  /// that keeps dropping every few seconds is not coming back.
  static const int maxReconnectTries = 8;
  final _resumed = StreamController<void>.broadcast();

  /// Fires when a dropped room is back: the host re-sends the table, the
  /// guest waits for it.
  Stream<void> get resumed => _resumed.stream;

  final _game = StreamController<Map<String, dynamic>>.broadcast();

  /// Game messages from the other phone ('game' envelopes).
  Stream<Map<String, dynamic>> get gameMessages => _game.stream;

  void _set(LinkState s) {
    if (_disposed) return;
    _state = s;
    notifyListeners();
  }

  Future<bool> host() async {
    isHost = true;
    final ok = await transport.startHosting(myName);
    _set(ok ? LinkState.hosting : LinkState.failed);
    return ok;
  }

  Future<bool> search() async {
    isHost = false;
    rooms.clear();
    final ok = await transport.startDiscovery(myName);
    _set(ok ? LinkState.discovering : LinkState.failed);
    return ok;
  }

  Future<void> join(FoundRoom r) async {
    _set(LinkState.connecting);
    final ok = await transport.connect(myName, r.id);
    if (!ok) _set(LinkState.failed);
  }

  Map<String, dynamic> _hello() => {
    'ver': protocolVersion,
    'name': myName,
    if (myAvatar != null && myAvatar!.length <= kMaxAvatarChars)
      'avatar': myAvatar,
  };

  Future<void> _send(LinkMessage m) async {
    final id = peerEndpoint;
    if (id == null) return;
    await transport.send(id, m.encode());
  }

  /// Send a game-level message to the other phone.
  Future<void> sendGame(Map<String, dynamic> body) async {
    if (_state != LinkState.ready) return;
    await _send(LinkMessage('game', body));
  }

  void _onEvent(LinkEvent e) {
    switch (e) {
      case EndpointFound():
        if (!rooms.any((r) => r.id == e.id)) {
          rooms.add(FoundRoom(e.id, e.name));
          notifyListeners();
        }
        // The friend came back: go straight to them.
        if (_state == LinkState.reconnecting &&
            !isHost &&
            (_lastPeerName == null || e.name == _lastPeerName)) {
          join(FoundRoom(e.id, e.name));
        }
      case EndpointLost():
        rooms.removeWhere((r) => r.id == e.id);
        notifyListeners();
      case ConnectionInitiated():
        // One friend only: reject extra connections while in a pair.
        if (peerEndpoint != null && peerEndpoint != e.id) {
          transport.reject(e.id);
        } else {
          peerEndpoint = e.id;
          if (_state != LinkState.ready) _set(LinkState.connecting);
          transport.accept(e.id);
        }
      case LinkConnected():
        peerEndpoint = e.id;
        _set(LinkState.handshaking);
        transport.stopDiscovery();
        transport.stopHosting();
        // Guest speaks first.
        if (!isHost) _send(LinkMessage('hello', _hello()));
      case LinkFailed():
        if (peerEndpoint == e.id) peerEndpoint = null;
        // A retry that did not land leaves the window open; try again.
        if (_state == LinkState.reconnecting) {
          _retryScan();
        } else {
          _set(LinkState.failed);
        }
      case LinkDisconnected():
        if (e.id != peerEndpoint) return;
        peerEndpoint = null;
        if (_state == LinkState.versionMismatch) return;
        // Only a room that was actually playing is worth chasing: a refusal
        // during the first handshake stays a plain failure.
        if (!_wasReady) {
          _set(LinkState.failed);
          return;
        }
        _lastPeerName = peer?.name ?? _lastPeerName;
        peer = null;
        // The host said goodbye before the radio went: no point chasing it.
        droppedReason ??= 'lost';
        if (droppedReason == 'hostLeft') {
          _stopRetry();
          _set(LinkState.disconnected);
        } else {
          _beginReconnect();
        }
      case LinkData():
        if (e.id != peerEndpoint) return;
        _onData(LinkMessage.decode(e.bytes));
    }
  }

  void _onData(LinkMessage? m) {
    if (m == null) return; // garbage ignored
    switch (m.type) {
      case 'hello': // host side
        if (!isHost) return;
        _acceptPeerHello(m, reply: true);
      case 'welcome': // guest side
        if (isHost) return;
        _acceptPeerHello(m, reply: false);
      case 'game':
        if (_state == LinkState.ready) _game.add(m.body);
      case 'bye':
        // The other phone is leaving on purpose; remember why.
        droppedReason = 'hostLeft';
        break;
    }
  }

  void _acceptPeerHello(LinkMessage m, {required bool reply}) {
    final pv = m.body['ver'];
    peerVersion = pv is int ? pv : -1;
    if (peerVersion != protocolVersion) {
      // Tell the other side why, then drop.
      if (reply) _send(LinkMessage('welcome', _hello()));
      _set(LinkState.versionMismatch);
      return;
    }
    final a = m.body['avatar'];
    peer = LinkPeer('${m.body['name'] ?? ''}', a is String ? a : null);
    if (reply) _send(LinkMessage('welcome', _hello()));
    final back = _reconnectTimer != null || _state == LinkState.reconnecting;
    _stopRetry();
    droppedReason = null;
    _wasReady = true;
    _reconnectTries = 0;
    _set(LinkState.ready);
    if (back && !_disposed) _resumed.add(null);
  }

  /// Keeps trying for [reconnectWindow] to put the two phones back together.
  void _beginReconnect() {
    _set(LinkState.reconnecting);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(reconnectWindow, () async {
      if (_disposed || _state != LinkState.reconnecting) return;
      _reconnectTimer = null;
      await transport.stopDiscovery();
      await transport.stopHosting();
      _set(LinkState.disconnected);
    });
    _retryScan();
  }

  /// Host advertises again, guest looks for the room again.
  Future<void> _retryScan() async {
    if (_disposed || _state != LinkState.reconnecting) return;
    if (_reconnectTries++ >= maxReconnectTries) {
      _stopRetry();
      await transport.stopDiscovery();
      await transport.stopHosting();
      _set(LinkState.disconnected);
      return;
    }
    if (isHost) {
      await transport.startHosting(myName);
    } else {
      await transport.startDiscovery(myName);
    }
  }

  void _stopRetry() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  /// Stops advertising and discovery while the app is not in front of the
  /// player. Scanning is foreground-only: nothing here runs in the background.
  LinkState? _pausedState;

  Future<void> pauseScanning() async {
    if (_disposed) return;
    if (_state == LinkState.hosting || _state == LinkState.discovering) {
      _pausedState = _state;
      await transport.stopDiscovery();
      await transport.stopHosting();
      _set(LinkState.idle);
    }
  }

  /// Picks scanning back up when the player returns, and only if it was on.
  Future<void> resumeScanning() async {
    final was = _pausedState;
    _pausedState = null;
    if (_disposed || was == null) return;
    if (was == LinkState.hosting) {
      await host();
    } else if (was == LinkState.discovering) {
      await search();
    }
  }

  Future<void> leave() async {
    _stopRetry();
    droppedReason = null;
    _wasReady = false;
    final id = peerEndpoint;
    if (id != null) {
      await _send(const LinkMessage('bye'));
      await transport.disconnect(id);
    }
    await transport.stopDiscovery();
    await transport.stopHosting();
    peerEndpoint = null;
    _set(LinkState.idle);
  }

  @override
  void dispose() {
    _disposed = true;
    _stopRetry();
    _sub.cancel();
    _game.close();
    _resumed.close();
    transport.shutdown();
    super.dispose();
  }
}
