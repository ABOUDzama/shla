import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/bluetooth/fake_transport.dart';
import 'package:shella/bluetooth/link_protocol.dart';
import 'package:shella/bluetooth/link_session.dart';
import 'package:shella/bluetooth/xo_link_game.dart';

Future<(LinkSession, LinkSession, FakeLink)> pair({
  int guestVersion = kLinkProtocolVersion,
  Duration window = const Duration(seconds: 30),
}) async {
  final l = FakeLink();
  final host = LinkSession(l.a, myName: 'Aboud', reconnectWindow: window);
  final guest = LinkSession(
    l.b,
    myName: 'Friend',
    protocolVersion: guestVersion,
    reconnectWindow: window,
  );
  await host.host();
  await guest.search();
  await settle();
  return (host, guest, l);
}

/// Let queued radio events drain (fake delivers via the event loop).
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  test('protocol: envelope round trip and garbage', () {
    final m = LinkMessage('game', {'x': 1});
    final d = LinkMessage.decode(m.encode())!;
    expect(d.type, 'game');
    expect(d.body['x'], 1);
    expect(d.version, kLinkProtocolVersion);
    expect(LinkMessage.decode(Uint8List.fromList(utf8.encode('nope'))), isNull);
    expect(LinkMessage.decode(Uint8List.fromList(utf8.encode('[1]'))), isNull);
  });

  test('host advertises, guest sees the room, joins, both ready', () async {
    final (host, guest, _) = await pair();
    expect(host.state, LinkState.hosting);
    expect(guest.state, LinkState.discovering);
    expect(guest.rooms.single.name, 'Aboud');
    await guest.join(guest.rooms.single);
    await settle();
    expect(host.state, LinkState.ready);
    expect(guest.state, LinkState.ready);
    expect(host.peer!.name, 'Friend');
    expect(guest.peer!.name, 'Aboud');
  });

  test('version mismatch: both sides flagged, nobody ready', () async {
    final (host, guest, _) = await pair(guestVersion: 99);
    await guest.join(guest.rooms.single);
    await settle();
    expect(host.state, LinkState.versionMismatch);
    expect(guest.state, LinkState.versionMismatch);
    expect(host.peerVersion, 99);
    expect(guest.peerVersion, kLinkProtocolVersion);
  });

  test('radio fails to start -> failed state', () async {
    final l = FakeLink()..a.failStart = true;
    final host = LinkSession(l.a, myName: 'A');
    expect(await host.host(), isFalse);
    expect(host.state, LinkState.failed);
  });

  test('connection rejected -> failed', () async {
    final (host, guest, l) = await pair();
    l.a.rejectConnections = true;
    await guest.join(guest.rooms.single);
    await settle();
    expect(guest.state, LinkState.failed);
    expect(host.state, LinkState.failed);
  });

  test('join a room that vanished -> failed', () async {
    final (host, guest, l) = await pair();
    final room = guest.rooms.single;
    l.a.hosting = false;
    await guest.join(room);
    expect(guest.state, LinkState.failed);
  });

  test('disconnect mid-game is reported on both sides', () async {
    // نافذة رجوع قصيرة: الموبايلين قفلوا خالص فمفيش حد يرد.
    final (host, guest, l) = await pair(
      window: const Duration(milliseconds: 40),
    );
    await guest.join(guest.rooms.single);
    await settle();
    l.a.kill();
    l.b.kill();
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(host.state, LinkState.disconnected);
    expect(guest.state, LinkState.disconnected);
    expect(host.droppedReason, 'lost');
  });

  test('leave() notifies the other phone', () async {
    final (host, guest, _) = await pair();
    await guest.join(guest.rooms.single);
    await settle();
    await guest.leave();
    await settle();
    expect(host.state, LinkState.disconnected);
    expect(guest.state, LinkState.idle);
  });

  test('game messages only flow when ready; garbage ignored', () async {
    final (host, guest, l) = await pair();
    final got = <Map<String, dynamic>>[];
    guest.gameMessages.listen(got.add);
    await host.sendGame({'a': 1}); // not ready: dropped
    await guest.join(guest.rooms.single);
    await settle();
    await host.sendGame({'a': 2});
    await settle();
    await l.a.send('B', Uint8List.fromList([1, 2, 3])); // garbage
    await settle();
    expect(got, [
      {'a': 2},
    ]);
  });

  test('big avatar is not sent, small avatar is', () async {
    final l = FakeLink();
    final host = LinkSession(
      l.a,
      myName: 'H',
      myAvatar: 'x' * (kMaxAvatarChars + 1),
    );
    final guest = LinkSession(l.b, myName: 'G', myAvatar: 'small');
    await host.host();
    await guest.search();
    await guest.join(guest.rooms.single);
    await settle();
    expect(guest.peer!.avatar, isNull);
    expect(host.peer!.avatar, 'small');
  });

  group('XO end to end over fake link', () {
    Future<(XoLinkGame, XoLinkGame, FakeLink)> ready() async {
      final (host, guest, l) = await pair();
      await guest.join(guest.rooms.single);
      await settle();
      final h = XoLinkGame(host);
      final g = XoLinkGame(guest);
      await h.start();
      await settle();
      return (h, g, l);
    }

    test('full game: host wins, both boards identical', () async {
      final (h, g, _) = await ready();
      expect(g.started, isTrue);
      await h.tap(0);
      await settle();
      await g.tap(3);
      await settle();
      await h.tap(1);
      await settle();
      await g.tap(4);
      await settle();
      await h.tap(2);
      await settle();
      expect(h.engine.winner, 'X');
      expect(g.engine.winner, 'X');
      expect(g.engine.board, h.engine.board);
      expect(g.engine.line, [0, 1, 2]);
    });

    test('guest cannot move out of turn or on a taken cell', () async {
      final (h, g, _) = await ready();
      await g.tap(5);
      await settle(); // host's turn: ignored locally
      expect(h.engine.board.every((c) => c == ''), isTrue);
      await h.tap(0);
      await settle();
      await g.tap(0);
      await settle(); // taken
      expect(g.engine.board[0], 'X');
      expect(h.engine.turnSeat, 1);
    });

    test(
      'forged out-of-turn move from the guest is rejected by host',
      () async {
        final (h, g, l) = await ready();
        // guest bypasses its own checks and sends a move on host's turn
        await g.session.sendGame({'g': 'xo', 'a': 'move', 'i': 4});
        await settle();
        expect(h.engine.board[4], '');
        expect(g.engine.board[4], '');
      },
    );

    test('draw and rematch', () async {
      final (h, g, _) = await ready();
      final order = [0, 1, 2, 4, 3, 5, 7, 6, 8];
      for (var i = 0; i < order.length; i++) {
        await (i % 2 == 0 ? h : g).tap(order[i]);
        await settle();
      }
      expect(h.engine.isDraw, isTrue);
      expect(g.engine.isDraw, isTrue);
      await h.start();
      await settle();
      expect(g.engine.board.every((c) => c == ''), isTrue);
      expect(g.myTurn, isFalse);
      expect(h.myTurn, isTrue);
    });
  });
}
