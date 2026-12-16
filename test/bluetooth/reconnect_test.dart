import 'package:flutter_test/flutter_test.dart';
import 'package:shella/bluetooth/fake_transport.dart';
import 'package:shella/bluetooth/link_session.dart';
import 'package:shella/bluetooth/link_protocol.dart';

/// Let queued radio events drain (the fake delivers via the event loop).
Future<void> settle([int ms = 40]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

Future<(LinkSession, LinkSession, FakeLink)> ready({
  Duration window = const Duration(seconds: 30),
}) async {
  final l = FakeLink();
  final host = LinkSession(l.a, myName: 'Aboud', reconnectWindow: window);
  final guest = LinkSession(l.b, myName: 'Friend', reconnectWindow: window);
  await host.host();
  await guest.search();
  await settle();
  await guest.join(guest.rooms.single);
  await settle();
  expect(host.state, LinkState.ready);
  expect(guest.state, LinkState.ready);
  return (host, guest, l);
}

void main() {
  test('الخط قطع: الاتنين بيرجعوا لوحدهم من غير ما اللاعب يعمل حاجة', () async {
    final (host, guest, l) = await ready();
    var hostResumed = 0;
    var guestResumed = 0;
    host.resumed.listen((_) => hostResumed++);
    guest.resumed.listen((_) => guestResumed++);

    l.a.dropLink();
    await settle(120);
    expect(host.state, LinkState.ready);
    expect(guest.state, LinkState.ready);
    expect(host.peer?.name, 'Friend');
    expect(guest.peer?.name, 'Aboud');
    expect(hostResumed, 1);
    expect(guestResumed, 1);
    expect(host.droppedReason, isNull);
    host.dispose();
    guest.dispose();
  });

  test('الهوست خرج: الغرفة بتقفل بسبب واضح ومفيش محاولة رجوع', () async {
    final (host, guest, _) = await ready();
    await host.leave();
    await settle();
    expect(guest.state, LinkState.disconnected);
    expect(guest.droppedReason, 'hostLeft');
    host.dispose();
    guest.dispose();
  });

  test('مفيش رجوع في الوقت: الشاشة بتقول الاتصال اتقطع', () async {
    final l = FakeLink();
    final host = LinkSession(
      l.a,
      myName: 'Aboud',
      reconnectWindow: const Duration(milliseconds: 80),
    );
    final guest = LinkSession(
      l.b,
      myName: 'Friend',
      reconnectWindow: const Duration(milliseconds: 80),
    );
    await host.host();
    await guest.search();
    await settle();
    await guest.join(guest.rooms.single);
    await settle();
    expect(guest.state, LinkState.ready);

    // الهوست بيقفل خالص، فمفيش حد يرد على البحث تاني.
    l.a.dropLink();
    host.dispose();
    await settle(250);
    expect(guest.state, LinkState.disconnected);
    expect(guest.droppedReason, 'lost');
    guest.dispose();
  });

  test('الجيم بيرجع يتزامن بعد الرجوع: الهوست بيبعت الطاولة تاني', () async {
    final l = FakeLink();
    final host = LinkSession(l.a, myName: 'Aboud');
    final guest = LinkSession(l.b, myName: 'Friend');
    await host.host();
    await guest.search();
    await settle();
    await guest.join(guest.rooms.single);
    await settle();

    var viewsOnGuest = 0;
    guest.gameMessages.listen((m) {
      if (m['a'] == 'view') viewsOnGuest++;
    });
    var sent = 0;
    host.resumed.listen((_) {
      sent++;
      host.sendGame({
        'a': 'view',
        'view': {'n': 1},
      });
    });

    l.a.dropLink();
    await settle(120);
    expect(host.state, LinkState.ready);
    expect(sent, 1);
    await settle();
    expect(viewsOnGuest, greaterThanOrEqualTo(1));
    host.dispose();
    guest.dispose();
  });

  test('بروتوكول: النسخة القديمة لسه بترفض', () async {
    final l = FakeLink();
    final host = LinkSession(l.a, myName: 'Aboud');
    final guest = LinkSession(
      l.b,
      myName: 'Friend',
      protocolVersion: kLinkProtocolVersion - 1,
    );
    await host.host();
    await guest.search();
    await settle();
    await guest.join(guest.rooms.single);
    await settle();
    expect(guest.state, LinkState.versionMismatch);
    host.dispose();
    guest.dispose();
  });
}
