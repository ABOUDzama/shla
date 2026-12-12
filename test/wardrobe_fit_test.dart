import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/dressed_mascot.dart';
import 'package:shella/mascot/outfit_registry.dart';
import 'package:shella/services/outfit_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'startup restores a coat; switching to an unverified body clears it',
    () async {
      SharedPreferences.setMockInitialValues({
        'worn_outfits_v2': '{"body":"longcoat","face":"glasses"}',
      });
      await OutfitService.ensureLoaded();
      expect(OutfitService.wears('longcoat'), isTrue);
      expect(OutfitService.wears('glasses'), isTrue);
      await OutfitService.dropUnsupported('winter');
      expect(OutfitService.wears('longcoat'), isFalse);
      expect(OutfitService.wears('glasses'), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('worn_outfits_v2'), '{"face":"glasses"}');
    },
  );

  test(
    'fitted outfits have runtime rules and cannot use an unverified body',
    () async {
      await Landmarks.preload('');
      for (final id in ['longcoat', 'poncho', 'bomber']) {
        final outfit = outfitById(id)!;
        expect(outfit.supportedOn(''), isTrue);
        expect(outfit.supportedOn('winter'), isFalse);
        expect(Landmarks.rule(id)?['torso_roll'], isTrue);
        expect(Landmarks.scaleFor(id, ''), 1.0);
      }
    },
  );

  test(
    'tapping a body garment replaces the one in that slot and taps it off again',
    () async {
      SharedPreferences.setMockInitialValues({});
      await OutfitService.ensureLoaded();
      await OutfitService.wear(outfitById('poncho')!);
      expect(OutfitService.worn.value[OutfitSlot.body], 'poncho');
      await OutfitService.wear(outfitById('bomber')!);
      expect(OutfitService.worn.value[OutfitSlot.body], 'bomber');
      expect(OutfitService.wears('poncho'), isFalse);
      final prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(prefs.getString('worn_outfits_v2')!) as Map;
      expect(saved['body'], 'bomber');
      expect(saved.values, isNot(contains('poncho')));
      await OutfitService.wear(outfitById('bomber')!);
      expect(OutfitService.worn.value.containsKey(OutfitSlot.body), isFalse);
    },
  );
}
