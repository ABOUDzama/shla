import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/dressed_mascot.dart';
import 'package:shella/services/outfit_service.dart';

/// The whole-body motion has to actually move. Three frames of one character are
/// rendered through the real widget and compared: if the three images are equal,
/// the animation is one drawing shown three times and this test fails.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const frames = <String>['fr_idle1', 'fr_idle4', 'fr_party'];
  const skin = 'goat';

  for (final f in frames) {
    testWidgets('$skin $f renders', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await OutfitService.ensureLoaded();
      final key = GlobalKey();
      // Asset images decode through real async work, which the fake clock does
      // not advance; inside runAsync they actually load, so the golden holds the
      // bird instead of an empty box.
      await tester.runAsync(() async {
        await tester.pumpWidget(MaterialApp(
          home: Center(
            child: RepaintBoundary(
              key: key,
              child: DressedMascot(size: 170, frame: f, skin: skin),
            ),
          ),
        ));
        await Future<void>.delayed(const Duration(milliseconds: 400));
        await tester.pump();
      });
      await expectLater(find.byKey(key), matchesGoldenFile('goldens/$skin-$f.png'));
    });
  }

  test('the three frames are not the same picture', () {
    final files = frames.map((f) => File('test/goldens/$skin-$f.png')).toList();
    for (final f in files) {
      expect(f.existsSync(), isTrue, reason: '${f.path} missing');
    }
    final bytes = files.map((f) => f.readAsBytesSync()).toList();
    expect(bytes[0], isNot(equals(bytes[1])), reason: 'idle1 and idle4 are identical');
    expect(bytes[1], isNot(equals(bytes[2])), reason: 'idle4 and party are identical');
    expect(bytes[0], isNot(equals(bytes[2])), reason: 'idle1 and party are identical');
  });
}
