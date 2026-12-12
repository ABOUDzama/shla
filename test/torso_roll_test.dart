import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:shella/mascot/dressed_mascot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'coat follows the measured neck-to-waist axis, not just its collar',
    () async {
      await Landmarks.preload('');
      double degrees(String frame) => torsoRollDelta('', frame) * 180 / math.pi;
      expect(degrees('base'), 0);
      expect(degrees('fl_bank'), closeTo(10.34, 0.02));
      expect(degrees('fl_recback'), closeTo(12.90, 0.02));
      expect(degrees('missing-frame'), 0);
    },
  );
}
