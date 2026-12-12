import 'package:flutter_test/flutter_test.dart';
import 'package:shella/bluetooth/fake_transport.dart';
import 'package:shella/bluetooth/link_session.dart';

/// The Play location declaration says scanning is foreground-only: it starts
/// when the player opens nearby play and stops when they leave it. These tests
/// are the proof of that sentence.
void main() {
  test('leaving the app stops discovery and returning restarts it', () async {
    final t = FakeLink().a;
    final s = LinkSession(t, myName: 'me');
    await s.search();
    expect(t.discovering, isTrue);

    await s.pauseScanning();
    expect(t.discovering, isFalse, reason: 'backgrounded app must not scan');
    expect(s.state, LinkState.idle);

    await s.resumeScanning();
    expect(t.discovering, isTrue, reason: 'returning restarts the search');
    s.dispose();
  });

  test('leaving the app stops advertising and returning restarts it', () async {
    final t = FakeLink().a;
    final s = LinkSession(t, myName: 'me');
    await s.host();
    expect(t.hosting, isTrue);

    await s.pauseScanning();
    expect(t.hosting, isFalse, reason: 'backgrounded app must not advertise');

    await s.resumeScanning();
    expect(t.hosting, isTrue);
    s.dispose();
  });

  test('resume does nothing when scanning was not on', () async {
    final t = FakeLink().a;
    final s = LinkSession(t, myName: 'me');
    await s.pauseScanning();
    await s.resumeScanning();
    expect(t.discovering, isFalse);
    expect(t.hosting, isFalse);
    s.dispose();
  });

  test('disposing the session while scanning leaves nothing running', () async {
    final t = FakeLink().a;
    final s = LinkSession(t, myName: 'me');
    await s.search();
    await s.pauseScanning();
    s.dispose();
    expect(t.discovering, isFalse);
    expect(t.hosting, isFalse);
  });
}
