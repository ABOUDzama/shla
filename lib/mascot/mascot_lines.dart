import 'dart:convert';

import 'package:flutter/services.dart';

/// فرفوش's speech lines, loaded from the user's own file.
///
/// The Arabic is his. This class only reads it: nothing is hardcoded and
/// nothing is rewritten here. Each trigger owns a pool; the mascot picks one at
/// random and never repeats the line it used last time for that trigger.
class MascotLines {
  const MascotLines._();

  static const String assetPath = 'assets/mascot/farfoush_lines.json';
  static Map<String, List<String>>? _pools;

  static bool get loaded => _pools != null;

  /// Reads the pools once and keeps them in memory.
  static Future<Map<String, List<String>>> load() async {
    final cached = _pools;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString(assetPath);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final triggers = json['triggers'] as Map<String, dynamic>;
    final pools = <String, List<String>>{};
    triggers.forEach((name, value) {
      pools[name] = [
        for (final line in (value as List)) line as String,
      ];
    });
    _pools = pools;
    return pools;
  }

  static List<String> pool(String trigger) => _pools?[trigger] ?? const <String>[];
}
