import 'quiz_data.dart';

/// باك أسئلة واحد: اسم وأيقونة وصعوبة وتصنيف وعدد، زي باكات خمّنها.
class QuizPack {
  final String id;
  final String name;
  final String icon;
  final String level; // سهل / صعب / مختلط
  final String category;
  final List<Map<String, String>> questions;

  const QuizPack({
    required this.id,
    required this.name,
    required this.icon,
    required this.level,
    required this.category,
    required this.questions,
  });

  int get count => questions.length;
}

/// ترتيب التصنيفات وأيقوناتها. كل تصنيف بيطلع منه باك سهل وباك صعب،
/// والباك مش بيتعرض لو مفيش فيه أسئلة.
const List<Map<String, String>> quizCategoryMeta = [
  {'category': 'ثقافة عامة', 'id': 'general', 'easy': '🌍', 'hard': '🧠'},
  {'category': 'تاريخ', 'id': 'history', 'easy': '📜', 'hard': '🏛️'},
  {'category': 'جغرافيا', 'id': 'geo', 'easy': '🗺️', 'hard': '🌋'},
  {'category': 'علوم', 'id': 'science', 'easy': '🔬', 'hard': '🧪'},
  {'category': 'رياضة', 'id': 'sports', 'easy': '⚽', 'hard': '🏆'},
  {'category': 'فن ومشاهير', 'id': 'art', 'easy': '🎬', 'hard': '🌟'},
  {'category': 'مصر', 'id': 'egypt', 'easy': '🇪🇬', 'hard': '🏺'},
  {'category': 'أكل ومطبخ', 'id': 'food', 'easy': '🍲', 'hard': '🍽️'},
  {'category': 'تكنولوجيا', 'id': 'tech', 'easy': '📱', 'hard': '💻'},
  {'category': 'حيوانات', 'id': 'animals', 'easy': '🐾', 'hard': '🦁'},
  {'category': 'ألغاز وأرقام', 'id': 'numbers', 'easy': '🔢', 'hard': '📐'},
  {'category': 'أدب عربي', 'id': 'adab', 'easy': '📖', 'hard': '✒️'},
  {'category': 'ميمز وإنترنت', 'id': 'memes', 'easy': '😂', 'hard': '💬'},
];

const String kMixedPackId = 'mixed';

/// بيبني الباكات من بنك الأسئلة. السؤال اللي مالوش 'level' بيتحسب سهل،
/// وده متعمد: لو السؤال ينفع في الاتنين يبقى سهل.
List<QuizPack> buildQuizPacks() {
  final packs = <QuizPack>[];
  for (final meta in quizCategoryMeta) {
    final category = meta['category']!;
    final all = quizQuestionBank[category] ?? const [];
    final easy = all.where((q) => (q['level'] ?? 'سهل') == 'سهل').toList();
    final hard = all.where((q) => q['level'] == 'صعب').toList();
    if (easy.isNotEmpty) {
      packs.add(QuizPack(
        id: '${meta['id']}_easy',
        name: category,
        icon: meta['easy']!,
        level: 'سهل',
        category: category,
        questions: easy,
      ));
    }
    if (hard.isNotEmpty) {
      packs.add(QuizPack(
        id: '${meta['id']}_hard',
        name: category,
        icon: meta['hard']!,
        level: 'صعب',
        category: category,
        questions: hard,
      ));
    }
  }
  return packs;
}

/// الباك المختلط بيسحب من كل الباكات، مش سؤاله.
QuizPack buildMixedPack(List<QuizPack> packs) {
  final all = <Map<String, String>>[];
  for (final p in packs) {
    all.addAll(p.questions);
  }
  return QuizPack(
    id: kMixedPackId,
    name: 'باك مختلط',
    icon: '🎲',
    level: 'مختلط',
    category: 'كل التصنيفات',
    questions: all,
  );
}

/// كل الباكات + المختلط في الآخر.
List<QuizPack> allQuizPacks() {
  final packs = buildQuizPacks();
  return [...packs, buildMixedPack(packs)];
}

QuizPack? quizPackById(String id) {
  for (final p in allQuizPacks()) {
    if (p.id == id) return p;
  }
  return null;
}
