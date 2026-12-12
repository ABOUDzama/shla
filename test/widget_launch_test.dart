import 'package:flutter_test/flutter_test.dart';
import 'package:shella/services/widget_launch.dart';

void main() {
  group('resolveWidgetLaunch', () {
    const count = 100;

    test('random widget opens a random game', () {
      final t = resolveWidgetLaunch(Uri.parse('shla://random'), gameCount: count);
      expect(t.kind, WidgetLaunchKind.random);
      expect(t.gameIndex, isNull);
    });

    test('play widget opens the featured index', () {
      final t = resolveWidgetLaunch(
        Uri.parse('shla://play?game=7'),
        gameCount: count,
      );
      expect(t.kind, WidgetLaunchKind.game);
      expect(t.gameIndex, 7);
    });

    test('the -1 the widget sends before the first sync is not a dead tap', () {
      final t = resolveWidgetLaunch(
        Uri.parse('shla://play?game=-1'),
        gameCount: count,
      );
      expect(t.kind, WidgetLaunchKind.random);
    });

    test('missing, unparsable and out-of-range indexes fall back to random', () {
      for (final uri in [
        'shla://play',
        'shla://play?game=',
        'shla://play?game=abc',
        'shla://play?game=100',
        'shla://play?game=-5',
      ]) {
        final t = resolveWidgetLaunch(Uri.parse(uri), gameCount: count);
        expect(t.kind, WidgetLaunchKind.random, reason: uri);
      }
    });

    test('streak, board and cup just open the app', () {
      for (final uri in ['shla://streak', 'shla://board', 'shla://cup']) {
        final t = resolveWidgetLaunch(Uri.parse(uri), gameCount: count);
        expect(t.kind, WidgetLaunchKind.appOnly, reason: uri);
      }
    });

    test('nothing to open when there are no games', () {
      expect(
        resolveWidgetLaunch(Uri.parse('shla://random'), gameCount: 0).kind,
        WidgetLaunchKind.none,
      );
      expect(
        resolveWidgetLaunch(Uri.parse('shla://play?game=3'), gameCount: 0).kind,
        WidgetLaunchKind.none,
      );
    });

    test('null and unknown URIs do nothing', () {
      expect(resolveWidgetLaunch(null, gameCount: count).kind,
          WidgetLaunchKind.none);
      expect(
        resolveWidgetLaunch(Uri.parse('https://example.com/x'), gameCount: count)
            .kind,
        WidgetLaunchKind.none,
      );
    });
  });

  group('WidgetLaunchQueue', () {
    test('a cold-start URI is held and delivered once the app is ready', () {
      final q = WidgetLaunchQueue();
      final got = <Uri>[];
      q.bind(got.add);

      q.push(Uri.parse('shla://random'));
      expect(got, isEmpty, reason: 'navigator does not exist yet');
      expect(q.hasPending, isTrue, reason: 'the tap must never be dropped');

      q.markReady();
      expect(got.single.toString(), 'shla://random');
      expect(q.hasPending, isFalse);
    });

    test('binding after the URI arrived still delivers it', () {
      final q = WidgetLaunchQueue();
      q.push(Uri.parse('shla://play?game=2'));
      q.markReady();
      final got = <Uri>[];
      q.bind(got.add);
      expect(got.single.toString(), 'shla://play?game=2');
    });

    test('a warm tap is delivered immediately and only once', () {
      final q = WidgetLaunchQueue();
      final got = <Uri>[];
      q.bind(got.add);
      q.markReady();

      q.push(Uri.parse('shla://cup'));
      expect(got, hasLength(1));

      q.markReady();
      expect(got, hasLength(1), reason: 'markReady must not replay a tap');
    });

    test('null pushes are ignored', () {
      final q = WidgetLaunchQueue();
      final got = <Uri>[];
      q.bind(got.add);
      q.markReady();
      q.push(null);
      expect(got, isEmpty);
      expect(q.hasPending, isFalse);
    });
  });
}
