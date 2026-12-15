import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// حفظ اللعبة في نص اللعب: كل لعبة بتدعم الاستكمال بتخزّن حالتها هنا
/// كـJSON صغير بمفتاح باسم اللعبة، والهوم بيعرض كارت «تابع من حيث وقفت»
/// لآخر لعبة محفوظة.
///
/// الخدمة عامة وقصيرة عمدًا: اللعبة اللي بتعرف تحوّل حالتها لماب هي اللي
/// بتستدعي [save]، ولو لعبة مش بتدعم الاستكمال مفيش حاجة بتتخزن عنها —
/// فمفيش كارت بيفتح لعبة من غير ما يرجّعك لنفس المكان.
class ResumeService extends ChangeNotifier {
  static final ResumeService instance = ResumeService._();
  ResumeService._();

  static const String _prefix = 'resume_v1_';
  static const String _latestKey = 'resume_latest_v1';

  /// آخر لعبة اتحفظت، عشان كارت الهوم يعرف يفتحها.
  String? _latestGame;
  int _latestAt = 0;
  bool _loaded = false;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_latestKey);
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        _latestGame = map['g'] as String?;
        _latestAt = (map['t'] as int?) ?? 0;
        // اللعبة ممكن تكون اتشالت؛ منعرضش كارت لحالة مش موجودة.
        if (_latestGame != null &&
            !prefs.containsKey('$_prefix$_latestGame')) {
          _latestGame = null;
          _latestAt = 0;
        }
      }
      _loaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('ResumeService.load failed: $e');
    }
  }

  String? get latestGame => _latestGame;
  DateTime? get latestAt => _latestAt == 0
      ? null
      : DateTime.fromMillisecondsSinceEpoch(_latestAt);
  bool get hasResume => _latestGame != null;

  /// حفظ حالة لعبة. بيرجّع false لو الحالة فاضية.
  Future<bool> save(String game, Map<String, dynamic> state) async {
    if (game.trim().isEmpty) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_prefix$game', jsonEncode(state));
      _latestGame = game;
      _latestAt = DateTime.now().millisecondsSinceEpoch;
      await prefs.setString(
        _latestKey,
        jsonEncode(<String, dynamic>{'g': game, 't': _latestAt}),
      );
      _loaded = true;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('ResumeService.save failed: $e');
      return false;
    }
  }

  /// الحالة المحفوظة للعبة، أو null لو مفيش.
  Future<Map<String, dynamic>?> loadGame(String game) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_prefix$game');
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw);
      return map is Map<String, dynamic> ? map : null;
    } catch (e) {
      debugPrint('ResumeService.loadGame failed: $e');
      return null;
    }
  }

  /// مسح حالة لعبة (خلصت أو اتلغت).
  Future<void> clear(String game) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_prefix$game');
      if (_latestGame == game) {
        _latestGame = null;
        _latestAt = 0;
        await prefs.remove(_latestKey);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('ResumeService.clear failed: $e');
    }
  }

  @visibleForTesting
  Future<void> reset() async {
    _latestGame = null;
    _latestAt = 0;
    _loaded = false;
    await load();
  }

  bool get loaded => _loaded;
}
