import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// الباكات اللي اللاعب فتحها. شريط التقدم في صفحة الباكات بيقيس عليها،
/// فيبقى «٧ من ٢٣» حقيقي مش رقم مزوّق.
class PackProgressService {
  static const String _key = 'pack_opened_v1';

  static final ValueNotifier<Set<String>> opened =
      ValueNotifier<Set<String>>(<String>{});

  static bool _loaded = false;

  static Future<void> init() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      opened.value = (prefs.getStringList(_key) ?? <String>[]).toSet();
    } catch (_) {
      opened.value = <String>{};
    }
  }

  static bool isOpened(String id) => opened.value.contains(id);

  static int openedIn(Iterable<String> ids) =>
      ids.where(opened.value.contains).length;

  static Future<void> markOpened(String id) async {
    if (opened.value.contains(id)) return;
    opened.value = <String>{...opened.value, id};
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, opened.value.toList());
    } catch (_) {
      // التخزين مش متاح: التقدم بيفضل في الذاكرة للجلسة دي بس.
    }
  }
}
