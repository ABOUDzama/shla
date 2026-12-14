import 'ai_real_data.dart';
import 'bluff_data.dart';
import 'codenames_data.dart';
import 'emoji_guess_data.dart';
import 'fake_artist_data.dart';
import 'five_seconds_data.dart';
import 'heads_up_data.dart';
import 'justone_data.dart';
import 'most_likely_data.dart';
import 'pack_model.dart';
import 'user_packs.dart';
import 'pair_quiz_data.dart';
import 'psych_data.dart';
import 'quiz_packs.dart';
import 'ranking_challenge_data.dart';
import 'taboo_data.dart';
import 'truth_or_lie_data.dart';
import 'wavelength_data.dart';
import 'who_am_i_data.dart';
import 'extra/codenames_extra.dart';
import 'extra/justone_extra.dart';
import 'extra/most_likely_extra.dart';
import 'pack_topics.dart';
import 'extra/wavelength_extra.dart';
import 'extra/batch3_extra.dart';
import 'extra/batch4_extra.dart';
import 'extra/batch5_extra.dart';
import 'extra/batch6_extra.dart';
import 'extra/per_game_packs.dart';

/// سجل الباكات: كل باك في التطبيق، مجمّع باللعبة.
/// الترتيب هنا هو ترتيب العرض في صفحة الباكات.
List<ContentPack> allContentPacks() {
  final packs = <ContentPack>[];

  void add({
    required String gameId,
    required String gameTitle,
    required String id,
    required String name,
    required String icon,
    String level = 'مختلط',
    required List<Map<String, dynamic>> items,
  }) {
    if (items.isEmpty) return;
    packs.add(ContentPack(
      id: id,
      gameId: gameId,
      gameTitle: gameTitle,
      name: name,
      icon: icon,
      level: level,
      items: items,
    ));
  }

  // تحدي المعرفة — باك سهل وباك صعب لكل تصنيف، وباك مختلط.
  for (final p in allQuizPacks()) {
    add(
      gameId: 'quiz_game',
      gameTitle: 'لعبة الأسئلة',
      id: 'quiz_${p.id}',
      name: p.name,
      icon: p.icon,
      level: p.level,
      items: p.questions.map((q) => Map<String, dynamic>.from(q)).toList(),
    );
  }

  // مين أنا؟
  add(
    gameId: 'who_am_i',
    gameTitle: 'مين أنا؟',
    id: 'who_am_i_all',
    name: 'كل الشخصيات',
    icon: '🕵️',
    items: whoAmIData,
  );

  // مين أنا؟ — باكات مواضيع من نفس المحتوى المتأكد منه
  for (final p in splitByTopic(
    items: whoAmIData,
    topics: whoAmITopics,
    textOf: (e) => (e['name'] as String) + ' ' + ((e['hints'] as List).join(' ')),
    leftover: morePack,
  ).values) {
    add(
      gameId: 'who_am_i',
      gameTitle: 'مين أنا؟',
      id: 'who_am_i_${p['id']}',
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: (p['items'] as List).cast<Map<String, dynamic>>(),
    );
  }

  // حقيقة أو هبد
  add(
    gameId: 'truth_or_lie',
    gameTitle: 'حقيقة أو هبد',
    id: 'truth_or_lie_all',
    name: 'كل العبارات',
    icon: '🤔',
    items: truthOrLieData,
  );

  // حقيقة أو هبد — باكات مواضيع من نفس المحتوى المتأكد منه
  for (final p in splitByTopic(
    items: truthOrLieData,
    topics: truthOrLieTopics,
    textOf: (e) => (e['statement'] as String) + ' ' + ((e['explanation'] ?? '') as String),
    leftover: morePack,
  ).values) {
    add(
      gameId: 'truth_or_lie',
      gameTitle: 'حقيقة أو هبد',
      id: 'truth_or_lie_${p['id']}',
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: (p['items'] as List).cast<Map<String, dynamic>>(),
    );
  }

  // تحدي الـ٥ ثواني
  add(
    gameId: 'five_seconds',
    gameTitle: 'تحدي الـ٥ ثواني',
    id: 'five_seconds_all',
    name: 'كل التحديات',
    icon: '⏱️',
    items: fiveSecondsData,
  );

  // تحدي الـ٥ ثواني — باكات مواضيع من نفس المحتوى المتأكد منه
  for (final p in splitByTopic(
    items: fiveSecondsData,
    topics: fiveSecondsTopics,
    textOf: (e) => e['question'] as String,
    leftover: morePack,
  ).values) {
    add(
      gameId: 'five_seconds',
      gameTitle: 'تحدي الـ٥ ثواني',
      id: 'five_seconds_${p['id']}',
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: (p['items'] as List).cast<Map<String, dynamic>>(),
    );
  }

  // كلمات ممنوعة
  add(
    gameId: 'taboo',
    gameTitle: 'كلمات ممنوعة',
    id: 'taboo_all',
    name: 'كل الكروت',
    icon: '🚫',
    items: [
      for (final c in tabooCards)
        {'word': c.word, 'forbidden': c.forbidden},
    ],
  );

  // كلمات ممنوعة — باكات مواضيع من نفس المحتوى المتأكد منه
  for (final p in splitByTopic(
    items: [for (final c in tabooCards) {'word': c.word, 'forbidden': c.forbidden}],
    topics: tabooTopics,
    textOf: (e) => e['word'] as String,
    leftover: morePack,
  ).values) {
    add(
      gameId: 'taboo',
      gameTitle: 'كلمات ممنوعة',
      id: 'taboo_${p['id']}',
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: (p['items'] as List).cast<Map<String, dynamic>>(),
    );
  }

  // إيموجي إيه؟
  add(
    gameId: 'emoji_guess',
    gameTitle: 'إيموجي إيه؟',
    id: 'emoji_guess_all',
    name: 'كل الكروت',
    icon: '😊',
    items: [
      for (final c in emojiGuessCards)
        {'answer': c.answer, 'emojis': c.emojis, 'category': c.category},
    ],
  );

  // إيموجي إيه؟ — باك لكل تصنيف موجود في الكروت
  final emojiByCategory = <String, List<Map<String, dynamic>>>{};
  for (final c in emojiGuessCards) {
    emojiByCategory.putIfAbsent(c.category, () => []).add(
        {'answer': c.answer, 'emojis': c.emojis, 'category': c.category});
  }
  const emojiIcons = {
    'عادات': '☕', 'مواصلات': '🚌', 'مناسبات': '🎉', 'تسلية': '🎬',
    'رياضة': '⚽', 'مدرسة': '📚', 'سهرات': '🎤', 'أماكن': '📍',
    'تكنولوجيا': '📱', 'أكل': '🍽️', 'شغل': '💼', 'حيوانات': '🐾',
    'مواقف': '😅', 'عيلة': '👨‍👩‍👧', 'طقس': '🌤️', 'سفر': '✈️',
    'فلوس': '💰', 'مشروبات': '🥤',
  };
  // معرّف ثابت لكل تصنيف (مش hashCode، عشان الاختيار المحفوظ ميتغيرش).
  // أي تصنيف جديد بيتاخد له معرّف من حروفه نفسها، مش معرّف مشترك، عشان
  // باكين مايتصادموش على نفس الاختيار المحفوظ.
  const emojiIds = {
    'عادات': 'habits', 'مواصلات': 'transport', 'مناسبات': 'events',
    'تسلية': 'fun', 'رياضة': 'sport', 'مدرسة': 'school',
    'سهرات': 'nights', 'أماكن': 'places', 'تكنولوجيا': 'tech',
    'أكل': 'food', 'شغل': 'work', 'حيوانات': 'animals',
    'مواقف': 'moments', 'عيلة': 'family', 'طقس': 'weather',
    'سفر': 'travel', 'فلوس': 'money', 'مشروبات': 'drinks',
  };
  String emojiIdFor(String category) {
    final known = emojiIds[category];
    if (known != null) return 'emoji_$known';
    // معرّف من كودات الحروف: ثابت على كل الأجهزة وفريد لكل تصنيف.
    final code = category.codeUnits.map((u) => u.toRadixString(16)).join('_');
    return 'emoji_u$code';
  }

  emojiByCategory.forEach((category, items) {
    add(
      gameId: 'emoji_guess',
      gameTitle: 'إيموجي إيه؟',
      id: emojiIdFor(category),
      name: category,
      icon: emojiIcons[category] ?? '😊',
      items: items,
    );
  });

  // مين فينا؟
  add(
    gameId: 'most_likely',
    gameTitle: 'مين فينا؟',
    id: 'most_likely_all',
    name: 'كل الأسئلة',
    icon: '👥',
    items: [
      for (final q in mostLikelyPrompts) {'question': q},
    ],
  );

  // مين فينا؟ — باكات بمواضيع
  for (final p in mostLikelyExtraPacks) {
    add(
      gameId: 'most_likely',
      gameTitle: 'مين فينا؟',
      id: 'most_likely_${p['id']}',
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: [
        for (final q in p['items'] as List) {'question': q},
      ],
    );
  }

  // كلمة واحدة
  add(
    gameId: 'just_one',
    gameTitle: 'كلمة واحدة',
    id: 'just_one_all',
    name: 'كل الكلمات',
    icon: '🔤',
    items: [
      for (final w in justOneWords) {'word': w},
    ],
  );

  // كلمة واحدة — باكات بمواضيع
  for (final p in justOneExtraPacks) {
    add(
      gameId: 'just_one',
      gameTitle: 'كلمة واحدة',
      id: 'just_one_${p['id']}',
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: [
        for (final w in p['items'] as List) {'word': w},
      ],
    );
  }

  // كود نيمز
  add(
    gameId: 'codenames',
    gameTitle: 'كود نيمز',
    id: 'codenames_all',
    name: 'كل الكلمات',
    icon: '🕵️',
    items: [
      for (final w in codenamesWords) {'word': w},
    ],
  );

  // كود نيمز — باكات بمواضيع
  for (final p in codenamesExtraPacks) {
    add(
      gameId: 'codenames',
      gameTitle: 'كود نيمز',
      id: 'codenames_${p['id']}',
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: [
        for (final w in p['items'] as List) {'word': w},
      ],
    );
  }

  // المؤشر
  add(
    gameId: 'wavelength',
    gameTitle: 'المؤشر',
    id: 'wavelength_all',
    name: 'كل الأزواج',
    icon: '🎯',
    items: [
      for (final p in wavelengthPairs)
        {'left': p['left'], 'right': p['right']},
    ],
  );

  // المؤشر — باكات بمواضيع
  for (final p in wavelengthExtraPacks) {
    add(
      gameId: 'wavelength',
      gameTitle: 'المؤشر',
      id: 'wavelength_${p['id']}',
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: [
        for (final pair in p['pairs'] as List)
          {'left': (pair as List)[0], 'right': pair[1]},
      ],
    );
  }

  // أقنعهم
  add(
    gameId: 'psych',
    gameTitle: 'أقنعهم',
    id: 'psych_all',
    name: 'كل الأسئلة',
    icon: '🧠',
    items: [
      for (final q in psychQuestions) {'q': q['q'], 'a': q['a']},
    ],
  );

  // أقنعهم — باكات مواضيع من نفس المحتوى المتأكد منه
  for (final p in splitByTopic(
    items: [for (final q in psychQuestions) {'q': q['q'], 'a': q['a']}],
    topics: psychTopics,
    textOf: (e) => e['q'] as String,
    leftover: morePack,
  ).values) {
    add(
      gameId: 'psych',
      gameTitle: 'أقنعهم',
      id: 'psych_${p['id']}',
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: (p['items'] as List).cast<Map<String, dynamic>>(),
    );
  }

  // مين يعرف مين؟
  add(
    gameId: 'pair_quiz',
    gameTitle: 'مين يعرف مين؟',
    id: 'pair_quiz_all',
    name: 'كل الأسئلة',
    icon: '💘',
    items: pairQuizQuestions,
  );

  // مين يعرف مين؟ — باكات مواضيع
  for (final p in splitByTopic(
    items: pairQuizQuestions,
    topics: pairQuizTopics,
    textOf: (e) => e['q'] as String,
    leftover: morePack,
  ).values) {
    add(
      gameId: 'pair_quiz',
      gameTitle: 'مين يعرف مين؟',
      id: 'pair_quiz_${p['id']}',
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: (p['items'] as List).cast<Map<String, dynamic>>(),
    );
  }

  // تحدي الترتيب
  add(
    gameId: 'ranking_challenge',
    gameTitle: 'تحدي الترتيب',
    id: 'ranking_all',
    name: 'كل الدكات',
    icon: '📊',
    items: rankingChallengeDecks,
  );

  // تحدي الترتيب — باكات مواضيع
  for (final p in splitByTopic(
    items: rankingChallengeDecks,
    topics: rankingTopics,
    textOf: (e) => e['topic'] as String,
    leftover: morePack,
  ).values) {
    add(
      gameId: 'ranking_challenge',
      gameTitle: 'تحدي الترتيب',
      id: 'ranking_${p['id']}',
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: (p['items'] as List).cast<Map<String, dynamic>>(),
    );
  }

  // خمّنها — باك لكل فئة
  for (final c in headsUpCategories) {
    final words = (c['words'] as List?) ?? const [];
    add(
      gameId: 'heads_up',
      gameTitle: 'خمّنها',
      id: 'heads_up_${c['name']}',
      name: c['name']?.toString() ?? '',
      icon: c['icon']?.toString() ?? '🗣️',
      items: [
        for (final w in words) {'word': w.toString()},
      ],
    );
  }

  // الرسام المزيف — باك لكل فئة
  for (final c in fakeArtistCategories) {
    final titles = (c['titles'] as List?) ?? const [];
    add(
      gameId: 'fake_artist',
      gameTitle: 'الرسام المزيف',
      id: 'fake_artist_${c['name']}',
      name: c['name']?.toString() ?? '',
      icon: c['icon']?.toString() ?? '🎨',
      items: [
        for (final t in titles) {'title': t.toString()},
      ],
    );
  }

  // حقيقي ولا AI
  add(
    gameId: 'ai_real',
    gameTitle: 'حقيقي ولا AI',
    id: 'ai_real_all',
    name: 'كل الصور',
    icon: '📷',
    items: aiRealItems,
  );

  // حقيقي ولا خدعة
  add(
    gameId: 'bluff',
    gameTitle: 'حقيقي ولا خدعة',
    id: 'bluff_all',
    name: 'كل الصور',
    icon: '🖼️',
    items: bluffItems,
  );

  // الدفعة التالتة — محتوى جديد بالكامل، كل باك جاهز بشكله النهائي.
  for (final p in batch3Packs) {
    add(
      gameId: p['game'] as String,
      gameTitle: p['gameTitle'] as String,
      id: p['id'] as String,
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: (p['items'] as List).cast<Map<String, dynamic>>(),
    );
  }

  // الدفعة الرابعة — محتوى جديد كمان.
  for (final p in batch4Packs) {
    add(
      gameId: p['game'] as String,
      gameTitle: p['gameTitle'] as String,
      id: p['id'] as String,
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: (p['items'] as List).cast<Map<String, dynamic>>(),
    );
  }

  // الدفعة الخامسة.
  for (final p in batch5Packs) {
    add(
      gameId: p['game'] as String,
      gameTitle: p['gameTitle'] as String,
      id: p['id'] as String,
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: (p['items'] as List).cast<Map<String, dynamic>>(),
    );
  }

  // الدفعة السادسة — اللعبات الرفيعة اللي مش متعطلة.
  for (final p in batch6Packs) {
    add(
      gameId: p['game'] as String,
      gameTitle: p['gameTitle'] as String,
      id: p['id'] as String,
      name: p['name'] as String,
      icon: p['icon'] as String,
      level: p['level'] as String,
      items: (p['items'] as List).cast<Map<String, dynamic>>(),
    );
  }

  // تصفية أخيرة: أي باك من باكاتنا فيه أقل من خمس عناصر بيتشال، وعناصره
  // بتروح لباك "منوع" بتاع نفس اللعبة. باك بيفتح على عنصرين بيبان مكسور،
  // وأحسن يعيش جوه منوع بدل ما يفضل باك لوحده. باكات المستخدم مش بتتنطبق
  // عليها القاعدة دي.
  final appPackCount = packs.length;
  final thin = <ContentPack>[];
  for (var i = 0; i < appPackCount; i++) {
    final p = packs[i];
    final isCatchAll = p.id.endsWith('_all') || p.id.contains('_mixed');
    if (!isCatchAll && p.items.length < 5) thin.add(p);
  }
  for (final p in thin) {
    final moreIndex = packs.indexWhere(
        (e) => e.gameId == p.gameId && e.id.endsWith('_more'));
    if (moreIndex >= 0) {
      final more = packs[moreIndex];
      packs[moreIndex] = ContentPack(
        gameId: more.gameId,
        gameTitle: more.gameTitle,
        id: more.id,
        name: more.name,
        icon: more.icon,
        level: more.level,
        items: [...more.items, ...p.items],
      );
    }
    packs.removeWhere((e) => e.id == p.id);
  }

  // باكات المستخدم فوق باكات التطبيق، عشان اللي عملها بنفسه يلاقيها الأول.
  for (final p in UserPacks.packs) {
    if (packs.any((e) => e.id == p.id)) continue;
    packs.insert(0, p);
  }

  // باكات الألعاب اللي كانت بتقرا باك ومكانش ليها باك.
  packs.addAll(perGamePacks());

  return packs;
}

/// الباكات مجمّعة باللعبة، بترتيب أول ظهور.
Map<String, List<ContentPack>> contentPacksByGame() {
  final grouped = <String, List<ContentPack>>{};
  for (final p in allContentPacks()) {
    grouped.putIfAbsent(p.gameId, () => []).add(p);
  }
  return grouped;
}

ContentPack? contentPackById(String id) {
  for (final p in allContentPacks()) {
    if (p.id == id) return p;
  }
  return null;
}
