import 'package:flutter_test/flutter_test.dart';
import 'package:shella/mascot/dressed_mascot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('landmarks load and differ per frame', () async {
    await Landmarks.preload('winter');
    for (final f in <String>['fr_idle1', 'fl_mid', 'fl_up45']) {
      final lm = Landmarks.frame('winter', f);
      // ignore: avoid_print
      print('$f -> ${lm == null ? "NULL" : lm["throat"]} '
          'delta ${landmarkDelta("winter", f, "throat")}');
    }
    // ignore: avoid_print
    print('base -> ${Landmarks.frame("", "base")}');
  });
}
