import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/dressed_mascot.dart';
import 'package:shella/mascot/mascot_skin.dart';
import 'package:shella/services/outfit_service.dart';

/// Every skin the app offers has to draw. A skin in MascotSkin.available that
/// throws or draws nothing is a choice that shows a blank bird.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final skin in MascotSkin.available) {
    testWidgets('skin $skin draws', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await OutfitService.ensureLoaded();
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: DressedMascot(size: 170, frame: 'fr_idle1', skin: skin),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull, reason: 'skin $skin threw');
    });
  }
}
