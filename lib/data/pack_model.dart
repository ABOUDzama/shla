/// باك محتوى واحد في التطبيق كله. كل لعبة بتعلن باكاتها من خلاله،
/// وصفحة الباكات بتعرضهم كلهم مجمّعين باللعبة.
class ContentPack {
  /// معرّف ثابت وفريد، زي quiz_general_easy
  final String id;

  /// مفتاح اللعبة زي ما هو في سجل الألعاب (game_registry).
  final String gameId;

  /// اسم اللعبة اللي الباك بيتلعب فيها.
  final String gameTitle;

  /// اسم الباك زي ما بيتعرض.
  final String name;
  final String icon;

  /// سهل / صعب / مختلط
  final String level;

  /// عناصر الباك. شكل العنصر بيفضل زي ما اللعبة بتاعته بتتوقعه.
  final List<Map<String, dynamic>> items;

  const ContentPack({
    required this.id,
    required this.gameId,
    required this.gameTitle,
    required this.name,
    required this.icon,
    required this.level,
    required this.items,
  });

  int get count => items.length;
}
