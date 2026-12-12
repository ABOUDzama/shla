import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'pack_model.dart';

/// الباكات اللي المستخدم عملها بنفسه. بتتحفظ في الجهاز، وبتتقرأ قبل ما
/// سجل الباكات يتبني، فبتظهر جنب باكات التطبيق عادي.
class UserPacks {
  static const String _key = 'user_packs_v1';

  static List<ContentPack> _packs = const <ContentPack>[];

  static List<ContentPack> get packs => List<ContentPack>.unmodifiable(_packs);

  static bool get isLoaded => _loaded;
  static bool _loaded = false;

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? const <String>[];
    final out = <ContentPack>[];
    for (final line in raw) {
      try {
        final j = jsonDecode(line) as Map<String, dynamic>;
        final items = (j['items'] as List<dynamic>)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        if (items.isEmpty) continue;
        out.add(ContentPack(
          id: j['id'] as String,
          gameId: j['gameId'] as String,
          gameTitle: j['gameTitle'] as String,
          name: j['name'] as String,
          icon: (j['icon'] as String?) ?? '⭐',
          level: (j['level'] as String?) ?? 'مختلط',
          items: items,
        ));
      } catch (_) {
        // سطر بايظ مايوقفش التطبيق: بنتخطاه
      }
    }
    _packs = out;
    _loaded = true;
  }

  static String _encode(ContentPack p) => jsonEncode(<String, dynamic>{
        'id': p.id,
        'gameId': p.gameId,
        'gameTitle': p.gameTitle,
        'name': p.name,
        'icon': p.icon,
        'level': p.level,
        'items': p.items,
      });

  static Future<void> _flush(List<ContentPack> next) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, next.map(_encode).toList());
    _packs = next;
    _loaded = true;
  }

  /// باك أسئلة من عند المستخدم: كل سطر "سؤال | إجابة".
  static Future<ContentPack> addQuizPack({
    required String name,
    required String rawLines,
    String icon = '✍️',
    String level = 'مختلط',
  }) async {
    final items = <Map<String, dynamic>>[];
    for (final line in rawLines.split('\n')) {
      final t = line.trim();
      if (t.isEmpty) continue;
      final sep = t.contains('|') ? '|' : (t.contains('؟') ? null : null);
      if (sep == null) continue;
      final parts = t.split(sep);
      if (parts.length < 2) continue;
      final q = parts[0].trim();
      final a = parts.sublist(1).join(sep).trim();
      if (q.isEmpty || a.isEmpty) continue;
      items.add(<String, dynamic>{'question': q, 'answer': a, 'icon': icon});
    }
    if (items.isEmpty) {
      throw ArgumentError('مفيش سؤال فيه إجابة');
    }
    final id = 'user_quiz_${DateTime.now().millisecondsSinceEpoch}';
    final pack = ContentPack(
      id: id,
      gameId: 'quiz_game',
      gameTitle: 'لعبة الأسئلة',
      name: name.trim().isEmpty ? 'باك من عندك' : name.trim(),
      icon: icon,
      level: level,
      items: items,
    );
    await _flush(<ContentPack>[..._packs, pack]);
    return pack;
  }

  /// باك من سطور: كل سطر عنصر واحد. للعب اللي بتاخد كلمة أو سؤال لوحده.
  static Future<ContentPack> addLinePack({
    required String gameId,
    required String gameTitle,
    required String itemKey,
    required String name,
    required String rawLines,
    String icon = '✍️',
  }) async {
    final items = <Map<String, dynamic>>[];
    for (final line in rawLines.split('\n')) {
      final t = line.trim();
      if (t.isEmpty) continue;
      items.add(<String, dynamic>{itemKey: t});
    }
    if (items.isEmpty) throw ArgumentError('مفيش عناصر');
    final pack = ContentPack(
      id: 'user_${gameId}_${DateTime.now().millisecondsSinceEpoch}',
      gameId: gameId,
      gameTitle: gameTitle,
      name: name.trim().isEmpty ? 'باك من عندك' : name.trim(),
      icon: icon,
      level: 'مختلط',
      items: items,
    );
    await _flush(<ContentPack>[..._packs, pack]);
    return pack;
  }

  /// باك أزواج: كل سطر "يسار | يمين". للمؤشر (wavelength).
  static Future<ContentPack> addPairPack({
    required String name,
    required String rawLines,
    String gameId = 'wavelength',
    String gameTitle = 'المؤشر',
    String icon = '🎯',
  }) async {
    final items = <Map<String, dynamic>>[];
    for (final line in rawLines.split('\n')) {
      final t = line.trim();
      if (t.isEmpty || !t.contains('|')) continue;
      final parts = t.split('|');
      final l = parts[0].trim();
      final r = parts.sublist(1).join('|').trim();
      if (l.isEmpty || r.isEmpty) continue;
      items.add(<String, dynamic>{'left': l, 'right': r});
    }
    if (items.isEmpty) throw ArgumentError('مفيش أزواج');
    final pack = ContentPack(
      id: 'user_${gameId}_${DateTime.now().millisecondsSinceEpoch}',
      gameId: gameId,
      gameTitle: gameTitle,
      name: name.trim().isEmpty ? 'باك من عندك' : name.trim(),
      icon: icon,
      level: 'مختلط',
      items: items,
    );
    await _flush(<ContentPack>[..._packs, pack]);
    return pack;
  }

  /// باك تصنيفات: كل سطر "التصنيف | كلمة، كلمة، كلمة". لخمّنها والرسام المزيف.
  static Future<ContentPack> addCategoryPack({
    required String gameId,
    required String gameTitle,
    required String name,
    required String rawLines,
    String icon = '🗂️',
  }) async {
    final items = <Map<String, dynamic>>[];
    for (final line in rawLines.split('\n')) {
      final t = line.trim();
      if (t.isEmpty || !t.contains('|')) continue;
      final parts = t.split('|');
      final cat = parts[0].trim();
      final words = parts.sublist(1).join('|').split(RegExp(r'[,،]'))
          .map((w) => w.trim()).where((w) => w.isNotEmpty).toList();
      if (cat.isEmpty || words.isEmpty) continue;
      items.add(<String, dynamic>{'name': cat, 'words': words});
    }
    if (items.isEmpty) throw ArgumentError('مفيش تصنيفات');
    final pack = ContentPack(
      id: 'user_${gameId}_${DateTime.now().millisecondsSinceEpoch}',
      gameId: gameId,
      gameTitle: gameTitle,
      name: name.trim().isEmpty ? 'باك من عندك' : name.trim(),
      icon: icon,
      level: 'مختلط',
      items: items,
    );
    await _flush(<ContentPack>[..._packs, pack]);
    return pack;
  }

  /// باك بعنصر مركّب: "الأول | الباقي مفصول بفواصل".
  static Future<ContentPack> addFieldsPack({
    required String gameId,
    required String gameTitle,
    required String name,
    required String rawLines,
    String icon = '🧩',
  }) async {
    final items = <Map<String, dynamic>>[];
    for (final line in rawLines.split('\n')) {
      final t = line.trim();
      if (t.isEmpty || !t.contains('|')) continue;
      final parts = t.split('|');
      final head = parts[0].trim();
      final rest = parts.sublist(1).join('|').trim();
      if (head.isEmpty || rest.isEmpty) continue;
      final list = rest
          .split(RegExp(r'[,،]'))
          .map((w) => w.trim())
          .where((w) => w.isNotEmpty)
          .toList();
      if (gameId == 'taboo') {
        if (list.isNotEmpty) {
          items.add(<String, dynamic>{'word': head, 'forbidden': list});
        }
      } else if (gameId == 'emoji_guess') {
        items.add(<String, dynamic>{'answer': head, 'emojis': rest});
      } else if (gameId == 'pair_quiz') {
        if (list.length >= 2) {
          items.add(<String, dynamic>{'q': head, 'options': list});
        }
      } else if (gameId == 'ranking_challenge') {
        if (list.length >= 2) {
          items.add(<String, dynamic>{
            'topic': head,
            'icon': '🧩',
            'unit': '',
            'items': list,
          });
        }
      } else if (gameId == 'who_am_i') {
        if (list.isNotEmpty) {
          items.add(<String, dynamic>{'name': head, 'hints': list});
        }
      } else if (gameId == 'truth_or_lie') {
        // "الجملة | صح" أو "الجملة | غلط" (وبيقبل true/false كمان).
        final flag = rest.toLowerCase();
        final isTrue = flag.contains('صح') ||
            flag == 'true' ||
            flag == '1' ||
            flag == 'حقيقي';
        items.add(<String, dynamic>{'statement': head, 'is_true': isTrue});
      } else {
        items.add(<String, dynamic>{'question': head, 'answer': rest});
      }
    }
    if (items.isEmpty) throw ArgumentError('مفيش عناصر كاملة');
    final pack = ContentPack(
      id: 'user_${gameId}_${DateTime.now().millisecondsSinceEpoch}',
      gameId: gameId,
      gameTitle: gameTitle,
      name: name.trim().isEmpty ? 'باك من عندك' : name.trim(),
      icon: icon,
      level: 'مختلط',
      items: items,
    );
    await _flush(<ContentPack>[..._packs, pack]);
    return pack;
  }

  /// يحفظ باك جاهز (زي باكات الصور) في المخزن.
  static Future<void> save(ContentPack pack) async {
    await _flush(<ContentPack>[..._packs.where((p) => p.id != pack.id), pack]);
  }

  static Future<void> remove(String id) async {
    await _flush(_packs.where((p) => p.id != id).toList());
  }

  /// للاختبارات: نبدأ من صفحة بيضا.
  static Future<void> clear() async {
    await _flush(const <ContentPack>[]);
  }
}
