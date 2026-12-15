import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_widgets.dart';
import 'reminder_service.dart';
import 'streak_service.dart';

/// The exact label recorded when bots win a match. CupService counts these
/// rounds with no points; the leaderboard skips the label.
const kBotsWinnerLabel = 'البوتات كسبوا 🤖';

class MatchResult {
  final String game;
  final String winner;
  final List<String> players;
  final int at; // epoch ms
  final String id; // stable round identity
  const MatchResult(
    this.game,
    this.winner,
    this.players,
    this.at, [
    this.id = '',
  ]);

  Map<String, dynamic> toJson() => {
    'g': game,
    'w': winner,
    'p': players,
    't': at,
    'i': id,
  };

  static MatchResult? fromJson(dynamic j) {
    try {
      final m = j as Map;
      return MatchResult(
        m['g'] as String,
        m['w'] as String,
        List<String>.from(m['p'] as List),
        m['t'] as int,
        (m['i'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }
}

/// Local match history behind the الترتيب page. Pure SharedPreferences:
/// no network. Only finished matches with a winner are recorded; leaving a
/// game early, or a draw, records nothing.
class ResultsService extends ChangeNotifier {
  static final ResultsService instance = ResultsService._();
  ResultsService._();

  static const _key = 'match_results_v1';
  static const maxEntries = 300;
  static int _seq = 0;

  /// Fresh identity for one finished round. Callers create it once when a
  /// round ends; recording the same id twice is ignored (exactly once),
  /// while a quick rematch has a new id and is always counted.
  static String newRoundId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  /// Winner labels that are anonymous seats ("لاعب 2"), not profiles.
  static bool isSeat(String name) => name.startsWith('لاعب ');

  /// Game titles older builds recorded before they were normalized to the
  /// exact registry titles (QA batch 1, 2026-11-29). Records saved by those
  /// builds are rewritten on first load so history, standings and cups stay
  /// consistent instead of splitting one game into two.
  static const Map<String, String> _legacyTitles = {
    'سيجا': 'السيجة',
    '📷 حقيقي ولا AI': 'حقيقي ولا AI',
    '🔍 حقيقي ولا خدعة': 'حقيقي ولا خدعة',
    '🕵 الشيفرة': 'الشيفرة',
    '🕵️ كود نيمز': 'كود نيمز',
    '🧩 إيموجي إيه؟': 'إيموجي إيه؟',
    '🎨 الرسام المزيف': 'الرسام المزيف',
    '👻 كلمة عالحبل': 'كلمة عالحبل',
    '1️⃣ كلمة واحدة': 'كلمة واحدة',
    '١ كلمة واحدة': 'كلمة واحدة',
    '🔫 مافيا': 'مافيا',
    '🧠 ذاكرة الشلة': 'ذاكرة الشلة',
    '👉 مين فينا؟': 'مين فينا؟',
    '✋ أنا عمري ما': 'أنا عمري ما',
    '🤝 مين يعرف مين؟': 'مين يعرف مين؟',
    '🔑 كلمة السر': 'كلمة السر',
    '📜 أكمل المثل': 'أكمل المثل',
    '🤥 أقنعهم': 'أقنعهم',
    'سؤال وجواب': 'لعبة الأسئلة',
    '🕵️ الجاسوس': 'الجاسوس',
    '🚫 كلمات ممنوعة': 'كلمات ممنوعة',
    '⏱️ ثلاث جولات': 'ثلاث جولات',
    '🧳 شنطة السفر': 'شنطة السفر',
    'حقيقة أم جرأة': 'صراحة ولا جرأة',
    '🥷 أندر كافر': 'أندر كافر',
    '📶 المؤشر': 'المؤشر',
    '🗣️ مين قالها؟': 'مين قالها؟',
    '😉 الغمّاز': 'الغمّاز',
    '📖 قصة كلمة بكلمة': 'كلمة بكلمة',
    '🤔 لو خيروك': 'لو خيروك',
  };

  Future<List<MatchResult>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(_key) ?? [];
      final results = stored
          .map((s) => MatchResult.fromJson(jsonDecode(s)))
          .whereType<MatchResult>()
          .toList();
      var migrated = false;
      for (var i = 0; i < results.length; i++) {
        final fixed = _legacyTitles[results[i].game];
        if (fixed != null) {
          final r = results[i];
          results[i] = MatchResult(fixed, r.winner, r.players, r.at, r.id);
          migrated = true;
        }
      }
      if (migrated) {
        await prefs.setStringList(
          _key,
          results.map((r) => jsonEncode(r.toJson())).toList(),
        );
      }
      return results;
    } catch (e) {
      debugPrint('ResultsService.load failed: $e');
      return [];
    }
  }

  /// Returns false when ignored (blank winner or this round id already saved).
  Future<bool> recordWin({
    required String game,
    required String winner,
    List<String> players = const [],
    String? roundId,
    DateTime? now,
  }) async {
    if (winner.trim().isEmpty) return false;
    final t = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final all = await load();
    final id = roundId ?? newRoundId();
    if (all.any((r) => r.id == id)) return false;
    all.add(MatchResult(game, winner, players, t, id));
    final trimmed = all.length > maxEntries
        ? all.sublist(all.length - maxEntries)
        : all;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _key,
        trimmed.map((r) => jsonEncode(r.toJson())).toList(),
      );
    } catch (e) {
      debugPrint('ResultsService.record failed: $e');
      return false;
    }
    // Streak + home-screen widgets follow every finished round.
    unawaited(
      StreakService.instance.recordRound(
        DateTime.fromMillisecondsSinceEpoch(t),
      ),
    );
    unawaited(HomeWidgets.sync());
    // التذكير الذكي بيتظبط بعد كل ماتش: لو لعبت النهارده، الموعد بيتأجل لبكرة.
    unawaited(ReminderService.sync());
    notifyListeners();
    return true;
  }

  /// Split a recorded winner label into its individual winners. Arcade
  /// games join tied human winners with ' و ' ("A و B"); the leaderboard
  /// and the cup must credit each of them, not the joined string as one
  /// phantom player. A plain single winner comes back as a one-item list.
  static List<String> splitWinners(String winner) => winner
      .split(' و ')
      .map((w) => w.trim())
      .where((w) => w.isNotEmpty)
      .toList(growable: false);

  /// Wins per named profile, highest first (anonymous seats excluded).
  static List<MapEntry<String, int>> standings(List<MatchResult> results) {
    final wins = <String, int>{};
    for (final r in results) {
      for (final w in splitWinners(r.winner)) {
        if (isSeat(w)) continue;
        if (w == kBotsWinnerLabel) continue; // bots are not a profile
        wins[w] = (wins[w] ?? 0) + 1;
      }
    }
    final l = wins.entries.toList();
    l.sort((a, b) => b.value.compareTo(a.value));
    return l;
  }
}
