import 'package:shared_preferences/shared_preferences.dart';

import 'farfoush_rig.dart';

/// Which mascot skin the app should draw.
///
/// One stored id, one folder, one fallback. If nothing is stored the default
/// blue bird is drawn; if an id is stored but its art is not in the bundle, the
/// rig's image errorBuilder falls back to the default art rather than leaving a
/// blank mascot. Kept deliberately small: this is the only place a skin is
/// chosen, so a store preview and a purchased skin use the same switch.
class MascotSkin {
  static const String key = 'flutter.shla_mascot_skin_v1';

  /// Every skin that has art in the bundle. A stored id outside this set is
  /// ignored, so a stale or hand-edited pref cannot point at a missing folder.
  static const Set<String> available =
      {'ramadan', 'ember', 'winter', 'violet', 'honey', 'rose',
       'owl', 'rooster', 'peacock', 'penguin', 'duck', 'parrot', 'flamingo', 'hoopoe', 'toucan', 'hummingbird', 'fennec', 'jerboa', 'donkey', 'pelican', 'hedgehog', 'crocodile', 'chameleon', 'goat'};

  static Future<String> load() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(key) ?? '';
    return available.contains(id) ? id : '';
  }

  static Future<void> set(String id) async {
    final prefs = await SharedPreferences.getInstance();
    if (available.contains(id)) {
      await prefs.setString(key, id);
    } else {
      await prefs.remove(key);
    }
    // الشكل المختار لازم يتغير في التطبيق كله على طول، مش بعد ما يقفل
    // ويفتح: الاستوديو بيحفظ الشكل هنا، و`FarfoushRig.skin` هو اللي البيت
    // والشاشات التانية بترسمه.
    FarfoushRig.skin = available.contains(id) ? id : '';
  }
}
