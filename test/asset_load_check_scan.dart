import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const List<String> kOutfits = <String>['cap', 'earmuffs', 'partyhat', 'halo', 'bandana', 'crown', 'crown2', 'tophat', 'gradcap', 'wizard', 'headphones', 'propbeanie', 'pharaoh', 'glasses', 'sunglasses', 'sunglasses2', 'sunglasses3', 'goggles', 'vr', 'eyepatch', 'moustache', 'scarf', 'scarf2', 'trailscarf', 'wingscarf', 'bowtie', 'bowtie2', 'medal', 'goldchain', 'necktie', 'shawl', 'apron', 'sash', 'hoodie', 'tuxedo', 'jersey', 'labcoat', 'longcoat', 'poncho', 'bomber', 'trench', 'parka', 'raincoat', 'puffer', 'duffel', 'abaya', 'overalls', 'bathrobe', 'gown', 'galabeya', 'wizardrobe', 'kimono', 'haori', 'lonetunic', 'cardigan', 'quilt', 'belt', 'cape', 'backpack', 'angelwings'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('layer assets load', () async {
    var ok = 0;
    final missing = <String>[];
    for (final id in kOutfits) {
      try {
        final d = await rootBundle
            .load('assets/mascot_skins/outfits/$id/layer.webp');
        if (d.lengthInBytes > 1000) {
          ok++;
        } else {
          missing.add('$id(short)');
        }
      } catch (e) {
        missing.add(id);
      }
    }
    // ignore: avoid_print
    print('LAYERS ok=$ok missing=${missing.length}');
    // ignore: avoid_print
    print('MISSING ${missing.join(",")}');
  });
}
