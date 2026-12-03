import 'package:device_info_plus/device_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

enum BtGate {
  ok,
  permissionDenied,
  permanentlyDenied,
  bluetoothOff,
  unsupported,
}

/// Platform seam so the flow can be tested headless.
abstract class BtPlatform {
  Future<int> sdkInt();
  Future<bool> request(List<Permission> p); // true when all granted
  Future<bool> anyPermanentlyDenied(List<Permission> p);
  Future<bool> bluetoothOn();
  Future<void> openAppSettings();
}

class RealBtPlatform implements BtPlatform {
  @override
  Future<int> sdkInt() async =>
      (await DeviceInfoPlugin().androidInfo).version.sdkInt;

  @override
  Future<bool> request(List<Permission> p) async {
    final r = await p.request();
    return r.values.every((s) => s.isGranted || s.isLimited);
  }

  @override
  Future<bool> anyPermanentlyDenied(List<Permission> p) async {
    for (final x in p) {
      if (await x.isPermanentlyDenied) return true;
    }
    return false;
  }

  @override
  Future<bool> bluetoothOn() async =>
      (await Permission.bluetooth.serviceStatus).isEnabled;

  @override
  Future<void> openAppSettings() => _openSettings();
}

Future<void> _openSettings() async {
  await openAppSettings();
}

/// Which runtime permissions are needed for this Android version.
/// Android 12+ (API 31+): BLUETOOTH_SCAN / ADVERTISE / CONNECT (scan is
/// declared neverForLocation so no location). API 33+: NEARBY_WIFI_DEVICES.
/// Android 11 and older (and 12 for Nearby's Wi-Fi upgrade): location.
List<Permission> requiredPermissions(int sdk) {
  final out = <Permission>[];
  if (sdk >= 31) {
    out.addAll([
      Permission.bluetoothScan,
      Permission.bluetoothAdvertise,
      Permission.bluetoothConnect,
    ]);
  }
  if (sdk <= 31) out.add(Permission.locationWhenInUse);
  if (sdk >= 33) out.add(Permission.nearbyWifiDevices);
  return out;
}

class BtPermissionFlow {
  final BtPlatform platform;
  BtPermissionFlow(this.platform);

  /// Runs before the lobby opens. Asks permissions first, then checks the
  /// Bluetooth switch (the OS toggle cannot be flipped silently).
  Future<BtGate> check() async {
    try {
      return await _check();
    } catch (_) {
      // Not Android / plugin missing: say so instead of crashing.
      return BtGate.unsupported;
    }
  }

  Future<BtGate> _check() async {
    final sdk = await platform.sdkInt();
    final perms = requiredPermissions(sdk);
    final granted = await platform.request(perms);
    if (!granted) {
      return await platform.anyPermanentlyDenied(perms)
          ? BtGate.permanentlyDenied
          : BtGate.permissionDenied;
    }
    if (!await platform.bluetoothOn()) return BtGate.bluetoothOff;
    return BtGate.ok;
  }
}
