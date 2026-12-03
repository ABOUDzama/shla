@Timeout(Duration(minutes: 5))
library;

import 'package:flutter_test/flutter_test.dart';

import 'live_guest_runner.dart';

/// LIVE pass, GUEST seat 3, for the game in --dart-define=GAME.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('GUEST 3: live game play-through vs real host',
      (tester) => runLiveGuest(tester, seat: 3));
}
