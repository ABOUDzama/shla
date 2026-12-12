import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User-generated-content safety: local block list, stored reports, and the
/// one-time community-guideline acknowledgement.
///
/// Reports are written to the device so nothing is lost before a destination
/// address exists. When a mailbox is supplied, [pendingReports] is what gets
/// forwarded; nothing here invents an address or sends anywhere.
class UgcService {
  static const String _reportsKey = 'flutter.shla_ugc_reports_v1';
  static const String _blockedKey = 'flutter.shla_ugc_blocked_v1';
  static const String _guidelinesKey = 'flutter.shla_ugc_guidelines_v1';
  static const int _maxStoredReports = 500;

  static List<String> _blocked = <String>[];
  static bool _seenGuidelines = false;

  static List<String> get blocked => List.unmodifiable(_blocked);
  static bool get hasSeenGuidelines => _seenGuidelines;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _blocked = (prefs.getStringList(_blockedKey) ?? <String>[])
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toList();
    _seenGuidelines = prefs.getBool(_guidelinesKey) ?? false;
  }

  static bool isBlocked(String name) {
    final key = name.trim().toLowerCase();
    return key.isNotEmpty && _blocked.contains(key);
  }

  static Future<void> block(String name) async {
    final key = name.trim().toLowerCase();
    if (key.isEmpty || _blocked.contains(key)) return;
    _blocked = [..._blocked, key];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_blockedKey, _blocked);
  }

  static Future<void> unblock(String name) async {
    final key = name.trim().toLowerCase();
    _blocked = _blocked.where((e) => e != key).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_blockedKey, _blocked);
  }

  static Future<void> markGuidelinesSeen() async {
    _seenGuidelines = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_guidelinesKey, true);
  }

  /// Records a report about one chat message.
  static Future<void> reportMessage({
    required String roomCode,
    required String sender,
    required String messageId,
    required String text,
    String reason = 'رسالة مخالفة',
  }) async {
    await _append({
      'kind': 'message',
      'room': roomCode,
      'sender': sender,
      'messageId': messageId,
      'text': text,
      'reason': reason,
      'at': DateTime.now().toIso8601String(),
    });
  }

  /// Records a report about a player, without a specific message.
  static Future<void> reportPlayer({
    required String roomCode,
    required String player,
    String reason = 'لاعب مخالف',
  }) async {
    await _append({
      'kind': 'player',
      'room': roomCode,
      'sender': player,
      'messageId': '',
      'text': '',
      'reason': reason,
      'at': DateTime.now().toIso8601String(),
    });
  }

  static Future<void> _append(Map<String, dynamic> report) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_reportsKey) ?? <String>[];
    final list = raw.map((e) => e).toList();
    list.add(jsonEncode(report));
    while (list.length > _maxStoredReports) {
      list.removeAt(0);
    }
    await prefs.setStringList(_reportsKey, list);
    if (kDebugMode) {
      debugPrint('UGC report stored: ${report['kind']} room=${report['room']}');
    }
  }

  static Future<List<Map<String, dynamic>>> pendingReports() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_reportsKey) ?? <String>[];
    final out = <Map<String, dynamic>>[];
    for (final line in raw) {
      try {
        final decoded = jsonDecode(line);
        if (decoded is Map<String, dynamic>) out.add(decoded);
      } catch (_) {
        // A corrupt line should never take the report list down.
      }
    }
    return out;
  }

  static Future<int> reportCount() async => (await pendingReports()).length;

  static Future<void> clearReports() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_reportsKey);
  }
}
