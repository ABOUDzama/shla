/// Widget taps arrive from the five Android home-screen widgets as shla://
/// URIs. Everything in this file is pure Dart (no Flutter, no navigator) so the
/// mapping can be tested without a phone.
enum WidgetLaunchKind { none, random, game, appOnly }

class WidgetLaunchTarget {
  final WidgetLaunchKind kind;
  final int? gameIndex;

  const WidgetLaunchTarget(this.kind, [this.gameIndex]);

  @override
  String toString() => 'WidgetLaunchTarget($kind, $gameIndex)';
}

/// shla://random            -> open a random game
/// shla://play?game=N       -> open game N; a missing or out-of-range N
///                             (the widget sends -1 before the first sync)
///                             falls back to a random game, never a dead tap
/// shla://streak|board|cup  -> just open the app
WidgetLaunchTarget resolveWidgetLaunch(Uri? uri, {required int gameCount}) {
  if (uri == null) return const WidgetLaunchTarget(WidgetLaunchKind.none);
  switch (uri.host) {
    case 'random':
      return gameCount > 0
          ? const WidgetLaunchTarget(WidgetLaunchKind.random)
          : const WidgetLaunchTarget(WidgetLaunchKind.none);
    case 'play':
      final i = int.tryParse(uri.queryParameters['game'] ?? '');
      if (i != null && i >= 0 && i < gameCount) {
        return WidgetLaunchTarget(WidgetLaunchKind.game, i);
      }
      return gameCount > 0
          ? const WidgetLaunchTarget(WidgetLaunchKind.random)
          : const WidgetLaunchTarget(WidgetLaunchKind.none);
    case 'streak':
    case 'board':
    case 'cup':
      return const WidgetLaunchTarget(WidgetLaunchKind.appOnly);
    default:
      return const WidgetLaunchTarget(WidgetLaunchKind.none);
  }
}

/// Holds a widget URI until the navigator exists. A tap that launches the app
/// cold arrives before the first frame, when navigatorKey.currentState is still
/// null; this queue keeps the URI and delivers it once the app is ready.
class WidgetLaunchQueue {
  Uri? _pending;
  bool _ready = false;
  void Function(Uri uri)? _deliver;

  bool get hasPending => _pending != null;
  bool get isReady => _ready;

  void bind(void Function(Uri uri) deliver) {
    _deliver = deliver;
    if (_ready) _flush();
  }

  /// Delivers the held URI only when both the app is ready and a handler is
  /// bound; until then the URI stays pending rather than being lost.
  void _flush() {
    final p = _pending;
    final deliver = _deliver;
    if (p == null || deliver == null) return;
    _pending = null;
    deliver(p);
  }

  /// Never drops a URI: if the app is not ready yet it is kept.
  void push(Uri? uri) {
    if (uri == null) return;
    if (_ready && _deliver != null) {
      _deliver!(uri);
      return;
    }
    _pending = uri;
  }

  void markReady() {
    _ready = true;
    _flush();
  }
}
