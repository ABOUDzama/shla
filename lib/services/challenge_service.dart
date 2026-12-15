import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'results_service.dart';

/// تحدي بين صاحبين من غير سيرفر: التحدي بيتحول لكود قصير فيه اللعبة، اسم
/// صاحب التحدي، وعدد انتصاراتُه في اللعبة دي. الطرف التاني بيلزق الكود،
/// والتطبيق بيقارن برقمه هو من سجله المحلي — فمفيش شبكة ومفيش حساب.
class Challenge {
  const Challenge({
    required this.game,
    required this.from,
    required this.wins,
    required this.at,
    required this.id,
  });

  final String game;
  final String from;
  final int wins;
  final int at;
  final String id;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'g': game,
    'n': from,
    'w': wins,
    't': at,
    'i': id,
  };

  static Challenge? fromJson(Map<String, dynamic> m) {
    try {
      return Challenge(
        game: m['g'] as String,
        from: (m['n'] as String?) ?? 'صاحبك',
        wins: (m['w'] as num).toInt(),
        at: (m['t'] as num?)?.toInt() ?? 0,
        id: (m['i'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }
}

class ChallengeService {
  ChallengeService._();

  static const String prefix = 'SHLA1-';
  static const String _incomingKey = 'challenges_in_v1';
  static const int maxIncoming = 20;

  /// كود قصير قابل للنسخ واللزق: SHLA1-<base64url>.
  static String encode(Challenge c) {
    final raw = jsonEncode(c.toJson());
    return '$prefix${base64Url.encode(utf8.encode(raw))}';
  }

  /// بيرجّع null لو الكود مش مفهوم (نص زيادة، مسافات، كود قديم…).
  static Challenge? decode(String code) {
    final clean = code.replaceAll(RegExp(r'\s+'), '');
    if (!clean.toUpperCase().startsWith(prefix)) return null;
    final body = clean.substring(prefix.length);
    try {
      final padded = body.padRight((body.length + 3) ~/ 4 * 4, '=');
      final text = utf8.decode(base64Url.decode(padded));
      final map = jsonDecode(text);
      if (map is! Map<String, dynamic>) return null;
      final c = Challenge.fromJson(map);
      if (c == null || c.game.trim().isEmpty) return null;
      return c;
    } catch (_) {
      return null;
    }
  }

  /// انتصارات اللاعب المحلي في لعبة معينة، من سجله.
  static int winsIn(List<MatchResult> results, String game, String userName) {
    var n = 0;
    for (final r in results) {
      if (r.game != game) continue;
      if (_isLocalWin(r.winner, userName)) n += 1;
    }
    return n;
  }

  static bool _isLocalWin(String winner, String userName) {
    for (final w in ResultsService.splitWinners(winner)) {
      if (w == kBotsWinnerLabel) continue;
      if (w == 'لاعب 1') return true;
      if (userName.isNotEmpty && w == userName) return true;
    }
    return false;
  }

  /// مين كسب التحدي: 1 لصاحب التحدي، -1 ليك، 0 تعادل.
  static int outcome({required Challenge challenge, required int myWins}) {
    if (challenge.wins == myWins) return 0;
    return challenge.wins > myWins ? 1 : -1;
  }

  static Future<List<Challenge>> incoming() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_incomingKey) ?? const <String>[];
      return raw
          .map((s) => Challenge.fromJson(jsonDecode(s) as Map<String, dynamic>))
          .whereType<Challenge>()
          .toList();
    } catch (e) {
      debugPrint('ChallengeService.incoming: $e');
      return <Challenge>[];
    }
  }

  static Future<void> addIncoming(Challenge c) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = await incoming();
      final next = <Challenge>[
        c,
        ...list.where((x) => x.id != c.id),
      ].take(maxIncoming).toList();
      await prefs.setStringList(
        _incomingKey,
        next.map((x) => jsonEncode(x.toJson())).toList(),
      );
    } catch (e) {
      debugPrint('ChallengeService.addIncoming: $e');
    }
  }
}
