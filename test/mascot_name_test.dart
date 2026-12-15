import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/mascot/mascot_controller.dart';
import 'package:shella/services/mascot_name_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await MascotNameService.reset();
  });

  test('defaults to the app name', () async {
    await MascotNameService.load();
    expect(MascotNameService.name.value, kMascotName);
  });

  test('saves a custom name and reloads it', () async {
    expect(await MascotNameService.set('  زقزوق  '), isTrue);
    expect(MascotNameService.name.value, 'زقزوق');

    // New session: the stored name comes back.
    await MascotNameService.load();
    expect(MascotNameService.name.value, 'زقزوق');
  });

  test('empty names are rejected, long names are clipped', () async {
    expect(await MascotNameService.set('   '), isFalse);
    expect(MascotNameService.name.value, kMascotName);

    await MascotNameService.set('اسم طويل جدًا جدًا جدًا');
    expect(
      MascotNameService.name.value.length,
      lessThanOrEqualTo(MascotNameService.maxLength),
    );
  });
}
