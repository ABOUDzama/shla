import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../mascot/farfoush_rig.dart';
import '../services/pet_house_service.dart';
import '../widgets/pet_food_icon.dart';
import '../widgets/pet_game_cover.dart';
import '../services/pet_sfx.dart';
import '../services/pet_best_service.dart';
import '../services/pet_wallet_service.dart';
import '../theme/design_system.dart';
import '../theme/flat_theme.dart';
import 'pet_mini_game_screen.dart';
import '../widgets/shla_coin.dart';

/// ألعاب فرفوش: ثلاث ألعاب قصيرة كلها بتدي عملة الشلة، ومفيش إعلانات.
///
/// كل لعبة ليها نفس الهيكل: هيدر بعدّاد ووقت، جولة قصيرة، وكارت نتيجة بيحوّل
/// اللي كسبه لعملات لما اللاعب يدوس «خد العملات».
class PetGamesScreen extends StatelessWidget {
  const PetGamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final games = <_GameEntry>[
      _GameEntry(
        title: 'فرفوش جعان',
        cover: 'assets/pet_games/food.webp',
        group: 'أكل',
        rule: 'الأكل بينزل، دوس عليه قبل ما يقع. كل لقمة عملة.',
        icon: Icons.lunch_dining_rounded,
        color: const Color(0xFFFFB74D),
        build: () => const PetMiniGameScreen(),
      ),
      _GameEntry(
        title: 'دغدغة',
        cover: 'assets/pet_games/tickle.webp',
        group: 'مرح وخفة',
        rule: 'فرفوش بيظهر في حتة جديدة، دوس عليه قبل ما يختفي.',
        icon: Icons.touch_app_rounded,
        color: const Color(0xFFFF8A65),
        build: () => const _TickleGame(),
      ),
      _GameEntry(
        title: 'خمّن اللون',
        cover: 'assets/pet_games/color.webp',
        group: 'ذكاء وملاحظة',
        rule: 'فرفوش بيطلب لون، دوس على اللون الصح.',
        icon: Icons.palette_rounded,
        color: const Color(0xFF64B5F6),
        build: () => const _ColorGame(),
      ),
      _GameEntry(
        title: 'رتّب الأكل',
        cover: 'assets/pet_games/order.webp',
        group: 'أكل',
        rule: 'دوس على الأكل من الأصغر للأكبر.',
        icon: Icons.restaurant_rounded,
        color: const Color(0xFF81C784),
        build: () => const _OrderGame(),
      ),
      _GameEntry(
        title: 'الغميضة',
        cover: 'assets/pet_games/hide.webp',
        group: 'ذكاء وملاحظة',
        rule: 'فرفوش بيستخبى ورا واحد، شوفه وهو بيدخل ودوس على مكانه.',
        icon: Icons.visibility_off_rounded,
        color: const Color(0xFF9575CD),
        build: () => const _HideGame(),
      ),
      _GameEntry(
        title: 'بالون',
        cover: 'assets/pet_games/balloon.webp',
        group: 'مرح وخفة',
        rule:
            'فرقع البالونات الملوّنة، وسيب البالون الغامق يطير — فرقعته بتخصم.',
        icon: Icons.bubble_chart_rounded,
        color: const Color(0xFF4FC3F7),
        build: () => const _BalloonGame(),
      ),
      _GameEntry(
        title: 'طبطبة',
        cover: 'assets/pet_games/beat.webp',
        group: 'مرح وخفة',
        rule: 'نغمات بتنزل في ٤ خطوط: دوس على الخط لما النغمة توصل السطر.',
        icon: Icons.music_note_rounded,
        color: const Color(0xFF26A69A),
        build: () => const _BeatGame(),
      ),
      _GameEntry(
        title: 'جرى فرفوش',
        cover: 'assets/pet_games/run.webp',
        group: 'حركة وسرعة',
        rule:
            'فرفوش بيجري: دوس تنقله فوق الصندوق، واجمع العملات. السرعة بتزيد.',
        icon: Icons.directions_run_rounded,
        color: const Color(0xFF7E57C2),
        build: () => const _RunnerGame(),
      ),
      _GameEntry(
        title: 'قفزة الحبل',
        cover: 'assets/pet_games/rope.webp',
        group: 'حركة وسرعة',
        rule: 'دوس لما الحبل يوصل رجل فرفوش — بدري أو متأخر بيخبطه.',
        icon: Icons.sports_gymnastics_rounded,
        color: const Color(0xFFEF5350),
        build: () => const _RopeGame(),
      ),
      _GameEntry(
        title: 'مزاج فرفوش',
        cover: 'assets/pet_games/mood.webp',
        group: 'ذكاء وملاحظة',
        rule: 'بص على وش فرفوش ودوس على المزاج الصح قبل ما الوقت يخلص.',
        icon: Icons.mood_rounded,
        color: const Color(0xFFFFB300),
        build: () => const _MoodGame(),
      ),
      _GameEntry(
        title: 'لمّة الأكل',
        cover: 'assets/pet_games/catch.webp',
        group: 'أكل',
        rule: 'فرفوش بيطلب أكل: حرّك السلّة والتقط المطلوب بس قبل ما يقع.',
        icon: Icons.shopping_basket_rounded,
        color: const Color(0xFFFFA726),
        build: () => const _CatchGame(),
      ),
      _GameEntry(
        title: 'دقة التصويب',
        cover: 'assets/pet_games/aim.webp',
        group: 'حركة وسرعة',
        rule: 'هدف بيتحرك وخط تصويب بيتحرك: دوس ارمي لما الخط يبقى على الهدف.',
        icon: Icons.my_location_rounded,
        color: const Color(0xFFE57373),
        build: () => const _AimGame(),
      ),
      _GameEntry(
        title: 'عدّ الفرفوشات',
        cover: 'assets/pet_games/count.webp',
        group: 'ذكاء وملاحظة',
        rule: 'الفرفوشات بتظهر لحظة، عدّهم ودوس على الرقم الصح.',
        icon: Icons.plus_one_rounded,
        color: const Color(0xFF9FA8DA),
        build: () => const _CountGame(),
      ),
      _GameEntry(
        title: 'برج الصناديق',
        cover: 'assets/pet_games/tower.webp',
        group: 'حركة وسرعة',
        rule: 'دوس تسقّط الصندوق فوق اللي تحته. كل ما البرج يطول بيضيق.',
        icon: Icons.layers_rounded,
        color: const Color(0xFFBCAAA4),
        build: () => const _TowerGame(),
      ),
      _GameEntry(
        title: 'فقاعات فرفوش',
        cover: 'assets/pet_games/bubble.webp',
        group: 'مرح وخفة',
        rule: 'فقاعات صابون بتطلع. دوس عليها تفرقعها قبل ما تفلت من فوق.',
        icon: Icons.bubble_chart_rounded,
        color: const Color(0xFF4FC3F7),
        build: () => const _BubbleGame(),
      ),
      _GameEntry(
        title: 'لمبة الحظ',
        cover: 'assets/pet_games/lamp.webp',
        group: 'ذكاء وملاحظة',
        rule: 'نور بيلف على اللمبات. دوس لما يبقى على الخضرا. +٣.',
        icon: Icons.lightbulb_rounded,
        color: const Color(0xFF66BB6A),
        build: () => const _LampGame(),
      ),
      _GameEntry(
        title: 'الطبق الطاير',
        cover: 'assets/pet_games/plate.webp',
        group: 'أكل',
        rule: 'حرّك الطبق بإيدك والتقط الأكل اللي بينزل. الواقع عليه -١.',
        icon: Icons.restaurant_rounded,
        color: const Color(0xFFFFB74D),
        build: () => const _PlateGame(),
      ),
      _GameEntry(
        title: 'قفزة الظل',
        cover: 'assets/pet_games/shadow.webp',
        group: 'حركة وسرعة',
        rule: 'ظل الفرفوش بيتزحلق، دوس لما يعدّي على الدايرة. جوّاها +٢.',
        icon: Icons.blur_on_rounded,
        color: const Color(0xFF8D6E63),
        build: () => const _ShadowGame(),
      ),
      _GameEntry(
        title: 'نفخ الريشة',
        cover: 'assets/pet_games/feather.webp',
        group: 'مرح وخفة',
        rule:
            'دوس وافضل ماسك تنفخ، والريشة تفضل في الهوا. النص الدهبي بنقطتين.',
        icon: Icons.air_rounded,
        color: const Color(0xFF9CCC65),
        build: () => const _FeatherGame(),
      ),
      _GameEntry(
        title: 'شبكة الأرقام',
        rule: 'الأرقام مبعترة: دوس من ١ لـ٩ بالترتيب قبل ما الوقت يخلص.',
        icon: Icons.grid_on_rounded,
        color: const Color(0xFF5C6BC0),
        cover: 'assets/pet_games/numbers.webp',
        group: 'تركيز ومهارة',
        build: () => const _GridGame(),
      ),
      _GameEntry(
        title: 'سيمون',
        rule: 'الألوان بتضيء بالترتيب — كرّره. كل جولة بتزيد لون.',
        icon: Icons.memory_rounded,
        color: const Color(0xFFEF6C00),
        cover: 'assets/pet_games/simon.webp',
        group: 'تركيز ومهارة',
        build: () => const _SimonGame(),
      ),
      _GameEntry(
        title: 'شد الحبل',
        rule: 'دوس بسرعة على الحبل واسحبه ناحيتك قبل الخصم.',
        icon: Icons.fitness_center_rounded,
        color: const Color(0xFF8D6E63),
        cover: 'assets/pet_games/tug.webp',
        group: 'تركيز ومهارة',
        build: () => const _TugGame(),
      ),
      _GameEntry(
        title: 'صنّف الألوان',
        rule: 'اللعبة بتطلّع لون، دوس السلّة اللي بنفس اللون.',
        icon: Icons.category_rounded,
        color: const Color(0xFF43A047),
        cover: 'assets/pet_games/sort.webp',
        group: 'تركيز ومهارة',
        build: () => const _SortGame(),
      ),
      _GameEntry(
        title: 'الصورة الناقصة',
        rule: 'خانة ناقصة في الشبكة — اختار اللون اللي يكمّل النمط.',
        icon: Icons.extension_rounded,
        color: const Color(0xFF8E24AA),
        cover: 'assets/pet_games/puzzle.webp',
        group: 'تركيز ومهارة',
        build: () => const _PuzzleGame(),
      ),
      _GameEntry(
        title: 'ذاكرة الأكل',
        cover: 'assets/pet_games/memory.webp',
        group: 'أكل',
        rule: 'اقلّب الكروت ولاقي الأكل المتشابه. الغلطة بتخصم وقت ونقطة.',
        icon: Icons.grid_view_rounded,
        color: const Color(0xFF4DB6AC),
        build: () => const _MemoryGame(),
      ),
    ];
    // المكتبة متقسّمة ٤ أقسام بدل قايمة طويلة واحدة.
    const List<String> groups = <String>['أكل', 'حركة وسرعة', 'ذكاء وملاحظة', 'مرح وخفة', 'تركيز ومهارة'];
    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, Ds.gutter, 8),
              child: Row(
                children: <Widget>[
                  GestureDetector(
                    onTap: () => Navigator.of(context).maybePop(),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: FlatDecor.card(radius: 14),
                      child: const Icon(Icons.arrow_back_rounded, size: 22),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'ألعاب فرفوش',
                          style: flatCairo(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: FlatColors.ink,
                          ),
                        ),
                        Text(
                          '${games.length} لعبة صغيرة · العب واكسب عملات',
                          style: flatCairo(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: FlatColors.ink.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const FarfoushRig(size: 40, blink: false),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Ds.gutter, 4, Ds.gutter, 26),
                children: <Widget>[
                  for (final String gname in groups) ...<Widget>[
                    _groupHeader(
                      gname,
                      games.where((_GameEntry e) => e.group == gname).length,
                    ),
                    const SizedBox(height: 10),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.66,
                      children: <Widget>[
                        for (final _GameEntry g in games)
                          if (g.group == gname) _gameCard(context, g),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// عنوان القسم: شرطة بلون + اسم القسم + عدد الألعاب.
  Widget _groupHeader(String name, int count) {
    return Row(
      children: <Widget>[
        Container(
          width: 5,
          height: 18,
          decoration: BoxDecoration(
            color: const Color(0xFFFFB300),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          name,
          style: flatCairo(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$count',
          style: flatCairo(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: FlatColors.ink.withValues(alpha: 0.45),
          ),
        ),
      ],
    );
  }

  Widget _gameCard(BuildContext context, _GameEntry g) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        await Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => g.build()));
      },
      child: Container(
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: FlatColors.border, width: 1.4),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: PetGameCover(asset: g.cover, color: g.color),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    g.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: flatCairo(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    g.rule,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: flatCairo(
                      fontSize: 10.5,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      color: FlatColors.ink.withValues(alpha: 0.58),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameEntry {
  const _GameEntry({
    required this.title,
    required this.rule,
    required this.icon,
    required this.color,
    required this.cover,
    required this.group,
    required this.build,
  });

  final String title;
  final String rule;
  /// غلاف اللعبة المرسوم (من غير الشخصية — الشخصية بتتركّب فوقه).
  final String cover;
  /// التقسيمة في المكتبة: أكل / حركة وسرعة / ذكاء وملاحظة / مرح وخفة.
  final String group;
  final IconData icon;
  final Color color;
  final Widget Function() build;
}

/// هيكل مشترك: خلفية الغرفة + عدّاد + كارت نتيجة + تحويل العملات.
mixin _GameShell<T extends StatefulWidget> on State<T> {
  int score = 0;
  bool over = false;
  double timeLeft = 0;

  /// مفتاح الجيم في سجل أفضل النتائج.
  String get gameId;

  /// أفضل نتيجة محفوظة، وهل الجولة دي كسرتها.
  int best = 0;
  bool newRecord = false;

  @override
  void initState() {
    super.initState();
    PetBestService.ensureLoaded(gameId).then((_) {
      if (mounted) setState(() => best = PetBestService.best(gameId));
    });
  }

  /// مكافأة مش ثابتة: النقاط + بونص الكومبو، والجولة الصعبة بتدي أكتر.
  int coinsFor({int bonus = 0}) => score + bonus;

  Future<void> endGame() async {
    if (over) return;
    final before = PetBestService.values[gameId] ?? best;
    final isRecord = score > before;
    setState(() {
      over = true;
      best = isRecord ? score : before;
      newRecord = isRecord && score > 0;
    });
    await PetBestService.record(gameId, score);
  }

  Future<void> claim(int coins) async {
    if (coins > 0) await PetWalletService.add(coins);
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  Widget shell({
    required Widget body,
    required String title,
    required String hint,
    required VoidCallback onStart,
    required bool started,
    int? coinsOverride,
  }) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            'assets/pet_house/room_living.webp',
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Colors.black.withValues(alpha: 0.5),
                  Colors.black.withValues(alpha: 0.2),
                  Colors.black.withValues(alpha: 0.6),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Stack(
              children: <Widget>[
                body,
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Ds.gutter,
                    8,
                    Ds.gutter,
                    0,
                  ),
                  child: Row(
                    children: <Widget>[
                      GestureDetector(
                        onTap: () => Navigator.of(context).maybePop(),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(Icons.close_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title,
                          style: flatCairo(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const ShlaCoin(size: 16),
                            const SizedBox(width: 5),
                            Text(
                              '${coinsOverride ?? score}',
                              style: flatCairo(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF2A2A2A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (!started) _startCard(title, hint, onStart),
                if (over) _resultCard(coinsOverride ?? score, onStart),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _startCard(String title, String hint, VoidCallback onStart) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 26),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              title,
              style: flatCairo(
                fontSize: 21,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: FlatColors.ink.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: FlatColors.accent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: onStart,
                child: Text(
                  'يلا نلعب',
                  style: flatCairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultCard(int coins, VoidCallback onStart) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 26),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
        decoration: BoxDecoration(
          color: FlatColors.tileWhite,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'خلصت الجولة',
              style: flatCairo(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const ShlaCoin(size: 26),
                const SizedBox(width: 8),
                Text(
                  '+$coins',
                  style: flatCairo(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF1E9E52),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (newRecord) ...<Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1C9),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      'نتيجة جديدة!',
                      style: flatCairo(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFF8A5B00),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  'أفضل نتيجة: $best',
                  style: flatCairo(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: FlatColors.ink.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: FlatColors.accent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => claim(coins),
                child: Text(
                  'خد العملات',
                  style: flatCairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            TextButton(
              onPressed: onStart,
              child: Text(
                'جولة تانية',
                style: flatCairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: FlatColors.ink.withValues(alpha: 0.6),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- دغدغة

class _TickleGame extends StatefulWidget {
  const _TickleGame();

  @override
  State<_TickleGame> createState() => _TickleGameState();
}

class _TickleGameState extends State<_TickleGame>
    with SingleTickerProviderStateMixin, _GameShell {
  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  double _left = 15;
  Alignment _spot = const Alignment(0, 0.1);
  double _scale = 1;

  /// اتلمس في مكانه الحالي؟ لو لأ، الحركة اللي بعدها بتتحسب فايتة.
  bool _touched = false;
  int _combo = 0;
  int _bestCombo = 0;

  @override
  String get gameId => 'tickle';

  int get coins => coinsFor(bonus: _bestCombo >= 3 ? _bestCombo ~/ 3 : 0);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _left = 15;
      _spot = const Alignment(0, 0.1);
    });
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 120), (t) {
      if (!mounted) return;
      setState(() {
        _left -= 0.12;
        if (_left <= 0) {
          _left = 0;
          t.cancel();
          endGame();
        }
      });
    });
    _touched = false;
    _move();
  }

  void _move() {
    Future<void>.delayed(Duration(milliseconds: 700 + _rnd.nextInt(500)), () {
      if (!mounted || over || !_started) return;
      setState(() {
        // مكانش لحق يلمسه؟ دي حركة فايتة: النقاط تنقص والسلسلة تتصفر.
        if (!_touched && score > 0) {
          score--;
          _combo = 0;
        }
        _touched = false;
        _spot = Alignment(
          -0.7 + _rnd.nextDouble() * 1.4,
          -0.35 + _rnd.nextDouble() * 1.0,
        );
        _scale = 0.72 + _rnd.nextDouble() * 0.16;
      });
      _move();
    });
  }

  void _tap() {
    if (over) return;
    setState(() {
      score++;
      _touched = true;
      _combo++;
      if (_combo > _bestCombo) _bestCombo = _combo;
      _spot = Alignment(
        -0.7 + _rnd.nextDouble() * 1.4,
        -0.35 + _rnd.nextDouble() * 1.0,
      );
    });
    PetSfx.chirp();
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'دغدغة · ${_left.toStringAsFixed(0)}ث',
      hint:
          'فرفوش بيظهر في حتة جديدة. دوس عليه بسرعة قبل ما يختفي، كل دغدغة عملة.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Stack(
        children: <Widget>[
          if (_started && !over)
            Align(
              alignment: _spot,
              child: GestureDetector(
                onTap: _tap,
                behavior: HitTestBehavior.opaque,
                child: Transform.scale(
                  scale: _scale,
                  child: const FarfoushRig(
                    size: 150,
                    idleMotion: true,
                    blink: true,
                  ),
                ),
              ),
            ),
          if (_started && !over)
            Align(
              alignment: const Alignment(0, 0.95),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Ds.gutter),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (_left / 15).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFFFFC93C),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- الألوان

class _ColorGame extends StatefulWidget {
  const _ColorGame();

  @override
  State<_ColorGame> createState() => _ColorGameState();
}

class _ColorGameState extends State<_ColorGame> with _GameShell {
  /// اللعبة بتصعب بالوقت: أول ٤ ألوان، وبعد شوية ٥، وبعدين ٦.
  static const List<(String, Color)> _colors = <(String, Color)>[
    ('أحمر', Color(0xFFE53935)),
    ('أزرق', Color(0xFF1E88E5)),
    ('أخضر', Color(0xFF43A047)),
    ('أصفر', Color(0xFFFDD835)),
    ('برتقالي', Color(0xFFFB8C00)),
    ('بنفسجي', Color(0xFF8E24AA)),
  ];

  static const double _roundSeconds = 25;

  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  int _ask = 0;
  int _combo = 0;
  int _bestCombo = 0;
  String _flash = '';

  @override
  String get gameId => 'color';

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// عدد الألوان الظاهرة حسب الوقت اللي فات.
  int get _shown {
    final p = 1 - (timeLeft / _roundSeconds);
    return p < 0.4 ? 4 : (p < 0.75 ? 5 : 6);
  }

  int get coins => coinsFor(bonus: _bestCombo >= 3 ? _bestCombo ~/ 2 : 0);

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _combo = 0;
      _bestCombo = 0;
      timeLeft = _roundSeconds;
      _ask = _rnd.nextInt(4);
      _flash = '';
    });
    _tick = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.1).clamp(0, _roundSeconds);
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
  }

  void _tap(int i) {
    if (!_started || over) return;
    final bool correct = i == _ask;
    setState(() {
      if (correct) {
        score++;
        _combo++;
        if (_combo > _bestCombo) _bestCombo = _combo;
        _flash = _combo >= 3 ? 'صح! سلسلة ×$_combo' : 'صح! +1';
      } else {
        // الغلط بيخصم: الوقت بيمشي والنقاط بتنقص، مش مجرد رسالة.
        score = (score - 1).clamp(0, 999);
        _combo = 0;
        _flash = 'غلط — كان ${_colors[_ask].$1}';
        timeLeft = (timeLeft - 1).clamp(0, _roundSeconds);
      }
      _ask = _rnd.nextInt(_shown);
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'خمّن اللون · ${score}',
      hint:
          'فرفوش بيطلب لون، دوس على اللون الصح قبل ما الوقت يخلص. '
          'كل ما الوقت يعدي الألوان بتزيد، والغلط بياخد ثانية ونقطة.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          const Spacer(),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      'عايز اللون ${_colors[_ask].$1}',
                      style: flatCairo(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: FlatColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _flash,
                    style: flatCairo(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  GridView.count(
                    shrinkWrap: true,
                    crossAxisCount: _shown <= 4 ? 2 : 3,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    children: <Widget>[
                      for (var i = 0; i < _shown; i++)
                        GestureDetector(
                          onTap: () => _tap(i),
                          child: Container(
                            decoration: BoxDecoration(
                              color: _colors[i].$2,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.6),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          const Spacer(),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- الترتيب

class _OrderGame extends StatefulWidget {
  const _OrderGame();

  @override
  State<_OrderGame> createState() => _OrderGameState();
}

class _OrderGameState extends State<_OrderGame> with _GameShell {
  static const double _roundSeconds = 30;

  /// كل ما الوقت يعدي بيبقى فيه أكل أكتر في الشاشة، والفرصة أقل.
  static const double _setSeconds = 6;

  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  double _setLeft = _setSeconds;
  List<PetFood> _items = <PetFood>[];
  final List<int> _picked = <int>[];
  String _flash = '';
  int _combo = 0;
  int _bestCombo = 0;

  @override
  String get gameId => 'order';

  int get coins => coinsFor(bonus: _bestCombo >= 2 ? _bestCombo * 2 : 0);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _combo = 0;
      _bestCombo = 0;
      timeLeft = _roundSeconds;
      _setLeft = _setSeconds;
      _flash = '';
      _deal();
    });
    _tick = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.1).clamp(0, _roundSeconds);
        _setLeft -= 0.1;
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
          return;
        }
        // الوقت بتاع الطقم خلص؟ خسارة صغيرة وطقم جديد.
        if (_setLeft <= 0) {
          score = (score - 1).clamp(0, 999);
          _combo = 0;
          _flash = 'الوقت خلص — ركّز أسرع';
          _deal();
        }
      });
    });
  }

  /// كام قطعة في الشاشة: ٣ في الأول، وبعد ١٢ ثانية ٤.
  int get _size => timeLeft > _roundSeconds - 12 ? 3 : 4;

  /// الترتيب من الأصغر للأكبر، والاختيار من الأكل اللي عندنا.
  void _deal() {
    final list = <PetFood>[...PetFood.all]..shuffle(_rnd);
    _items = list.take(_size).toList();
    _picked.clear();
    _setLeft = _setSeconds;
  }

  void _tap(int i) {
    if (!_started || over || _picked.contains(i)) return;
    final sorted = <int>[...List<int>.generate(_items.length, (k) => k)]
      ..sort((a, b) => _items[a].fill.compareTo(_items[b].fill));
    final expected = sorted[_picked.length];
    setState(() {
      if (i == expected) {
        _picked.add(i);
        if (_picked.length == _items.length) {
          score += 2;
          _combo++;
          if (_combo > _bestCombo) _bestCombo = _combo;
          _flash = _combo >= 2 ? 'تمام! سلسلة ×$_combo' : 'تمام! +2';
          _deal();
        }
      } else {
        // الغلط بيكلف: نقطة وباقي الوقت في الطقم يتصفّر.
        score = (score - 1).clamp(0, 999);
        _combo = 0;
        _flash = 'مش الترتيب — ابدأ من الأصغر';
        _picked.clear();
        _setLeft = (_setLeft / 2).clamp(1.0, _setSeconds);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'رتّب الأكل · $score',
      hint:
          'دوس على الأكل بالترتيب من الأصغر للأكبر قبل ما وقت الطقم يخلص. '
          'كل ترتيب صح بيدّي عملتين، والغلط بياخد نقطة ونص الوقت.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFFFFC93C),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: (_setLeft / _setSeconds).clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF7ED957),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          const Spacer(),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: <Widget>[
                  Text(
                    _flash,
                    style: flatCairo(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: <Widget>[
                      for (var i = 0; i < _items.length; i++)
                        GestureDetector(
                          onTap: () => _tap(i),
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 160),
                            opacity: _picked.contains(i) ? 0.25 : 1,
                            child: Container(
                              width: 70,
                              height: 70,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Center(
                                child: PetFoodIcon(food: _items[i], size: 52),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          const Spacer(),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- الغميضة

class _HideGame extends StatefulWidget {
  const _HideGame();

  @override
  State<_HideGame> createState() => _HideGameState();
}

/// فرفوش بيستخبى ورا واحد من الصناديق، الصناديق تتلخبط، واللاعب يدوس على
/// مكانه. الصعوبة بتيجي من عدد الصناديق ومن عدد اللخبطات.
class _HideGameState extends State<_HideGame> with _GameShell {
  static const double _roundSeconds = 24;

  final math.Random _rnd = math.Random();
  Timer? _tick;
  Timer? _beat;
  bool _started = false;
  int _spots = 3;
  int _hidden = 1;
  bool _showPet = true;
  bool _locked = true;
  int _combo = 0;
  int _bestCombo = 0;
  String _flash = '';

  @override
  String get gameId => 'hide';

  int get coins => coinsFor(bonus: _bestCombo >= 2 ? _bestCombo : 0);

  @override
  void dispose() {
    _tick?.cancel();
    _beat?.cancel();
    super.dispose();
  }

  /// عدد الصناديق حسب الوقت: ٣ في الأول، ٤، وبعدين ٥.
  int get _wantSpots {
    final p = 1 - (timeLeft / _roundSeconds);
    return p < 0.4 ? 3 : (p < 0.75 ? 4 : 5);
  }

  void _start() {
    _tick?.cancel();
    _beat?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _combo = 0;
      _bestCombo = 0;
      timeLeft = _roundSeconds;
      _spots = 3;
      _flash = '';
    });
    _tick = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.1).clamp(0, _roundSeconds);
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
    _nextRound();
  }

  void _nextRound() {
    _beat?.cancel();
    setState(() {
      _spots = _wantSpots;
      _hidden = _rnd.nextInt(_spots);
      _showPet = true;
      _locked = true;
      _flash = '';
    });
    // يشوفه مكانه، وبعدها يستخبى وتتلخبط الصناديق.
    _beat = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted || over) return;
      setState(() => _showPet = false);
      _shuffle(2 + (_spots - 3));
    });
  }

  void _shuffle(int swaps) {
    if (swaps <= 0) {
      setState(() => _locked = false);
      return;
    }
    setState(() {
      final a = _rnd.nextInt(_spots);
      var b = _rnd.nextInt(_spots);
      while (b == a) {
        b = _rnd.nextInt(_spots);
      }
      if (_hidden == a) {
        _hidden = b;
      } else if (_hidden == b) {
        _hidden = a;
      }
    });
    _beat = Timer(const Duration(milliseconds: 340), () => _shuffle(swaps - 1));
  }

  void _tap(int i) {
    if (!_started || over || _locked) return;
    setState(() {
      if (i == _hidden) {
        score += 2;
        _combo++;
        if (_combo > _bestCombo) _bestCombo = _combo;
        _flash = _combo >= 2 ? 'لقيتة! سلسلة ×$_combo' : 'لقيتة! +2';
        _showPet = true;
      } else {
        // غلط: نقطة وثانية من الوقت، والجولة تتكرر.
        score = (score - 1).clamp(0, 999);
        _combo = 0;
        timeLeft = (timeLeft - 1).clamp(0, _roundSeconds);
        _flash = 'مش هنا';
      }
    });
    Future<void>.delayed(const Duration(milliseconds: 550), () {
      if (mounted && !over) _nextRound();
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'الغميضة · $score',
      hint:
          'فرفوش بيستخبى ورا صندوق، الصناديق بتتلخبط، ودوس على اللي هو وراه. '
          'كل مرة تلاقيه بتاخد عملتين، والغلط بياخد نقطة وثانية.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
          const Spacer(),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: <Widget>[
                  Text(
                    _flash.isEmpty ? 'استنى يشوفه…' : _flash,
                    style: flatCairo(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: <Widget>[
                      for (var i = 0; i < _spots; i++)
                        GestureDetector(
                          onTap: () => _tap(i),
                          child: SizedBox(
                            width: 74,
                            height: 92,
                            child: Stack(
                              alignment: Alignment.bottomCenter,
                              children: <Widget>[
                                if (_showPet && i == _hidden)
                                  Positioned(
                                    bottom: 52,
                                    child: FarfoushRig(
                                      size: 44,
                                      idleMotion: false,
                                      blink: false,
                                      reaction: _locked ? 'tickle' : null,
                                    ),
                                  ),
                                Container(
                                  width: 70,
                                  height: 62,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFB98A5A),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: const Color(0xFF7A5636),
                                      width: 3,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.crop_square_rounded,
                                    color: Colors.white.withValues(alpha: 0.35),
                                    size: 26,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          const Spacer(),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- بالون

class _BalloonGame extends StatefulWidget {
  const _BalloonGame();

  @override
  State<_BalloonGame> createState() => _BalloonGameState();
}

class _Balloon {
  _Balloon(this.x, this.y, this.speed, this.bad, this.color, this.size);
  double x;
  double y;
  final double speed;
  final bool bad;
  final Color color;
  final double size;
}

/// بالونات بتطلع لفوق: فرقع الملوّن، وابعد عن الغامق. كل ما الوقت يعدي
/// البالونات تطلع أسرع وأكتر، وفرقعة الغامق بتخصم نقطتين.
class _BalloonGameState extends State<_BalloonGame> with _GameShell {
  static const double _roundSeconds = 22;
  static const List<Color> _good = <Color>[
    Color(0xFFFF7BA9),
    Color(0xFF7ED957),
    Color(0xFF6EC6FF),
    Color(0xFFFFC93C),
    Color(0xFFB388FF),
  ];

  final math.Random _rnd = math.Random();
  final List<_Balloon> _balloons = <_Balloon>[];
  Timer? _tick;
  bool _started = false;
  double _clock = 0;
  double _every = 0.75;
  int _combo = 0;
  int _bestCombo = 0;
  String _flash = '';

  @override
  String get gameId => 'balloon';

  int get coins => coinsFor(bonus: _bestCombo >= 3 ? _bestCombo : 0);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _combo = 0;
      _bestCombo = 0;
      _balloons.clear();
      _clock = 0;
      _every = 0.75;
      timeLeft = _roundSeconds;
      _flash = '';
    });
    _tick = Timer.periodic(const Duration(milliseconds: 60), (t) {
      if (!mounted) return;
      setState(() {
        final dt = 0.06;
        timeLeft = (timeLeft - dt).clamp(0, _roundSeconds);
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
          return;
        }
        final p = 1 - (timeLeft / _roundSeconds);
        _every = 0.75 - 0.4 * p;
        _clock += dt;
        if (_clock >= _every) {
          _clock = 0;
          final bad = _rnd.nextInt(5) == 0;
          _balloons.add(
            _Balloon(
              0.1 + _rnd.nextDouble() * 0.8,
              1.05,
              0.26 + _rnd.nextDouble() * 0.14 + 0.25 * p,
              bad,
              bad ? const Color(0xFF37474F) : _good[_rnd.nextInt(_good.length)],
              46 + _rnd.nextDouble() * 12,
            ),
          );
        }
        for (final b in _balloons) {
          b.y -= b.speed * dt;
        }
        // بالون ملوّن طلع من الشاشة = فرصة فايتة، والغامق اللي طار = صح.
        final gone = _balloons.where((b) => b.y < -0.1).toList();
        if (gone.isNotEmpty) {
          final missedGood = gone.where((b) => !b.bad).length;
          _balloons.removeWhere((b) => b.y < -0.1);
          if (missedGood > 0) {
            _combo = 0;
            score = (score - missedGood).clamp(0, 999);
          }
        }
      });
    });
  }

  void _pop(_Balloon b) {
    if (over) return;
    setState(() {
      _balloons.remove(b);
      if (b.bad) {
        score = (score - 2).clamp(0, 999);
        _combo = 0;
        _flash = 'البالون الغامق! -2';
      } else {
        score++;
        _combo++;
        if (_combo > _bestCombo) _bestCombo = _combo;
        _flash = _combo >= 3 ? 'سلسلة ×$_combo' : '+1';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'بالون · $score',
      hint:
          'فرقع البالونات الملوّنة وهي طالعة، وسيب البالون الغامق يطير. '
          'فرقعته بتخصم نقطتين، والبالون الملوّن اللي يفوت بيخصم نقطة.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: LayoutBuilder(
        builder: (context, box) => Stack(
          children: <Widget>[
            const SizedBox(height: 56),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 56, 24, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
            for (final b in _balloons)
              Positioned(
                left: b.x * box.maxWidth - b.size / 2,
                top: b.y * (box.maxHeight - 70),
                child: GestureDetector(
                  onTap: () => _pop(b),
                  child: Container(
                    width: b.size,
                    height: b.size * 1.18,
                    decoration: BoxDecoration(
                      color: b.color,
                      borderRadius: BorderRadius.circular(b.size),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.55),
                        width: 2,
                      ),
                    ),
                    child: Align(
                      alignment: const Alignment(-0.35, -0.45),
                      child: Container(
                        width: b.size * 0.22,
                        height: b.size * 0.3,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(b.size),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (_flash.isNotEmpty)
              Align(
                alignment: const Alignment(0, -0.75),
                child: Text(
                  _flash,
                  style: flatCairo(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- ذاكرة الأكل

class _MemoryGame extends StatefulWidget {
  const _MemoryGame();

  @override
  State<_MemoryGame> createState() => _MemoryGameState();
}

/// ذاكرة الأكل: ٦ أكلات، ١٢ كارت مقلوب. الكارتين المتشابهين بيفضلوا مفتوحين،
/// والغلط بيخصم نقطة ووقت. لو اللوحة كلها اتفتحت، لوحة جديدة + بونص.
class _MemoryGameState extends State<_MemoryGame> with _GameShell {
  static const double _roundSeconds = 45;
  static const int _pairs = 6;

  final math.Random _rnd = math.Random();
  Timer? _tick;
  Timer? _flipBack;
  bool _started = false;
  List<PetFood> _cards = <PetFood>[];
  final Set<int> _open = <int>{};
  final Set<int> _done = <int>{};
  String _flash = '';
  int _boards = 0;
  int _combo = 0;
  int _bestCombo = 0;

  @override
  String get gameId => 'memory';

  int get coins => coinsFor(bonus: _bestCombo >= 2 ? _bestCombo * 2 : 0);

  @override
  void dispose() {
    _tick?.cancel();
    _flipBack?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    _flipBack?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _boards = 0;
      _combo = 0;
      _bestCombo = 0;
      timeLeft = _roundSeconds;
      _flash = 'لاقي الأكل المتشابه';
      _deal();
    });
    _tick = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.1).clamp(0, _roundSeconds);
        if (timeLeft <= 0) {
          t.cancel();
          _flipBack?.cancel();
          endGame();
        }
      });
    });
  }

  void _deal() {
    final list = <PetFood>[...PetFood.all]..shuffle(_rnd);
    final pick = list.take(_pairs).toList();
    _cards = <PetFood>[...pick, ...pick]..shuffle(_rnd);
    _open.clear();
    _done.clear();
  }

  void _flip(int i) {
    if (!_started || over) return;
    if (_done.contains(i) || _open.contains(i)) return;
    if (_open.length >= 2) return;
    setState(() => _open.add(i));
    if (_open.length < 2) return;
    final a = _open.first;
    final b = _open.last;
    if (_cards[a].id == _cards[b].id) {
      _flipBack?.cancel();
      setState(() {
        _done.addAll(<int>[a, b]);
        _open.clear();
        score += 3;
        _combo++;
        if (_combo > _bestCombo) _bestCombo = _combo;
        _flash = _combo >= 2 ? 'تمام! سلسلة ×$_combo' : 'تمام! +3';
      });
      PetSfx.chirp();
      if (_done.length == _cards.length) {
        setState(() {
          _boards++;
          score += 6;
          timeLeft = (timeLeft + 6).clamp(0, _roundSeconds);
          _flash = 'لوحة كاملة! +6';
          _deal();
        });
      }
    } else {
      _flipBack?.cancel();
      _flipBack = Timer(const Duration(milliseconds: 650), () {
        if (!mounted) return;
        setState(() {
          _open.clear();
          score = (score - 1).clamp(0, 999);
          timeLeft = (timeLeft - 2).clamp(0, _roundSeconds);
          _combo = 0;
          _flash = 'مش نفس الأكل — خصم نقطة وثانيتين';
        });
      });
    }
  }

  Widget _card(int i) {
    final face = _open.contains(i) || _done.contains(i);
    final done = _done.contains(i);
    return GestureDetector(
      key: ValueKey<String>('mem_card_$i'),
      onTap: () => _flip(i),
      behavior: HitTestBehavior.opaque,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: done ? 0.62 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 86,
          height: 96,
          decoration: BoxDecoration(
            color: face
                ? Colors.white.withValues(alpha: 0.95)
                : const Color(0xFF8D6E63).withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: face ? 0.95 : 0.4),
              width: 2,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: face
                ? PetFoodIcon(food: _cards[i], size: 60)
                : Icon(
                    Icons.pets_rounded,
                    size: 30,
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'ذاكرة الأكل · $score',
      hint:
          'اقلّب كارتين: لو نفس الأكل بيفضلوا مفتوحين وتاخد ٣. '
          'لو مختلفين بيتقفلوا تاني وتخسر نقطة وثانيتين. اللوحة كلها = ٦ بونص.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 10),
          if (_started)
            Text(
              _flash,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          const Spacer(),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (var r = 0; r < 4; r++) ...<Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        for (var c = 0; c < 3; c++) ...<Widget>[
                          _card(r * 3 + c),
                          if (c < 2) const SizedBox(width: 12),
                        ],
                      ],
                    ),
                    if (r < 3) const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          const Spacer(),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- مزاج فرفوش

class _MoodGame extends StatefulWidget {
  const _MoodGame();

  @override
  State<_MoodGame> createState() => _MoodGameState();
}

/// مزاج فرفوش: وش فرفوش بيتغيّر، واللاعب يدوس على المزاج الصح من أربعة.
/// الصح بيدي نقطتين، والغلط بيخصم نقطة وثانيتين من الوقت.
class _MoodGameState extends State<_MoodGame> with _GameShell {
  static const double _roundSeconds = 40;

  /// فريمات الردود المرسومة ← اسم المزاج اللي اللاعب يشوفه.
  static const Map<String, String> _moods = <String, String>{
    'sad': 'زعلان',
    'angry': 'عصبي',
    'sleep': 'نايم',
    'laugh': 'مبسوط',
  };

  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  String _mood = 'laugh';
  List<String> _options = <String>[];
  String _flash = '';
  int _combo = 0;
  int _bestCombo = 0;
  int _asked = 0;

  @override
  String get gameId => 'mood';

  int get coins => coinsFor(bonus: _bestCombo >= 2 ? _bestCombo * 2 : 0);

  /// فريمات الأوضاع الأربعة بتتحمّل قبل أول سؤال، عشان الوش مايغيبش لحظة.
  bool _preloaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_preloaded) return;
    _preloaded = true;
    FarfoushRig.preloadReactions(context, _moods.keys.toList());
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _combo = 0;
      _bestCombo = 0;
      _asked = 0;
      timeLeft = _roundSeconds;
      _flash = 'بص على الوش واختار المزاج';
      _next();
    });
    _tick = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.1).clamp(0, _roundSeconds);
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
  }

  void _next() {
    final keys = _moods.keys.toList()..shuffle(_rnd);
    _mood = keys.first;
    final others = keys.skip(1).take(3).toList()..shuffle(_rnd);
    _options = <String>[_moods[_mood]!, for (final k in others) _moods[k]!]
      ..shuffle(_rnd);
    _asked++;
  }

  void _pick(String label) {
    if (!_started || over) return;
    final right = _moods[_mood]!;
    if (label == right) {
      setState(() {
        score += 2;
        _combo++;
        if (_combo > _bestCombo) _bestCombo = _combo;
        _flash = _combo >= 2 ? 'صح! سلسلة ×$_combo' : 'صح! +2';
        _next();
      });
      PetSfx.chirp();
    } else {
      setState(() {
        score = (score - 1).clamp(0, 999);
        _combo = 0;
        timeLeft = (timeLeft - 2).clamp(0, _roundSeconds);
        _flash = 'لأ — ده «$right»';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'مزاج فرفوش · $score',
      hint:
          'وش فرفوش بيتغيّر كل مرة. دوس على المزاج اللي شايفه: زعلان، عصبي، '
          'نايم، أو مبسوط. الصح نقطتين، والغلط بيخصم نقطة وثانيتين.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          if (_started)
            Text(
              _flash,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          const Spacer(),
          if (_started) FarfoushRig(size: 190, reaction: _mood),
          const Spacer(),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (var r = 0; r < 2; r++) ...<Widget>[
                    Row(
                      children: <Widget>[
                        for (var c = 0; c < 2; c++) ...<Widget>[
                          Expanded(child: _moodButton(_options[r * 2 + c])),
                          if (c == 0) const SizedBox(width: 12),
                        ],
                      ],
                    ),
                    if (r == 0) const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _moodButton(String label) {
    return GestureDetector(
      onTap: () => _pick(label),
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 58,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.6),
            width: 2,
          ),
        ),
        child: Text(
          label,
          style: flatCairo(
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: FlatColors.ink,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- قفزة الحبل

class _RopeGame extends StatefulWidget {
  const _RopeGame();

  @override
  State<_RopeGame> createState() => _RopeGameState();
}

/// قفزة الحبل: الحبل بيلف حوالين فرفوش. اللاعب يدوس لما الحبل يوصل رجله،
/// والبدري أو المتأخر بيسيب الحبل يخبطه. الحبل بيسرّع كل ما النقاط تزيد.
class _RopeGameState extends State<_RopeGame> with _GameShell {
  static const double _roundSeconds = 45;

  Timer? _tick;
  bool _started = false;
  double _phase = 0;
  double _jumpT = 0;
  bool _jumpedThisPass = false;
  String _flash = '';
  int _combo = 0;
  int _bestCombo = 0;
  int _jumps = 0;

  @override
  String get gameId => 'rope';

  int get coins => coinsFor(bonus: _bestCombo >= 2 ? _bestCombo * 2 : 0);

  /// اللفة الكاملة بقت أسرع مع النقاط.
  double get _period => (1.55 - score * 0.02).clamp(0.7, 1.55);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _combo = 0;
      _bestCombo = 0;
      _jumps = 0;
      _phase = 0;
      _jumpT = 0;
      _jumpedThisPass = false;
      timeLeft = _roundSeconds;
      _flash = 'استنى الحبل يوصل رجله ودوس';
    });
    _tick = Timer.periodic(const Duration(milliseconds: 16), (t) {
      if (!mounted) return;
      if (timeLeft <= 0) {
        t.cancel();
        endGame();
        return;
      }
      setState(() {
        timeLeft = (timeLeft - 0.016).clamp(0, _roundSeconds);
        _phase += 0.016 / _period;
        if (_jumpT > 0) _jumpT = (_jumpT - 0.055).clamp(0.0, 1.0);
        if (_phase >= 1) {
          _phase -= 1;
          // عدت لفة ومفيش قفزة: الحبل خبطه.
          if (!_jumpedThisPass) {
            score = (score - 1).clamp(0, 999);
            _combo = 0;
            timeLeft = (timeLeft - 1.5).clamp(0, _roundSeconds);
            _flash = 'الحبل خبطك — اقفز في الوقت';
          }
          _jumpedThisPass = false;
        }
      });
    });
  }

  void _jump() {
    if (!_started || over) return;
    final off = (_phase - 0.5).abs();
    if (off < 0.14) {
      setState(() {
        _jumpT = 1;
        _jumpedThisPass = true;
        _jumps++;
        score += 2;
        _combo++;
        if (_combo > _bestCombo) _bestCombo = _combo;
        _flash = _combo >= 2 ? 'قفزة صح! سلسلة ×$_combo' : 'قفزة صح! +2';
      });
      PetSfx.chirp();
    } else {
      setState(() {
        score = (score - 1).clamp(0, 999);
        _combo = 0;
        timeLeft = (timeLeft - 1.5).clamp(0, _roundSeconds);
        _flash = off < 0.5 ? 'بدري شوية — استنى الحبل' : 'متأخر — دوس أسرع';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'قفزة الحبل · $score',
      hint:
          'الحبل بيلف حوالين فرفوش. دوس في أي حتة لما يوصل رجله: +٢. '
          'القفزة البدري أو المتأخرة بتخسرك نقطة ووقت، ولو الحبل عدى من غير '
          'قفزة بيخبطه.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _jump(),
        child: Column(
          children: <Widget>[
            const SizedBox(height: 56),
            if (_started)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFFFFC93C),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            if (_started)
              Text(
                _flash,
                textAlign: TextAlign.center,
                style: flatCairo(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            const Spacer(),
            if (_started)
              SizedBox(
                width: 280,
                height: 280,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    CustomPaint(
                      size: const Size(280, 280),
                      painter: _RopePainter(_phase),
                    ),
                    Transform.translate(
                      offset: Offset(0, -46 * _jumpT),
                      child: const FarfoushRig(size: 150),
                    ),
                  ],
                ),
              ),
            const Spacer(),
            if (_started)
              Text(
                'قفزات: $_jumps',
                style: flatCairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}

/// الحبل: قوس بيتلف حوالين رجل فرفوش، واللمسة الصح لما القوس يبقى تحته.
class _RopePainter extends CustomPainter {
  _RopePainter(this.phase);

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.56);
    final radius = size.width * 0.4;
    final paint = Paint()
      ..color = const Color(0xFF4E342E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(phase * 2 * math.pi);
    // القوس بيبان أملس من فوق ومن تحت، فالشكل بيقرأ كحبل بيلف.
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: radius * 2,
      height: radius * 0.7,
    );
    canvas.drawArc(rect, math.pi, math.pi, false, paint);
    canvas.restore();

    // مقبضين صغيرين على الجنبين.
    final handle = Paint()..color = const Color(0xFF3E2723);
    canvas.drawCircle(center, 6, handle);
  }

  @override
  bool shouldRepaint(_RopePainter old) => old.phase != phase;
}

// ---------------------------------------------------------------- جرى فرفوش

class _RunnerGame extends StatefulWidget {
  const _RunnerGame();

  @override
  State<_RunnerGame> createState() => _RunnerGameState();
}

class _Obs {
  _Obs(this.x);
  double x;
  bool passed = false;
}

class _Coin {
  _Coin(this.x, this.y);
  double x;
  double y;
}

/// جرى فرفوش: عدّاء لا نهائي. الصندوق بييجي من اليمين، والنقرة بتنطّ فرفوش
/// فوقه. العملات في الهوا، والسرعة بتزيد كل ما النقاط تزيد.
class _RunnerGameState extends State<_RunnerGame> with _GameShell {
  static const double _roundSeconds = 45;
  static const double _ground = 0.0;

  Timer? _tick;
  bool _started = false;
  double _y = 0; // 0 = على الأرض، بالسالب = فوق
  double _vy = 0;
  final List<_Obs> _obs = <_Obs>[];
  final List<_Coin> _coins = <_Coin>[];
  double _spawn = 1.0;
  double _coinSpawn = 1.6;
  double _hurt = 0;
  int _combo = 0;
  int _bestCombo = 0;
  int _jumps = 0;

  @override
  String get gameId => 'runner';

  int get coins => coinsFor(bonus: _bestCombo >= 3 ? _bestCombo : 0);

  /// السرعة بتزيد مع النقاط (٠.٤٨ في الثانية لحد ١.٠).
  double get _speed => (0.48 + score * 0.006).clamp(0.48, 1.0);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _combo = 0;
      _bestCombo = 0;
      _jumps = 0;
      _y = 0;
      _vy = 0;
      _hurt = 0;
      _spawn = 0.9;
      _coinSpawn = 1.4;
      _obs.clear();
      _coins.clear();
      timeLeft = _roundSeconds;
    });
    _tick = Timer.periodic(const Duration(milliseconds: 16), (t) {
      if (!mounted) return;
      if (timeLeft <= 0) {
        t.cancel();
        endGame();
        return;
      }
      _step(0.016);
    });
  }

  void _step(double dt) {
    setState(() {
      timeLeft = (timeLeft - dt).clamp(0, _roundSeconds);
      // الجاذبية والنطة.
      _vy += 4.6 * dt;
      _y = (_y + _vy * dt).clamp(-0.34, 0.0);
      if (_y >= 0) {
        _y = 0;
        _vy = 0;
      }
      if (_hurt > 0) _hurt = (_hurt - dt).clamp(0, 1);

      // الصندوق.
      _spawn -= dt;
      if (_spawn <= 0) {
        _obs.add(_Obs(1.08));
        _spawn = (1.35 - score * 0.004).clamp(0.85, 1.35);
      }
      for (final o in _obs) {
        o.x -= _speed * dt;
        if (!o.passed && o.x < 0.16) {
          o.passed = true;
          if (_hurt <= 0) {
            score += 1;
            _combo++;
            if (_combo > _bestCombo) _bestCombo = _combo;
          }
        }
        // خبط: الصندوق عند فرفوش وهو واطي.
        if (_hurt <= 0 && o.x > 0.10 && o.x < 0.26 && _y > -0.13) {
          _hurt = 0.6;
          score = (score - 1).clamp(0, 999);
          _combo = 0;
          timeLeft = (timeLeft - 2).clamp(0, _roundSeconds);
          PetSfx.sad();
        }
      }
      _obs.removeWhere((o) => o.x < -0.15);

      // العملات.
      _coinSpawn -= dt;
      if (_coinSpawn <= 0) {
        // العملة بتطفو فوق الكرتونة بمسافة، مش جواها.
        _coins.add(_Coin(1.06, -0.27 - (_coinSpawn.abs() % 0.05)));
        _coinSpawn = 1.5 + (_spawn % 0.5);
      }
      for (final c in _coins) {
        c.x -= _speed * dt;
        final near = (c.x - 0.18).abs() < 0.07;
        final high = (_y - c.y).abs() < 0.16;
        if (near && high) {
          c.x = -9;
          score += 2;
          PetSfx.chirp();
        }
      }
      _coins.removeWhere((c) => c.x < -0.15);
    });
  }

  void _jump() {
    if (!_started || over) return;
    if (_y >= -0.001) {
      setState(() {
        _vy = -1.05;
        _jumps++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'جرى فرفوش · $score',
      hint:
          'دوس في أي حتة عشان فرفوش ينط فوق الصندوق. العملات في الهوا: '
          'كل عملة +٢، والصندوق اللي تعديه +١. الخبطة بتخصم نقطة وثانيتين، '
          'والسرعة بتزيد كل ما تجمع.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _jump(),
        child: Column(
          children: <Widget>[
            const SizedBox(height: 56),
            if (_started)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFFFFC93C),
                    ),
                  ),
                ),
              ),
            const Spacer(),
            if (_started)
              SizedBox(
                height: 300,
                child: LayoutBuilder(
                  builder: (context, box) {
                    final h = box.maxHeight;
                    final w = box.maxWidth;
                    const laneBottom = 0.88;
                    return Stack(
                      children: <Widget>[
                        // الأرض.
                        Positioned(
                          left: 0,
                          right: 0,
                          top: h * laneBottom,
                          child: Container(height: 4, color: Colors.white70),
                        ),
                        for (final o in _obs)
                          Positioned(
                            left: o.x * w,
                            top: h * laneBottom - 62,
                            child: _crate(62),
                          ),
                        for (final c in _coins)
                          Positioned(
                            left: c.x * w,
                            top: h * laneBottom + c.y * h - 18,
                            child: const _CoinDot(size: 30),
                          ),
                        Positioned(
                          left: 0.10 * w,
                          top: h * laneBottom - 96 + _y * h * 2.4,
                          child: Opacity(
                            opacity: _hurt > 0 ? 0.55 : 1,
                            child: FarfoushRig(size: 96, flying: _y < -0.02),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            if (_started)
              Text(
                'نطات: $_jumps',
                style: flatCairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            const SizedBox(height: 18),
          ],
        ),
      ),
    );
  }

  Widget _crate(double size) {
    return Image.asset(
      'assets/pet_house/crate_wood.webp',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, _, _) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFF8D6E63),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF4E342E), width: 3),
        ),
      ),
    );
  }
}

/// عملة الشلة في اللعبة.
class _CoinDot extends StatelessWidget {
  const _CoinDot({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          colors: <Color>[Color(0xFFFFE082), Color(0xFFF9A825)],
          center: Alignment(-0.35, -0.35),
        ),
        border: Border.all(color: const Color(0xFFB26A00), width: 2),
      ),
    );
  }
}

// ---------------------------------------------------------------- طبطبة

class _BeatNote {
  _BeatNote(this.lane, this.y);
  final int lane;
  double y;
  bool hit = false;
}

/// طبطبة: لعبة إيقاع. النغمات بتنزل في ٤ خطوط، واللاعب بيدوس على الخط لما
/// النغمة توصل السطر. الصح +٢ وسلسلة، والغلط أو النغمة اللي تفوت بتخصم.
class _BeatGame extends StatefulWidget {
  const _BeatGame();

  @override
  State<_BeatGame> createState() => _BeatGameState();
}

class _BeatGameState extends State<_BeatGame> with _GameShell {
  static const double _roundSeconds = 45;
  static const double _line = 0.84;
  static const List<Color> _laneColor = <Color>[
    Color(0xFFEF5350),
    Color(0xFFFFB300),
    Color(0xFF26A69A),
    Color(0xFF5C6BC0),
  ];

  Timer? _tick;
  bool _started = false;
  final List<_BeatNote> _notes = <_BeatNote>[];
  final List<double> _flashAt = <double>[0, 0, 0, 0];
  double _spawn = 0.6;
  double _bounce = 0;
  String _flash = '';
  int _combo = 0;
  int _bestCombo = 0;
  int _hits = 0;
  int _misses = 0;

  @override
  String get gameId => 'beat';

  int get coins => coinsFor(bonus: _bestCombo >= 3 ? _bestCombo * 2 : 0);

  /// النغمة بتوصل أسرع كل ما النقاط تزيد.
  double get _fall => (0.42 + score * 0.004).clamp(0.42, 0.85);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _combo = 0;
      _bestCombo = 0;
      _hits = 0;
      _misses = 0;
      _spawn = 0.35;
      _bounce = 0;
      _flash = 'دوس على الخط لما النغمة توصل السطر';
      _notes.clear();
      timeLeft = _roundSeconds;
    });
    _tick = Timer.periodic(const Duration(milliseconds: 16), (t) {
      if (!mounted) return;
      if (timeLeft <= 0) {
        t.cancel();
        endGame();
        return;
      }
      _step(0.016);
    });
  }

  void _step(double dt) {
    setState(() {
      timeLeft = (timeLeft - dt).clamp(0, _roundSeconds);
      if (_bounce > 0) _bounce = (_bounce - dt * 3).clamp(0, 1);
      for (var i = 0; i < 4; i++) {
        if (_flashAt[i] > 0) _flashAt[i] = (_flashAt[i] - dt * 3).clamp(0, 1);
      }
      _spawn -= dt;
      if (_spawn <= 0) {
        final lane = (_hits + _misses + _notes.length) % 4;
        _notes.add(_BeatNote(lane, 0));
        _spawn = (0.92 - score * 0.004).clamp(0.5, 0.92);
      }
      for (final n in _notes) {
        n.y += _fall * dt;
        if (!n.hit && n.y > _line + 0.10) {
          n.hit = true;
          _misses++;
          score = (score - 1).clamp(0, 999);
          _combo = 0;
          _flash = 'فاتتك نغمة';
        }
      }
      _notes.removeWhere((n) => n.y > 1.05);
    });
  }

  void _tap(int lane) {
    if (!_started || over) return;
    _BeatNote? best;
    var bestD = 1.0;
    for (final n in _notes) {
      if (n.hit || n.lane != lane) continue;
      final d = (n.y - _line).abs();
      if (d < bestD) {
        bestD = d;
        best = n;
      }
    }
    if (best != null && bestD < 0.13) {
      setState(() {
        best!.hit = true;
        _flashAt[lane] = 1;
        _bounce = 1;
        _hits++;
        score += 2;
        _combo++;
        if (_combo > _bestCombo) _bestCombo = _combo;
        _flash = _combo >= 3 ? 'إيقاع! سلسلة ×$_combo' : 'تمام! +2';
      });
      PetSfx.chirp();
    } else {
      setState(() {
        score = (score - 1).clamp(0, 999);
        _combo = 0;
        timeLeft = (timeLeft - 1).clamp(0, _roundSeconds);
        _flash = 'بدري أو متأخر';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'طبطبة · $score',
      hint:
          '٤ خطوط، والنغمات بتنزل عليهم. دوس على الخط لما النغمة توصل السطر '
          'الأبيض: +٢ وسلسلة. اللمسة الغلط أو النغمة اللي تفوت بتخصم.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 6),
          if (_started)
            Text(
              _flash,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          const SizedBox(height: 6),
          if (_started)
            Transform.translate(
              offset: Offset(0, -14 * _bounce),
              child: const FarfoushRig(size: 92),
            ),
          const SizedBox(height: 4),
          if (_started)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26),
                child: Column(
                  children: <Widget>[
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final w = box.maxWidth;
                          final h = box.maxHeight;
                          final laneW = w / 4;
                          return Stack(
                            children: <Widget>[
                              for (var i = 0; i < 4; i++)
                                Positioned(
                                  left: i * laneW + 4,
                                  top: 0,
                                  bottom: 0,
                                  width: laneW - 8,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.10 + 0.25 * _flashAt[i],
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _laneColor[i].withValues(
                                          alpha: 0.55,
                                        ),
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                ),
                              for (final n in _notes)
                                if (!n.hit)
                                  Positioned(
                                    left: n.lane * laneW + 12,
                                    top: n.y * h - 16,
                                    width: laneW - 24,
                                    height: 30,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: <Color>[
                                            _laneColor[n.lane].withValues(
                                              alpha: 0.95,
                                            ),
                                            _laneColor[n.lane],
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: <BoxShadow>[
                                          BoxShadow(
                                            color: _laneColor[n.lane]
                                                .withValues(alpha: 0.45),
                                            blurRadius: 10,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              Positioned(
                                left: 0,
                                right: 0,
                                top: h * _line,
                                child: Container(
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(3),
                                    boxShadow: <BoxShadow>[
                                      BoxShadow(
                                        color: Colors.white.withValues(
                                          alpha: 0.6,
                                        ),
                                        blurRadius: 12,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        for (var i = 0; i < 4; i++) ...<Widget>[
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _tap(i),
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                height: 56,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _laneColor[i].withValues(
                                    alpha: 0.85 + 0.15 * _flashAt[i],
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.5),
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.touch_app_rounded,
                                  color: Colors.white,
                                  size: 24,
                                ),
                              ),
                            ),
                          ),
                          if (i < 3) const SizedBox(width: 8),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
          if (!_started) const Spacer(),
        ],
      ),
    );
  }
}

class _FallingFood {
  _FallingFood(this.x, this.type);

  double x;
  double y = -0.1;
  final int type;
  bool done = false;
}

/// سلّة مرسومة بستايل البيت: خشب بحواف وضل، مش مستطيل فلات.
class _BasketPainter extends CustomPainter {
  const _BasketPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = Path()
      ..moveTo(4, h * 0.22)
      ..lineTo(w - 4, h * 0.22)
      ..lineTo(w - 14, h - 2)
      ..lineTo(14, h - 2)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFFC08A4E), Color(0xFF8A5A2E)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    final weave = Paint()
      ..color = const Color(0xFF6B421F).withValues(alpha: 0.55)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    for (var i = 1; i <= 3; i++) {
      final y = h * 0.22 + (h * 0.78) * (i / 4);
      final inset = 4 + (w * 0.02) * i;
      canvas.drawLine(Offset(inset, y), Offset(w - inset, y), weave);
    }
    for (var i = 1; i <= 5; i++) {
      final x = w * (i / 6);
      canvas.drawLine(
        Offset(x, h * 0.24),
        Offset(w / 2 + (x - w / 2) * 0.86, h - 4),
        weave,
      );
    }
    final rim = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, w, h * 0.26),
      Radius.circular(h * 0.13),
    );
    canvas.drawRRect(
      rim,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFFD9A063), Color(0xFFA9703C)],
        ).createShader(Rect.fromLTWH(0, 0, w, h * 0.26)),
    );
    canvas.drawRRect(
      rim,
      Paint()
        ..color = const Color(0xFF5E3A1C).withValues(alpha: 0.7)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      body,
      Paint()
        ..color = const Color(0xFF5E3A1C).withValues(alpha: 0.7)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    canvas.drawOval(
      Rect.fromLTWH(w * 0.08, h * 0.94, w * 0.84, h * 0.12),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
  }

  @override
  bool shouldRepaint(covariant _BasketPainter oldDelegate) => false;
}

/// لمّة الأكل: فرفوش بيطلب أكل معيّن، والسلّة بتتحرك باللمس أو بالسحب.
/// اللي يلقط المطلوب +٢ وسلسلة، والغلط بيخصم، والوقت ٤٥ ثانية.
class _CatchGame extends StatefulWidget {
  const _CatchGame();

  @override
  State<_CatchGame> createState() => _CatchGameState();
}

class _CatchGameState extends State<_CatchGame> with _GameShell {
  static const double _roundSeconds = 45;
  static const double _basketLine = 0.86;

  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  double _bx = 0.5;
  final List<_FallingFood> _food = <_FallingFood>[];
  double _spawn = 0.6;
  String _flash = '';
  int _combo = 0;
  int _bestCombo = 0;
  int _caught = 0;
  int _wrong = 0;
  int _want = 0;
  int _wantLeft = 4;

  @override
  String get gameId => 'catch';

  int get coins => coinsFor(bonus: _bestCombo >= 3 ? _bestCombo * 2 : 0);

  double get _fall => (0.32 + score * 0.005).clamp(0.32, 0.78);

  PetFood get _wanted => PetFood.all[_want];

  bool _precached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    for (final f in PetFood.all) {
      precacheImage(AssetImage(f.image), context);
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _combo = 0;
      _bestCombo = 0;
      _caught = 0;
      _wrong = 0;
      _bx = 0.5;
      _want = _rnd.nextInt(PetFood.all.length);
      _wantLeft = 4;
      _spawn = 0.3;
      _flash = 'حرّك السلّة والتقط ${_wanted.name}';
      _food.clear();
      timeLeft = _roundSeconds;
    });
    _tick = Timer.periodic(const Duration(milliseconds: 16), (t) {
      if (!mounted) return;
      if (timeLeft <= 0) {
        t.cancel();
        endGame();
        return;
      }
      _step(0.016);
    });
  }

  void _step(double dt) {
    var got = false;
    setState(() {
      timeLeft = (timeLeft - dt).clamp(0, _roundSeconds);
      _spawn -= dt;
      if (_spawn <= 0) {
        final type = _rnd.nextDouble() < 0.82
            ? _want
            : _rnd.nextInt(PetFood.all.length);
        _food.add(_FallingFood(0.10 + _rnd.nextDouble() * 0.80, type));
        _spawn = (0.95 - score * 0.006).clamp(0.55, 0.95);
      }
      for (final f in _food) {
        f.y += _fall * dt;
        if (f.done) continue;
        final inBasket =
            f.y >= _basketLine &&
            f.y <= _basketLine + 0.12 &&
            (f.x - _bx).abs() < 0.13;
        if (inBasket) {
          f.done = true;
          if (f.type == _want) {
            score += 2;
            _caught++;
            _combo++;
            got = true;
            if (_combo > _bestCombo) _bestCombo = _combo;
            _flash = _combo >= 3 ? 'سلسلة ×$_combo' : 'لقمة! +2';
            _wantLeft--;
            if (_wantLeft <= 0) {
              _want =
                  (_want + 1 + _rnd.nextInt(PetFood.all.length - 1)) %
                  PetFood.all.length;
              _wantLeft = 4;
              _flash = 'طلب جديد: ${_wanted.name}';
            }
          } else {
            score = (score - 1).clamp(0, 999);
            _wrong++;
            _combo = 0;
            _flash = 'غلط! المطلوب: ${_wanted.name}';
          }
        } else if (f.y > 1.06) {
          f.done = true;
        }
      }
      _food.removeWhere((f) => f.done || f.y > 1.1);
    });
    if (got) PetSfx.chirp();
  }

  /// الملعب ٦٢٪ من عرض الشاشة: بعرض الأوضة كلها السلّة مش بتلحق الأكل.
  double _fieldWidth(BuildContext c) => MediaQuery.sizeOf(c).width * 0.62;

  void _move(double nx) {
    if (!_started || over) return;
    setState(() => _bx = nx.clamp(0.12, 0.88));
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'لمّة الأكل · $score',
      hint:
          'فرفوش بيطلب أكل. حرّك السلّة باللمس أو بالسحب والتقط المطلوب بس: '
          'الطلب +٢ وسلسلة، والغلط بيخصم، وكل ٤ لقطات بيطلب حاجة جديدة.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 6),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const FarfoushRig(size: 56),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFFC08A4E),
                        width: 2,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        PetFoodIcon(food: _wanted, size: 34),
                        const SizedBox(width: 6),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              'عايز ${_wanted.name}',
                              style: flatCairo(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: FlatColors.ink,
                              ),
                            ),
                            Text(
                              'فاضل $_wantLeft',
                              style: flatCairo(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: FlatColors.ink.withValues(alpha: 0.55),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          if (_started)
            Text(
              _flash,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          if (_started)
            Text(
              'لقطت $_caught · غلط $_wrong',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ),
          const SizedBox(height: 6),
          if (_started)
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  (MediaQuery.sizeOf(context).width - _fieldWidth(context)) / 2,
                  0,
                  (MediaQuery.sizeOf(context).width - _fieldWidth(context)) / 2,
                  10,
                ),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final w = box.maxWidth;
                    final h = box.maxHeight;
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                          width: 1.4,
                        ),
                      ),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) => _move(d.localPosition.dx / w),
                        onHorizontalDragUpdate: (d) =>
                            _move(d.localPosition.dx / w),
                        child: Stack(
                          children: <Widget>[
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              height: 26,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: <Color>[
                                      Colors.white.withValues(alpha: 0.06),
                                      Colors.black.withValues(alpha: 0.38),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            for (final f in _food)
                              Positioned(
                                left: f.x * w - 24,
                                top: f.y * h - 24,
                                width: 48,
                                height: 48,
                                child: PetFoodIcon(
                                  food: PetFood.all[f.type],
                                  size: 48,
                                ),
                              ),
                            Positioned(
                              left: _bx * w - 55,
                              top: h * _basketLine - 10,
                              width: 110,
                              height: 56,
                              child: const CustomPaint(
                                painter: _BasketPainter(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          if (!_started) const Spacer(),
        ],
      ),
    );
  }
}

class _DartMark {
  _DartMark(this.x, this.y, this.points);

  final double x;
  final double y;
  final int points;
  double life = 1;
}

/// هدف مرسوم بستايل البيت: حلقات على حامل خشب.
class _TargetPainter extends CustomPainter {
  const _TargetPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.width / 2);
    final r = size.width / 2;
    // الهدف معلّق على الحيطة بحبل ومسمار، مش حامل جوه الترابيزة.
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, 14),
      Paint()
        ..color = const Color(0xFF6B421F)
        ..strokeWidth = 2.4,
    );
    canvas.drawCircle(
      Offset(size.width / 2, 4),
      4,
      Paint()..color = const Color(0xFF3E2723),
    );
    final rings = <Color>[
      const Color(0xFFB94A3C),
      const Color(0xFFF3E3C3),
      const Color(0xFFB94A3C),
      const Color(0xFFF3E3C3),
      const Color(0xFFC0451F),
    ];
    for (var i = 0; i < rings.length; i++) {
      final rr = r * (1 - i * 0.19);
      canvas.drawCircle(
        c.translate(0, 0),
        rr,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              rings[i],
              Color.lerp(rings[i], const Color(0xFF3E2723), 0.18)!,
            ],
          ).createShader(Rect.fromCircle(center: c, radius: rr)),
      );
    }
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = const Color(0xFF3E2723).withValues(alpha: 0.75)
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke,
    );
    // ضل خفيف تحت الهدف
    canvas.drawOval(
      Rect.fromLTWH(
        size.width * 0.1,
        size.height * 0.94,
        size.width * 0.8,
        size.height * 0.1,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
  }

  @override
  bool shouldRepaint(covariant _TargetPainter oldDelegate) => false;
}

/// دقة التصويب: هدف بيتحرك يمين وشمال، وخط تصويب بيتحرك بسرعة تانية.
/// دوس «ارمي» لما الخط يبقى على الهدف: النص +١٠، والقريب +٥، والطرف +٢.
class _AimGame extends StatefulWidget {
  const _AimGame();

  @override
  State<_AimGame> createState() => _AimGameState();
}

class _AimGameState extends State<_AimGame> with _GameShell {
  static const double _roundSeconds = 45;

  Timer? _tick;
  bool _started = false;
  double _tx = 0.5;
  double _tv = 0.5;
  double _ax = 0.2;
  double _av = 0.75;
  final List<_DartMark> _marks = <_DartMark>[];
  int _shots = 0;
  int _hits = 0;
  int _bulls = 0;
  String _flash = '';

  @override
  String get gameId => 'aim';

  int get coins => coinsFor(bonus: _bulls >= 3 ? _bulls * 2 : 0);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _shots = 0;
      _hits = 0;
      _bulls = 0;
      _tx = 0.5;
      _tv = 0.45;
      _ax = 0.15;
      _av = 0.7;
      _flash = 'استنى الخط ما يبقى على الهدف ودوس ارمي';
      _marks.clear();
      timeLeft = _roundSeconds;
    });
    _tick = Timer.periodic(const Duration(milliseconds: 16), (t) {
      if (!mounted) return;
      if (timeLeft <= 0) {
        t.cancel();
        endGame();
        return;
      }
      _step(0.016);
    });
  }

  void _step(double dt) {
    setState(() {
      timeLeft = (timeLeft - dt).clamp(0, _roundSeconds);
      _tx += _tv * dt;
      if (_tx > 0.86) {
        _tx = 0.86;
        _tv = -_tv;
      } else if (_tx < 0.14) {
        _tx = 0.14;
        _tv = -_tv;
      }
      _ax += _av * dt;
      if (_ax > 0.95) {
        _ax = 0.95;
        _av = -_av;
      } else if (_ax < 0.05) {
        _ax = 0.05;
        _av = -_av;
      }
      for (final m in _marks) {
        m.life = (m.life - dt * 0.8).clamp(0, 1);
      }
      _marks.removeWhere((m) => m.life <= 0);
    });
  }

  void _fire() {
    if (!_started || over) return;
    final d = (_ax - _tx).abs();
    final pts = d < 0.035
        ? 10
        : d < 0.075
        ? 5
        : d < 0.13
        ? 2
        : 0;
    setState(() {
      _shots++;
      score += pts;
      if (pts > 0) {
        _hits++;
        _marks.add(_DartMark(_ax, 0.26, pts));
      }
      if (pts == 10) {
        _bulls++;
        _flash = 'في النص! +10';
      } else if (pts == 5) {
        _flash = 'قريب! +5';
      } else if (pts == 2) {
        _flash = 'على الطرف +2';
      } else {
        _flash = 'برّه الهدف';
      }
      _tv = (_tv.abs() + 0.04) * (_tv.isNegative ? -1 : 1);
      _av = (_av.abs() + 0.05) * (_av.isNegative ? -1 : 1);
    });
    if (pts > 0) PetSfx.chirp();
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'دقة التصويب · $score',
      hint:
          'الهدف بيتحرك، وخط التصويب بيتحرك بسرعة تانية. دوس «ارمي» لما الخط '
          'يعدّي على نص الهدف: النص +١٠، القريب +٥، الطرف +٢.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 6),
          if (_started)
            Text(
              _flash,
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          if (_started)
            Text(
              'رميات $_shots · أصابت $_hits · نص الهدف $_bulls',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ),
          const SizedBox(height: 8),
          if (_started)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final w = box.maxWidth;
                    final h = box.maxHeight;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _fire,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                            width: 1.4,
                          ),
                        ),
                        child: Stack(
                          children: <Widget>[
                            Positioned(
                              left: _tx * w - 55,
                              top: h * 0.26 - 55,
                              width: 110,
                              height: 110,
                              child: const CustomPaint(
                                painter: _TargetPainter(),
                              ),
                            ),
                            for (final m in _marks)
                              Positioned(
                                left: m.x * w - 16,
                                top: m.y * h - 16,
                                width: 32,
                                height: 32,
                                child: Opacity(
                                  opacity: m.life,
                                  child: Container(
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.92,
                                      ),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: const Color(0xFFB94A3C),
                                        width: 2,
                                      ),
                                    ),
                                    child: Text(
                                      '+${m.points}',
                                      style: flatCairo(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        color: const Color(0xFFB94A3C),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Positioned(
                              left: _ax * w - 2,
                              top: 0,
                              bottom: 0,
                              width: 4,
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: <Color>[
                                      Colors.white.withValues(alpha: 0.1),
                                      Colors.white.withValues(alpha: 0.95),
                                      Colors.white.withValues(alpha: 0.1),
                                    ],
                                  ),
                                  boxShadow: <BoxShadow>[
                                    BoxShadow(
                                      color: Colors.white.withValues(
                                        alpha: 0.5,
                                      ),
                                      blurRadius: 10,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 6,
                              child: Center(
                                child: GestureDetector(
                                  onTap: _fire,
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    height: 54,
                                    width: 190,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFB300),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.7,
                                        ),
                                        width: 2,
                                      ),
                                      boxShadow: <BoxShadow>[
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.25,
                                          ),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      'ارمي',
                                      style: flatCairo(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                        color: const Color(0xFF3E2723),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          if (!_started) const Spacer(),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- نفخ الريشة
/// نفخ الريشة: حركة واحدة — دوس وافضل ماسك، والريشة تفضل طايرة.
/// الجولة ٤٠ ثانية، والنقط بتزيد وهي في النص الدهبي (ضعف).
class _FeatherGame extends StatefulWidget {
  const _FeatherGame({super.key});

  @override
  State<_FeatherGame> createState() => _FeatherGameState();
}

class _FeatherGameState extends State<_FeatherGame> with _GameShell {
  static const double _roundSeconds = 40;

  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  bool _holding = false;
  double _x = 0.5;
  double _y = 0.34;
  double _vx = 0;
  double _vy = 0.08;
  double _scoreF = 0;
  int _lives = 3;
  String _flash = '';

  @override
  String get gameId => 'feather';

  int get coins => coinsFor(bonus: _lives > 0 ? _lives * 2 : 0);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _scoreF = 0;
      timeLeft = _roundSeconds;
      _lives = 3;
      _x = 0.5;
      _y = 0.44;
      _vx = 0;
      _vy = 0.05;
      _holding = false;
      _flash = '';
    });
    _tick = Timer.periodic(const Duration(milliseconds: 50), (t) {
      if (!mounted) return;
      setState(() {
        const double dt = 0.05;
        timeLeft = (timeLeft - dt).clamp(0.0, _roundSeconds);
        _vy += 0.33 * dt;
        if (_holding) {
          _vy -= 1.12 * dt;
          _vx += (_rnd.nextDouble() - 0.5) * 0.9 * dt;
        }
        _vx = (_vx * 0.99).clamp(-0.34, 0.34);
        _x += _vx * dt;
        _y += _vy * dt;
        if (_x < 0.13) {
          _x = 0.13;
          _vx = -_vx * 0.6;
        } else if (_x > 0.87) {
          _x = 0.87;
          _vx = -_vx * 0.6;
        }
        if (_y < 0.10) {
          _y = 0.10;
          _vy = 0.06;
        }
        if (_flash.isNotEmpty && _y < 0.5) _flash = '';
        if (_y < 0.90) {
          final bool golden = _y > 0.34 && _y < 0.66;
          _scoreF += dt * (golden ? 2 : 1);
          score = _scoreF.floor();
        } else {
          _lives--;
          _flash = _lives > 0 ? 'وقعت! فاضل $_lives' : 'خلصت المحاولات';
          _x = 0.5;
          _y = 0.44;
          _vx = 0;
          _vy = -0.18;
          if (_lives <= 0) {
            t.cancel();
            endGame();
          }
        }
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'نفخ الريشة · $score',
      hint:
          'دوس وافضل ماسك عشان تنفخ، والريشة تفضل في الهوا. كل ثانية وهي طايرة '
          'بنقطة، ولما تبقى في النص الدهبي بنقطتين. وقعت ٣ مرات تخلص الجولة.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
          if (_started)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
              child: Row(
                children: <Widget>[
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 4),
                      child: Icon(
                        i < _lives
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 18,
                        color: i < _lives
                            ? const Color(0xFFFF6B6B)
                            : Colors.white38,
                      ),
                    ),
                  const Spacer(),
                  if (_flash.isNotEmpty)
                    Text(
                      _flash,
                      style: flatCairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: Listener(
              onPointerDown: (_) {
                if (!_started || over) return;
                setState(() => _holding = true);
              },
              onPointerUp: (_) => setState(() => _holding = false),
              onPointerCancel: (_) => setState(() => _holding = false),
              child: LayoutBuilder(
                builder: (context, c) => CustomPaint(
                  size: Size(c.maxWidth, c.maxHeight),
                  painter: _FeatherPainter(
                    x: _x,
                    y: _y,
                    vx: _vx,
                    holding: _holding,
                    t: timeLeft,
                    started: _started,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
            child: Text(
              _started
                  ? (_holding ? 'نفس… سيب بالراحة' : 'دوس وامسك عشان تنفخ')
                  : 'دوس «يلا نلعب» وابدأ',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ريشة مرسومة بإيد: قصب منحني، بارب، وظل خفيف. مع دوّامات نفس وقت الضغط.
class _FeatherPainter extends CustomPainter {
  _FeatherPainter({
    required this.x,
    required this.y,
    required this.vx,
    required this.holding,
    required this.t,
    required this.started,
  });

  final double x;
  final double y;
  final double vx;
  final bool holding;
  final double t;
  final bool started;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect area = Offset.zero & size;
    // شريط النص الدهبي: مكان النقط المضاعفة.
    final double top = size.height * 0.34;
    final double bot = size.height * 0.66;
    final Paint band = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0x00FFC93C),
          Color(0x33FFC93C),
          Color(0x00FFC93C),
        ],
      ).createShader(Rect.fromLTRB(0, top, size.width, bot));
    canvas.drawRect(Rect.fromLTRB(0, top, size.width, bot), band);
    final Paint line = Paint()
      ..color = const Color(0x55FFC93C)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, top), Offset(size.width, top), line);
    canvas.drawLine(Offset(0, bot), Offset(size.width, bot), line);

    // دوّامات نفس وقت الضغط.
    if (holding) {
      final Paint wind = Paint()
        ..color = const Color(0x55FFFFFF)
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 4; i++) {
        final double yy = size.height * (0.92 - i * 0.07) - (t * 40 % 20);
        final double amp = 10 + i * 3.0;
        final Path p = Path()..moveTo(size.width * 0.5 - amp * 3, yy);
        for (var s = 1; s <= 6; s++) {
          final double dx = size.width * 0.5 - amp * 3 + s * amp;
          p.quadraticBezierTo(dx - amp / 2, yy + (s.isEven ? -8 : 8), dx, yy);
        }
        canvas.drawPath(p, wind);
      }
    }

    // الريشة.
    final Offset c = Offset(size.width * x, size.height * y);
    final double tilt = (vx * 1.6).clamp(-0.5, 0.5);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(tilt);
    const double L = 64;
    const double W = 19;
    final Path feather = Path()
      ..moveTo(0, -L)
      ..cubicTo(W, -L * 0.55, W * 0.8, L * 0.15, 0, L)
      ..cubicTo(-W * 0.8, L * 0.15, -W, -L * 0.55, 0, -L);
    canvas.drawShadow(feather, const Color(0x66000000), 4, false);
    canvas.drawPath(
      feather,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFFFFFEF8),
            Color(0xFFF6E7C4),
            Color(0xFFC9A567),
          ],
        ).createShader(Rect.fromLTWH(-W, -L, W * 2, L * 2)),
    );
    final Paint barb = Paint()
      ..color = const Color(0x66A8895C)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    for (var i = -3; i <= 3; i++) {
      final double yy = i * (L / 5);
      canvas.drawLine(Offset(0, yy), Offset(W * 0.72, yy - 4), barb);
      canvas.drawLine(Offset(0, yy), Offset(-W * 0.72, yy - 4), barb);
    }
    final Paint spine = Paint()
      ..color = const Color(0xFFB99A63)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(0, -L), const Offset(0, L), spine);
    canvas.restore();

    if (!started) {
      canvas.drawRect(area, Paint()..color = const Color(0x66000000));
    }
  }

  @override
  bool shouldRepaint(_FeatherPainter old) =>
      old.x != x || old.y != y || old.holding != holding || old.t != t;
}

// ---------------------------------------------------------------- برج الصناديق
/// برج الصناديق: دوسة واحدة — الصندوق بيتحرك، دوس وهو فوق اللي تحته.
/// الجزء اللي بيطلع برّه بيقع، ولو مفيش تداخل خلصت الجولة. النقط = طول البرج.
class _TowerGame extends StatefulWidget {
  const _TowerGame({super.key});

  @override
  State<_TowerGame> createState() => _TowerGameState();
}

class _TowerBox {
  _TowerBox(this.x, this.w, {this.perfect = false});

  double x;
  double w;
  bool perfect;
}

class _TowerGameState extends State<_TowerGame> with _GameShell {
  static const double _roundSeconds = 40;

  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  final List<_TowerBox> _stack = <_TowerBox>[];
  double _mx = 0;
  double _mw = 0.46;
  int _dir = 1;
  double _speed = 0.42;
  int _perfect = 0;
  String _flash = '';

  @override
  String get gameId => 'tower';

  int get coins => coinsFor(bonus: _perfect * 2);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _perfect = 0;
      timeLeft = _roundSeconds;
      _stack
        ..clear()
        ..add(_TowerBox(0.27, 0.46));
      _mx = 0;
      _mw = 0.46;
      _dir = 1;
      _speed = 0.42;
      _flash = '';
    });
    _tick = Timer.periodic(const Duration(milliseconds: 30), (t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.03).clamp(0.0, _roundSeconds);
        _mx += _dir * _speed * 0.03;
        if (_mx <= 0) {
          _mx = 0;
          _dir = 1;
        } else if (_mx + _mw >= 1) {
          _mx = 1 - _mw;
          _dir = -1;
        }
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
  }

  void _drop() {
    if (!_started || over) return;
    final _TowerBox below = _stack.last;
    final double left = math.max(_mx, below.x);
    final double right = math.min(_mx + _mw, below.x + below.w);
    final double overlap = right - left;
    if (overlap <= 0.02) {
      setState(() => _flash = 'طاحت!');
      _tick?.cancel();
      endGame();
      return;
    }
    final bool perfect = (overlap - _mw).abs() < 0.035;
    setState(() {
      _stack.add(_TowerBox(left, overlap, perfect: perfect));
      score += perfect ? 2 : 1;
      if (perfect) {
        _perfect++;
        _flash = 'تمام! +٢';
      } else {
        _flash = '';
      }
      _mw = overlap;
      _mx = _mx < 0.5 ? 0 : 1 - _mw;
      _dir = _mx == 0 ? 1 : -1;
      _speed = (_speed + 0.03).clamp(0.42, 1.1);
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'برج الصناديق · $score',
      hint:
          'الصندوق بيتحرك يمين وشمال، دوس وهو فوق اللي تحته. الجزء اللي يطلع برّه '
          'بيقع والبرج بيضيق، ولو مبقاش فيه تداخل تخلص الجولة. فوق بعضه بالظبط = +٢.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
          if (_started)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
              child: Row(
                children: <Widget>[
                  Text(
                    'الطول ${_stack.length}',
                    style: flatCairo(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  if (_flash.isNotEmpty)
                    Text(
                      _flash,
                      style: flatCairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFFFFE082),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => _drop(),
              child: LayoutBuilder(
                builder: (context, c) => CustomPaint(
                  size: Size(c.maxWidth, c.maxHeight),
                  painter: _TowerPainter(
                    stack: List<_TowerBox>.of(_stack),
                    movingX: _mx,
                    movingW: _mw,
                    started: _started,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
            child: Text(
              _started ? 'دوس تسقّط الصندوق' : 'دوس «يلا نلعب» وابدأ',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// صناديق خشب مرسومة: تدرّج دافي، حواف غامقة، وخط فاتح على الوش.
class _TowerPainter extends CustomPainter {
  _TowerPainter({
    required this.stack,
    required this.movingX,
    required this.movingW,
    required this.started,
  });

  final List<_TowerBox> stack;
  final double movingX;
  final double movingW;
  final bool started;

  @override
  void paint(Canvas canvas, Size size) {
    // ستارة خفيفة تحت: الترابيزة والنبات يفضلوا ورا البرج مش قصاده.
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.34, size.width, size.height * 0.66),
      Paint()
        ..shader =
            const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0x00000000), Color(0x66000000)],
            ).createShader(
              Rect.fromLTWH(
                0,
                size.height * 0.34,
                size.width,
                size.height * 0.66,
              ),
            ),
    );
    final double bh = math.min(size.height * 0.088, 54);
    final double baseY = size.height * 0.88;

    void crate(double left, double w, double y, {bool perfect = false}) {
      final Rect r = Rect.fromLTWH(left, y - bh, w, bh - 3);
      final RRect rr = RRect.fromRectAndRadius(r, const Radius.circular(6));
      canvas.drawShadow(
        Path()..addRRect(rr),
        const Color(0x77000000),
        5,
        false,
      );
      canvas.drawRRect(
        rr,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFFE8A75C),
              Color(0xFFBE7C3A),
              Color(0xFF7C4A22),
            ],
          ).createShader(r),
      );
      final Paint edge = Paint()
        ..color = const Color(0xFF6B4220)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      canvas.drawRRect(rr, edge);
      // حرف فاتح فوق (شكل الصندوق) وخط خشب.
      canvas.drawLine(
        Offset(r.left + 3, r.top + 2.5),
        Offset(r.right - 3, r.top + 2.5),
        Paint()
          ..color = const Color(0x88FFE9C9)
          ..strokeWidth = 2,
      );
      canvas.drawLine(
        Offset(r.left + r.width * 0.5, r.top + 5),
        Offset(r.left + r.width * 0.5, r.bottom - 4),
        Paint()
          ..color = const Color(0x22703F17)
          ..strokeWidth = 1.2,
      );
      // خط الوش الفاتح
      canvas.drawLine(
        Offset(r.left + 6, r.top + r.height * 0.34),
        Offset(r.right - 6, r.top + r.height * 0.34),
        Paint()
          ..color = const Color(0x55FFF3DC)
          ..strokeWidth = 1.4,
      );
      if (perfect) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(r.deflate(1.5), const Radius.circular(5)),
          Paint()
            ..color = const Color(0xFFFFD54F)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }

    for (var i = 0; i < stack.length; i++) {
      final _TowerBox b = stack[i];
      crate(
        b.x * size.width,
        b.w * size.width,
        baseY - i * bh,
        perfect: b.perfect,
      );
    }
    if (started) {
      crate(
        movingX * size.width,
        movingW * size.width,
        baseY - stack.length * bh,
      );
    }
    // أرضية خشب
    canvas.drawRect(
      Rect.fromLTWH(0, baseY, size.width, size.height - baseY),
      Paint()
        ..shader =
            const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0xFF7A4E2B), Color(0xFF4A2C15)],
            ).createShader(
              Rect.fromLTWH(0, baseY, size.width, size.height - baseY),
            ),
    );
  }

  @override
  bool shouldRepaint(_TowerPainter old) =>
      old.movingX != movingX || old.stack.length != stack.length;
}

// ---------------------------------------------------------------- عدّ الفرفوشات
/// عدّ الفرفوشات: دوسة واحدة — الفرفوشات بتظهر لحظة، عدّهم ودوس على الرقم.
class _CountGame extends StatefulWidget {
  const _CountGame({super.key});

  @override
  State<_CountGame> createState() => _CountGameState();
}

class _CountGameState extends State<_CountGame> with _GameShell {
  static const double _roundSeconds = 45;

  final math.Random _rnd = math.Random();
  Timer? _tick;
  Timer? _hide;
  bool _started = false;
  int _count = 0;
  List<Offset> _spots = <Offset>[];
  List<int> _options = <int>[];
  bool _showing = false;
  int _streak = 0;
  String _flash = '';
  int? _picked;

  @override
  String get gameId => 'count';

  int get coins => coinsFor(bonus: _streak >= 3 ? _streak : 0);

  @override
  void dispose() {
    _tick?.cancel();
    _hide?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _streak = 0;
      timeLeft = _roundSeconds;
      _flash = '';
      _picked = null;
    });
    _tick = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.1).clamp(0.0, _roundSeconds);
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
    _nextRound();
  }

  void _nextRound() {
    final double progress = 1 - (timeLeft / _roundSeconds);
    final int maxN = progress < 0.34 ? 5 : (progress < 0.7 ? 7 : 9);
    final int n = 3 + _rnd.nextInt(maxN - 2);
    final List<Offset> spots = <Offset>[];
    var guard = 0;
    while (spots.length < n && guard < 400) {
      guard++;
      final Offset p = Offset(
        0.12 + _rnd.nextDouble() * 0.76,
        0.14 + _rnd.nextDouble() * 0.70,
      );
      if (spots.every((q) => (q - p).distance > 0.17)) spots.add(p);
    }
    final Set<int> opts = <int>{n};
    while (opts.length < 3) {
      final int c = n + _rnd.nextInt(5) - 2;
      if (c > 0) opts.add(c);
    }
    final List<int> options = opts.toList()..shuffle(_rnd);
    setState(() {
      _count = n;
      _spots = spots;
      _options = options;
      _showing = true;
      _picked = null;
      _flash = '';
    });
    _hide?.cancel();
    _hide = Timer(const Duration(milliseconds: 1800), () {
      if (mounted && !over) setState(() => _showing = false);
    });
  }

  void _pick(int v) {
    if (!_started || over || _showing || _picked != null) return;
    final bool right = v == _count;
    setState(() {
      _picked = v;
      if (right) {
        score += 2;
        _streak++;
        _flash = _streak >= 2 ? 'صح! سلسلة ×$_streak' : 'صح! +٢';
      } else {
        score = (score - 1).clamp(0, 999);
        _streak = 0;
        _flash = 'كانوا $_count';
      }
    });
    Future<void>.delayed(const Duration(milliseconds: 700), () {
      if (mounted && !over) _nextRound();
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'عدّ الفرفوشات · $score',
      hint:
          'الفرفوشات بتظهر لحظة وتختفي. عدّهم بسرعة ودوس على الرقم الصح. '
          'صح = +٢، والغلط بيخصم نقطة. الجولة ٤٥ ثانية والعدد بيكبر.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
          if (_started)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
              child: Row(
                children: <Widget>[
                  Text(
                    _showing
                        ? 'عدّهم بسرعة!'
                        : (_picked != null ? 'شوف العدد' : 'كام واحد؟'),
                    style: flatCairo(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  if (_flash.isNotEmpty)
                    Text(
                      _flash,
                      style: flatCairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFFFE082),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
              child: LayoutBuilder(
                builder: (context, c) {
                  final double side = math.min(c.maxWidth, c.maxHeight);
                  return Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                Colors.black.withValues(alpha: 0.18),
                                Colors.black.withValues(alpha: 0.34),
                              ],
                            ),
                          ),
                        ),
                      ),
                      for (final Offset p in _spots)
                        if (_showing || _picked != null)
                          Positioned(
                            left: p.dx * c.maxWidth - 39,
                            top: p.dy * c.maxHeight - 39,
                            child: _CountingBird(side: 78),
                          ),
                    ],
                  );
                },
              ),
            ),
          ),
          if (_started)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: <Widget>[
                  for (final int v in _options)
                    GestureDetector(
                      onTap: () => _pick(v),
                      child: Container(
                        width: 86,
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _picked == null
                              ? Colors.white.withValues(alpha: 0.94)
                              : (v == _count
                                    ? const Color(0xFF7CB342)
                                    : (_picked == v
                                          ? const Color(0xFFE57373)
                                          : Colors.white.withValues(
                                              alpha: 0.94,
                                            ))),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: const <BoxShadow>[
                            BoxShadow(
                              color: Color(0x33000000),
                              blurRadius: 6,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Text(
                          '$v',
                          style: flatCairo(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color:
                                _picked != null && (v == _count || _picked == v)
                                ? Colors.white
                                : const Color(0xFF2A2A2A),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Text(
              _started ? 'دوس على العدد الصح' : 'دوس «يلا نلعب» وابدأ',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// فرفوش صغير للعدّ: نفس فريمات اللعبة الحقيقية، بظل خفيف.
class _CountingBird extends StatelessWidget {
  const _CountingBird({required this.side});

  final double side;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: side,
      height: side,
      child: Image.asset(
        'assets/mascot_rig/frames/base.webp',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => Icon(
          Icons.flutter_dash,
          size: side * 0.7,
          color: const Color(0xFF66BB6A),
        ),
      ),
    );
  }
}

/// قفزة الظل: ظل الفرفوش بيتزحلق على الأرض، دوس لما يعدّي على الدايرة.
class _ShadowGame extends StatefulWidget {
  const _ShadowGame({super.key});

  @override
  State<_ShadowGame> createState() => _ShadowGameState();
}

class _ShadowGameState extends State<_ShadowGame> with _GameShell {
  static const double _roundSeconds = 40;

  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  double _x = 0.08;
  double _dir = 1;
  double _speed = 0.32;
  double _target = 0.5;
  bool _frozen = false;
  int _perfect = 0;
  String _flash = '';
  int? _lastGain;

  @override
  String get gameId => 'shadow';

  int get coins => coinsFor(bonus: _perfect * 2);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _perfect = 0;
      timeLeft = _roundSeconds;
      _x = 0.08;
      _dir = 1;
      _speed = 0.32;
      _target = 0.3 + _rnd.nextDouble() * 0.4;
      _frozen = false;
      _flash = '';
      _lastGain = null;
    });
    _tick = Timer.periodic(const Duration(milliseconds: 20), (t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.02).clamp(0.0, _roundSeconds);
        if (!_frozen) {
          _x += _speed * 0.02 * _dir;
          if (_x > 0.94) {
            _x = 0.94;
            _dir = -1;
          }
          if (_x < 0.06) {
            _x = 0.06;
            _dir = 1;
          }
        }
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
  }

  void _tap() {
    if (!_started || over || _frozen) return;
    final double d = (_x - _target).abs();
    setState(() {
      _frozen = true;
      if (d < 0.09) {
        score += 2;
        _perfect++;
        _lastGain = 2;
        _flash = 'ظبطتها! +٢';
      } else if (d < 0.20) {
        score += 1;
        _lastGain = 1;
        _flash = 'قريبة +١';
      } else {
        score = (score - 1).clamp(0, 999);
        _lastGain = -1;
        _flash = 'بعيدة';
      }
    });
    Future<void>.delayed(const Duration(milliseconds: 520), () {
      if (!mounted || over) return;
      setState(() {
        _frozen = false;
        _flash = '';
        _lastGain = null;
        _target = 0.18 + _rnd.nextDouble() * 0.64;
        _speed = (_speed + 0.035).clamp(0.32, 1.1);
        _dir = _x > 0.5 ? -1 : 1;
      });
    });
  }

  Color get _ringColor {
    if (_lastGain == null) return const Color(0xFFFFC93C);
    if (_lastGain! > 0) return const Color(0xFF7CB342);
    return const Color(0xFFE57373);
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'قفزة الظل · $score',
      hint:
          'ظل الفرفوش بيتزحلق على الأرض. دوس في أي حتة لما الظل يعدّي على '
          'الدايرة الدهبي. جوّه الدايرة = +٢، قريب = +١، بعيد = -١. '
          'الجولة ٤٠ ثانية والسرعة بتزيد.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
          if (_started)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
              child: Row(
                children: <Widget>[
                  Text(
                    'دوس لما الظل يبقى على الدايرة',
                    style: flatCairo(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  if (_flash.isNotEmpty)
                    Text(
                      _flash,
                      style: flatCairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFFFE082),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _tap,
                child: LayoutBuilder(
                  builder: (context, c) {
                    final double floorY = c.maxHeight * 0.78;
                    final double ringW = c.maxWidth * 0.46;
                    return Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  Colors.black.withValues(alpha: 0.16),
                                  Colors.black.withValues(alpha: 0.38),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // الدايرة الهدف
                        Positioned(
                          key: const ValueKey('ring'),
                          left: _target * c.maxWidth - ringW / 2,
                          top: floorY - ringW * 0.30,
                          child: Container(
                            width: ringW,
                            height: ringW * 0.60,
                            decoration: BoxDecoration(
                              color: _ringColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.all(
                                Radius.elliptical(ringW / 2, ringW * 0.30),
                              ),
                              border: Border.all(color: _ringColor, width: 3),
                            ),
                          ),
                        ),
                        // ظل الفرفوش
                        Positioned(
                          key: const ValueKey('shadow'),
                          left: _x * c.maxWidth - 60,
                          top: floorY - 52,
                          child: _BirdShadow(frozen: _frozen),
                        ),
                        if (!_started) const SizedBox.shrink(),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Text(
              _started ? 'دوس في أي حتة في الملعب' : 'دوس «يلا نلعب» وابدأ',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ظل فرفوش مرسوم بإيدنا: جسم، راس بوَدنين، ديل، ورجلين — بحجم فرفوش حقيقي.
class _BirdShadow extends StatelessWidget {
  const _BirdShadow({required this.frozen});

  final bool frozen;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 120,
      height: 104,
      child: CustomPaint(painter: _ShadowPainter(alpha: frozen ? 0.62 : 0.40)),
    );
  }
}

class _ShadowPainter extends CustomPainter {
  _ShadowPainter({required this.alpha});

  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint p = Paint()
      ..color = Colors.black.withValues(alpha: alpha)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.3)
      ..isAntiAlias = true;

    final double w = size.width;
    final double h = size.height;
    canvas.translate(w * 0.05, 0);

    // الجسم
    final Rect body = Rect.fromCenter(
      center: Offset(w * 0.44, h * 0.58),
      width: w * 0.56,
      height: h * 0.44,
    );
    canvas.drawOval(body, p);

    // الراس
    final Offset head = Offset(w * 0.74, h * 0.40);
    canvas.drawCircle(head, w * 0.16, p);

    // ودن فرفوش (مثلثين)
    final Path ears = Path()
      ..moveTo(w * 0.63, h * 0.30)
      ..lineTo(w * 0.66, h * 0.06)
      ..lineTo(w * 0.75, h * 0.26)
      ..close()
      ..moveTo(w * 0.77, h * 0.25)
      ..lineTo(w * 0.84, h * 0.05)
      ..lineTo(w * 0.88, h * 0.30)
      ..close();
    canvas.drawPath(ears, p);

    // الديل
    final Path tail = Path()
      ..moveTo(w * 0.22, h * 0.54)
      ..quadraticBezierTo(w * 0.02, h * 0.40, w * 0.06, h * 0.20)
      ..quadraticBezierTo(w * 0.18, h * 0.34, w * 0.26, h * 0.44)
      ..close();
    canvas.drawPath(tail, p);

    // الرجلين
    final RRect legL = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.32, h * 0.72, w * 0.10, h * 0.26),
      Radius.circular(w * 0.05),
    );
    final RRect legR = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.52, h * 0.72, w * 0.10, h * 0.26),
      Radius.circular(w * 0.05),
    );
    canvas.drawRRect(legL, p);
    canvas.drawRRect(legR, p);
  }

  @override
  bool shouldRepaint(_ShadowPainter old) => old.alpha != alpha;
}

/// الطبق الطاير: حرّك الطبق بإيدك والتقط الأكل اللي بينزل.
class _PlateGame extends StatefulWidget {
  const _PlateGame({super.key});

  @override
  State<_PlateGame> createState() => _PlateGameState();
}

class _FlyingFood {
  _FlyingFood(this.id, this.food, this.x, this.speed);

  final int id;
  final PetFood food;
  final double x;
  double y = -0.08;
  final double speed;
}

class _PlateGameState extends State<_PlateGame> with _GameShell {
  static const double _roundSeconds = 40;

  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  double _px = 0.5;
  double _spawnIn = 0;
  double _spawnEvery = 0.95;
  double _fieldW = 300;
  double _catchLine = 0.80;
  int _combo = 0;
  int _bestCombo = 0;
  int _nextId = 0;
  String _flash = '';
  final List<PetFood> _pile = <PetFood>[];
  final List<_FlyingFood> _items = <_FlyingFood>[];

  @override
  String get gameId => 'plate';

  int get coins => coinsFor(bonus: _bestCombo >= 3 ? _bestCombo : 0);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _combo = 0;
      _bestCombo = 0;
      timeLeft = _roundSeconds;
      _px = 0.5;
      _spawnIn = 0;
      _spawnEvery = 0.95;
      _flash = '';
      _pile.clear();
      _items.clear();
    });
    _tick = Timer.periodic(const Duration(milliseconds: 20), (t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.02).clamp(0.0, _roundSeconds);
        final double progress = 1 - (timeLeft / _roundSeconds);
        _spawnIn += 0.02;
        if (_spawnIn >= _spawnEvery) {
          _spawnIn = 0;
          _spawnEvery = (0.95 - progress * 0.5).clamp(0.45, 1.0);
          _items.add(
            _FlyingFood(
              _nextId++,
              PetFood.all[_rnd.nextInt(PetFood.all.length)],
              0.12 + _rnd.nextDouble() * 0.76,
              0.30 + _rnd.nextDouble() * 0.16 + progress * 0.22,
            ),
          );
        }
        for (final _FlyingFood f in List<_FlyingFood>.of(_items)) {
          f.y += f.speed * 0.02;
          if (f.y >= _catchLine) {
            if ((f.x - _px).abs() < 0.13) {
              _items.remove(f);
              _pile.add(f.food);
              if (_pile.length > 4) _pile.removeAt(0);
              score += 1;
              _combo++;
              if (_combo > _bestCombo) _bestCombo = _combo;
              _flash = _combo >= 3 ? '+١ ×$_combo' : '+١';
            } else if (f.y > _catchLine + 0.14) {
              _items.remove(f);
              score = (score - 1).clamp(0, 999);
              _combo = 0;
              _flash = 'فوتت';
            }
          }
        }
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'الطبق الطاير · $score',
      hint:
          'الأكل بينزل من فوق. حرّك الطبق بإيدك يمين وشمال والتقطه قبل ما '
          'يقع. كل لقمة +١، واللي يقع -١. الجولة ٤٠ ثانية والسرعة بتزيد.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
          if (_started)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
              child: Row(
                children: <Widget>[
                  Text(
                    'حرّك الطبق والتقط الأكل',
                    style: flatCairo(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  if (_flash.isNotEmpty)
                    Text(
                      _flash,
                      style: flatCairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFFFE082),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
              child: LayoutBuilder(
                builder: (context, c) {
                  _fieldW = c.maxWidth;
                  final double plateY = c.maxHeight * 0.80;
                  _catchLine = plateY / c.maxHeight;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragUpdate: (d) {
                      if (!_started || over) return;
                      setState(() {
                        _px = (_px + d.delta.dx / c.maxWidth).clamp(0.10, 0.90);
                      });
                    },
                    child: Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  Colors.black.withValues(alpha: 0.16),
                                  Colors.black.withValues(alpha: 0.36),
                                ],
                              ),
                            ),
                          ),
                        ),
                        for (final _FlyingFood f in _items)
                          Positioned(
                            left: f.x * c.maxWidth - 21,
                            top: f.y * c.maxHeight - 21,
                            child: PetFoodIcon(food: f.food, size: 42),
                          ),
                        // الأكل اللي اتلقط، مترصّ على الطبق
                        for (int i = 0; i < _pile.length; i++)
                          Positioned(
                            left:
                                _px * c.maxWidth -
                                (_pile.length * 22) / 2 +
                                i * 22,
                            top: plateY - 32,
                            child: PetFoodIcon(food: _pile[i], size: 34),
                          ),
                        // الطبق والكفوف
                        Positioned(
                          key: const ValueKey('plate'),
                          left: _px * c.maxWidth - 70,
                          top: plateY - 26,
                          child: const _Plate(),
                        ),
                        // الأكل اللي اتلقط، مترصّ جوّه الطبق
                        for (int i = 0; i < _pile.length; i++)
                          Positioned(
                            left:
                                _px * c.maxWidth -
                                (_pile.length * 22) / 2 +
                                i * 22,
                            top: plateY - 24,
                            child: PetFoodIcon(food: _pile[i], size: 34),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Text(
              _started ? 'اسحب الطبق بإيدك' : 'دوس «يلا نلعب» وابدأ',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// طبق سراميك بحجم أكبر، ماسكه كفوف فرفوش من تحت.
class _Plate extends StatelessWidget {
  const _Plate();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      height: 92,
      child: Stack(
        children: <Widget>[
          // ظل تحت الطبق
          Positioned(
            left: 18,
            right: 18,
            top: 54,
            child: Container(
              height: 14,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.32),
                borderRadius: const BorderRadius.all(Radius.elliptical(52, 7)),
              ),
            ),
          ),
          // كفوف الفرفوش
          Positioned(
            left: 14,
            top: 30,
            child: Transform.rotate(
              angle: -0.16,
              child: CustomPaint(
                size: const Size(48, 48),
                painter: _PawPainter(),
              ),
            ),
          ),
          Positioned(
            right: 14,
            top: 30,
            child: Transform.rotate(
              angle: 0.16,
              child: CustomPaint(
                size: const Size(48, 48),
                painter: _PawPainter(),
              ),
            ),
          ),
          // الطبق
          Positioned(
            left: 0,
            right: 0,
            top: 8,
            child: Container(
              height: 46,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[Color(0xFFFFFFFF), Color(0xFFE3D2B4)],
                ),
                borderRadius: const BorderRadius.all(Radius.elliptical(70, 23)),
                border: Border.all(color: const Color(0xFF8A5A2B), width: 3),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x55000000),
                    blurRadius: 10,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Center(
                child: Container(
                  height: 26,
                  margin: const EdgeInsets.symmetric(horizontal: 22),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1E2C4),
                    borderRadius: const BorderRadius.all(
                      Radius.elliptical(48, 13),
                    ),
                    border: Border.all(
                      color: const Color(0xFFB98F5B),
                      width: 1.8,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // لمعة على الحرف
          Positioned(
            left: 30,
            top: 12,
            child: Container(
              width: 34,
              height: 6,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.8),
                borderRadius: const BorderRadius.all(Radius.elliptical(17, 3)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// كف فرفوش حقيقي: دراع، كف، وتلات صوابع بوسادات ومخالب.
class _PawPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Paint fur = Paint()..color = const Color(0xFF5FA8D3);
    final Paint furDark = Paint()..color = const Color(0xFF4A93BD);
    final Paint outline = Paint()
      ..color = const Color(0xFF21536B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7;
    final Paint pad = Paint()..color = const Color(0xFFF7C6D9);

    // الدراع
    final RRect arm = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.30, h * 0.52, w * 0.40, h * 0.52),
      Radius.circular(w * 0.20),
    );
    canvas.drawRRect(arm, furDark);
    canvas.drawRRect(arm, outline);

    // الصوابع
    final List<double> toeX = <double>[0.20, 0.50, 0.80];
    for (final double tx in toeX) {
      final Offset c = Offset(w * tx, h * 0.30);
      canvas.drawCircle(c, w * 0.125, fur);
      canvas.drawCircle(c, w * 0.125, outline);
      // وسادة الصبع
      canvas.drawCircle(Offset(c.dx, c.dy + h * 0.02), w * 0.055, pad);
    }

    // الكف
    final RRect palm = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.08, h * 0.34, w * 0.84, h * 0.42),
      Radius.circular(w * 0.24),
    );
    canvas.drawRRect(palm, fur);
    canvas.drawRRect(palm, outline);
    // وسادة الكف الكبيرة
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.56),
        width: w * 0.42,
        height: h * 0.26,
      ),
      pad,
    );
    // خطوط بين الصوابع
    final Paint crease = Paint()
      ..color = const Color(0xFF21536B).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(w * 0.36, h * 0.36),
      Offset(w * 0.36, h * 0.46),
      crease,
    );
    canvas.drawLine(
      Offset(w * 0.64, h * 0.36),
      Offset(w * 0.64, h * 0.46),
      crease,
    );
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

/// لمبة الحظ: مؤشّر نور بيلف على لمبات، دوس لما يبقى على اللمبة الخضرا.
class _LampGame extends StatefulWidget {
  const _LampGame({super.key});

  @override
  State<_LampGame> createState() => _LampGameState();
}

class _LampGameState extends State<_LampGame> with _GameShell {
  static const double _roundSeconds = 40;
  static const int _bulbs = 7;

  final math.Random _rnd = math.Random();
  Timer? _tick;
  Timer? _hold;
  bool _started = false;
  double _x = 0;
  double _dir = 1;
  double _speed = 0.55;
  int _target = 3;
  bool _frozen = false;
  int? _landed;
  String _flash = '';

  @override
  String get gameId => 'lamp';

  int get coins => coinsFor(bonus: score >= 15 ? 5 : 0);

  int get _idx => (_x * _bulbs).floor().clamp(0, _bulbs - 1);

  @override
  void dispose() {
    _tick?.cancel();
    _hold?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    _hold?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      timeLeft = _roundSeconds;
      _x = 0;
      _dir = 1;
      _speed = 0.55;
      _target = _rnd.nextInt(_bulbs);
      _frozen = false;
      _landed = null;
      _flash = '';
    });
    _tick = Timer.periodic(const Duration(milliseconds: 20), (t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.02).clamp(0.0, _roundSeconds);
        if (!_frozen) {
          _x += _speed * 0.02 * _dir;
          if (_x > 1) {
            _x = 1;
            _dir = -1;
          }
          if (_x < 0) {
            _x = 0;
            _dir = 1;
          }
        }
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
  }

  void _stop() {
    if (!_started || over || _frozen) return;
    final int idx = _idx;
    final int diff = (idx - _target).abs();
    setState(() {
      _frozen = true;
      _landed = idx;
      if (diff == 0) {
        score += 3;
        _flash = 'حظك حلو! +٣';
      } else if (diff == 1) {
        score += 1;
        _flash = 'على الحرف +١';
      } else {
        score = (score - 1).clamp(0, 999);
        _flash = 'مش هنا';
      }
    });
    _hold?.cancel();
    _hold = Timer(const Duration(milliseconds: 620), () {
      if (!mounted || over) return;
      setState(() {
        _frozen = false;
        _landed = null;
        _flash = '';
        _target = _rnd.nextInt(_bulbs);
        _speed = (_speed + 0.07).clamp(0.55, 1.9);
      });
    });
  }

  Color _bulbColor(int i) {
    if (_landed == null) {
      return i == _target ? const Color(0xFF66BB6A) : const Color(0xFF6B5B48);
    }
    if (i == _target) return const Color(0xFF66BB6A);
    if (i == _landed) return const Color(0xFFE57373);
    return const Color(0xFF6B5B48);
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'لمبة الحظ · $score',
      hint:
          'مؤشّر النور بيلف على اللمبات. دوس في أي حتة لما يبقى على اللمبة '
          'الخضرا. على اللمبة = +٣، على اللي جنبها = +١، وغير كده = -١. '
          'الجولة ٤٠ ثانية والنور بيسرّع.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
          if (_started)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
              child: Row(
                children: <Widget>[
                  Text(
                    'دوس لما النور يبقى على الخضرا',
                    style: flatCairo(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  if (_flash.isNotEmpty)
                    Text(
                      _flash,
                      style: flatCairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFFFE082),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _stop,
                child: LayoutBuilder(
                  builder: (context, c) {
                    final double rowTop = c.maxHeight * 0.50;
                    return Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  Colors.black.withValues(alpha: 0.16),
                                  Colors.black.withValues(alpha: 0.38),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // مؤشّر النور
                        Positioned(
                          key: const ValueKey('lamp_beam'),
                          left: _x * c.maxWidth - 14,
                          top: rowTop - 34,
                          child: CustomPaint(
                            size: const Size(28, 22),
                            painter: _PointerPainter(),
                          ),
                        ),
                        // رف اللمبات
                        Positioned(
                          left: 8,
                          right: 8,
                          top: rowTop,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  Color(0xFF8D6E63),
                                  Color(0xFF4E342E),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFF3E2723),
                                width: 2,
                              ),
                              boxShadow: const <BoxShadow>[
                                BoxShadow(
                                  color: Color(0x55000000),
                                  blurRadius: 12,
                                  offset: Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Row(
                              children: <Widget>[
                                for (int i = 0; i < _bulbs; i++)
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 2.5,
                                      ),
                                      child: Container(
                                        key: i == _target
                                            ? const ValueKey('lamp_target')
                                            : null,
                                        height: 54,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF33251A),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: i == _idx
                                                ? Colors.white
                                                : Colors.black.withValues(
                                                    alpha: 0.5,
                                                  ),
                                            width: i == _idx ? 2.6 : 1.2,
                                          ),
                                        ),
                                        child: Center(
                                          child: Container(
                                            width: 32,
                                            height: 32,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: _bulbColor(i),
                                              boxShadow: <BoxShadow>[
                                                BoxShadow(
                                                  color: _bulbColor(
                                                    i,
                                                  ).withValues(alpha: 0.85),
                                                  blurRadius: i == _target
                                                      ? 20
                                                      : 9,
                                                  spreadRadius: i == _target
                                                      ? 4
                                                      : 0,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Text(
              _started ? 'دوس في أي حتة في الملعب' : 'دوس «يلا نلعب» وابدأ',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// مؤشّر مثلث نور، بيحدّد اللمبة اللي تحته.
class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Path p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..color = const Color(0xFFFFF59D).withValues(alpha: 0.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(p, Paint()..color = const Color(0xFFFFE082));
    canvas.drawPath(
      p,
      Paint()
        ..color = const Color(0xFF8A5A2B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

/// فقاعات فرفوش: فقاعات صابون بتطلع، دوس عليها تفرقعها قبل ما تفلت.
class _BubbleGame extends StatefulWidget {
  const _BubbleGame({super.key});

  @override
  State<_BubbleGame> createState() => _BubbleGameState();
}

class _Bubble {
  _Bubble(this.id, this.x, this.y, this.r, this.speed, this.phase, this.tint);

  final int id;
  final double x;
  double y;
  final double r;
  final double speed;
  final double phase;
  final Color tint;
}

/// شرارة فرقعة: بتكبر وتخبو مكان الفقاعة.
class _Pop {
  _Pop(this.x, this.y, this.r, this.tint);

  final double x;
  final double y;
  final double r;
  final Color tint;
  double t = 0;
}

class _BubbleGameState extends State<_BubbleGame> with _GameShell {
  static const double _roundSeconds = 40;

  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  double _spawnIn = 0;
  double _spawnEvery = 0.85;
  int _nextId = 0;
  int _combo = 0;
  int _bestCombo = 0;
  String _flash = '';
  final List<_Bubble> _bubbles = <_Bubble>[];
  final List<_Pop> _pops = <_Pop>[];

  static const List<Color> _tints = <Color>[
    Color(0xFF80D8FF),
    Color(0xFFFFB4D2),
    Color(0xFFB9F6CA),
    Color(0xFFD1C4E9),
    Color(0xFFFFF176),
  ];

  @override
  String get gameId => 'bubble';

  int get coins => coinsFor(bonus: _bestCombo >= 3 ? _bestCombo : 0);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _combo = 0;
      _bestCombo = 0;
      timeLeft = _roundSeconds;
      _spawnIn = 0;
      _spawnEvery = 0.85;
      _flash = '';
      _bubbles.clear();
      _pops.clear();
    });
    _tick = Timer.periodic(const Duration(milliseconds: 20), (t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.02).clamp(0.0, _roundSeconds);
        final double progress = 1 - (timeLeft / _roundSeconds);
        _spawnIn += 0.02;
        if (_spawnIn >= _spawnEvery) {
          _spawnIn = 0;
          _spawnEvery = (0.85 - progress * 0.45).clamp(0.4, 0.9);
          final double r = 22 + _rnd.nextDouble() * 16;
          _bubbles.add(
            _Bubble(
              _nextId++,
              0.14 + _rnd.nextDouble() * 0.72,
              1.05,
              r,
              0.20 + _rnd.nextDouble() * 0.10 + progress * 0.16,
              _rnd.nextDouble() * math.pi * 2,
              _tints[_rnd.nextInt(_tints.length)],
            ),
          );
        }
        for (final _Pop pp in List<_Pop>.of(_pops)) {
          pp.t += 0.05;
          if (pp.t >= 1) _pops.remove(pp);
        }
        for (final _Bubble b in List<_Bubble>.of(_bubbles)) {
          b.y -= b.speed * 0.02;
          if (b.y < -0.10) {
            _bubbles.remove(b);
            score = (score - 1).clamp(0, 999);
            _combo = 0;
            _flash = 'فاتت';
          }
        }
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
  }

  void _pop(_Bubble b) {
    if (!_started || over) return;
    setState(() {
      _bubbles.remove(b);
      _pops.add(_Pop(b.x, b.y, b.r, b.tint));
      score += 1;
      _combo++;
      if (_combo > _bestCombo) _bestCombo = _combo;
      _flash = _combo >= 3 ? '×$_combo' : '+١';
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'فقاعات فرفوش · $score',
      hint:
          'فقاعات صابون بتطلع من تحت. دوس على الفقاعة تفرقعها قبل ما تفلت '
          'من فوق. كل فقاعة +١، واللي تفلت -١. الجولة ٤٠ ثانية وبتزيد.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFFFC93C),
                  ),
                ),
              ),
            ),
          if (_started)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
              child: Row(
                children: <Widget>[
                  Text(
                    'دوس على الفقاعة قبل ما تفلت',
                    style: flatCairo(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  if (_flash.isNotEmpty)
                    Text(
                      _flash,
                      style: flatCairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFFFE082),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
              child: LayoutBuilder(
                builder: (context, c) {
                  return Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                Colors.black.withValues(alpha: 0.16),
                                Colors.black.withValues(alpha: 0.34),
                              ],
                            ),
                          ),
                        ),
                      ),
                      for (final _Bubble b in _bubbles)
                        Positioned(
                          left:
                              (b.x + math.sin(b.phase + b.y * 6) * 0.02) *
                                  c.maxWidth -
                              b.r,
                          top: b.y * c.maxHeight - b.r,
                          child: GestureDetector(
                            key: ValueKey<String>('bubble_${b.id}'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _pop(b),
                            child: CustomPaint(
                              size: Size(b.r * 2, b.r * 2),
                              painter: _BubblePainter(tint: b.tint),
                            ),
                          ),
                        ),
                      // شرارات الفرقعة
                      for (final _Pop pp in _pops)
                        Positioned(
                          left: pp.x * c.maxWidth - 40,
                          top: pp.y * c.maxHeight - 40,
                          child: IgnorePointer(
                            child: CustomPaint(
                              size: const Size(80, 80),
                              painter: _PopPainter(t: pp.t, tint: pp.tint),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Text(
              _started ? 'دوس على الفقاعة' : 'دوس «يلا نلعب» وابدأ',
              textAlign: TextAlign.center,
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// فقاعة صابون: جسم شفاف بلون، حد أبيض، ولمعة.
class _BubblePainter extends CustomPainter {
  _BubblePainter({required this.tint});

  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect r = Offset.zero & size;
    final Offset c = r.center;
    final double rad = size.width / 2;
    canvas.drawCircle(
      c,
      rad,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: <Color>[
            Colors.white.withValues(alpha: 0.85),
            tint.withValues(alpha: 0.45),
            tint.withValues(alpha: 0.30),
          ],
        ).createShader(r),
    );
    canvas.drawCircle(
      c,
      rad - 1.5,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(c.dx - rad * 0.34, c.dy - rad * 0.40),
        width: rad * 0.72,
        height: rad * 0.46,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.92),
    );
    canvas.drawCircle(
      Offset(c.dx + rad * 0.34, c.dy + rad * 0.42),
      rad * 0.16,
      Paint()..color = tint.withValues(alpha: 0.75),
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.tint != tint;
}

/// شرارة الفرقعة: حلقة بتكبر ودواير صغيرة بتتطاير.
class _PopPainter extends CustomPainter {
  _PopPainter({required this.t, required this.tint});

  final double t;
  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double fade = (1 - t).clamp(0.0, 1.0);
    canvas.drawCircle(
      c,
      size.width * 0.18 + size.width * 0.32 * t,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 * fade,
    );
    for (int i = 0; i < 7; i++) {
      final double a = (math.pi * 2 / 7) * i + t * 1.2;
      final double d = size.width * (0.10 + 0.36 * t);
      canvas.drawCircle(
        c + Offset(math.cos(a) * d, math.sin(a) * d),
        3.4 * fade + 1.2,
        Paint()
          ..color = (i.isEven ? tint : Colors.white).withValues(
            alpha: 0.85 * fade,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_PopPainter old) => old.t != t;
}

// ═══════════════════════════════════════════════════════════════════════════
// قسم «تركيز ومهارة»: ٥ ألعاب جديدة مبنية على نفس الهيكل (_GameShell).
// كل واحدة ميكانيكا مختلفة عن العشرين اللي قبلها.
// ═══════════════════════════════════════════════════════════════════════════

/// شبكة الأرقام: ٩ أرقام مبعترة، دوس من ١ لـ٩ بالترتيب. كل شبكة تخلص بتبدأ
/// واحدة جديدة أسرع. بتقيس التركيز وسرعة اليد.
class _GridGame extends StatefulWidget {
  const _GridGame();

  @override
  State<_GridGame> createState() => _GridGameState();
}

class _GridGameState extends State<_GridGame> with _GameShell {
  static const double _roundSeconds = 30;

  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  List<int> _order = <int>[1, 2, 3, 4, 5, 6, 7, 8, 9];
  int _next = 1;
  int _boards = 0;

  @override
  String get gameId => 'grid';

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  int get coins => coinsFor(bonus: _boards);

  void _shuffle() {
    _order = List<int>.generate(9, (int i) => i + 1)..shuffle(_rnd);
    _next = 1;
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _boards = 0;
      timeLeft = _roundSeconds;
      _shuffle();
    });
    _tick = Timer.periodic(const Duration(milliseconds: 100), (Timer t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.1).clamp(0, _roundSeconds);
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
  }

  void _tap(int n) {
    if (!_started || over) return;
    setState(() {
      if (n == _next) {
        score++;
        _next++;
        if (_next > 9) {
          _boards++;
          _shuffle();
        }
      } else {
        score = (score - 1).clamp(0, 999);
        timeLeft = (timeLeft - 1).clamp(0, _roundSeconds);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'شبكة الأرقام · $score',
      hint:
          'الأرقام مبعترة في الشبكة. دوس عليها من ١ لـ٩ بالترتيب بأسرع ما تقدر. '
          'الغلط بيخصم نقطة وثانية، وكل شبكة تخلص بتبدأ واحدة جديدة.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started) ...<Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(Color(0xFFFFC93C)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'الجاي: $_next · شبكات: $_boards',
              style: flatCairo(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ],
          Expanded(
            child: Center(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: GridView.count(
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    physics: const NeverScrollableScrollPhysics(),
                    children: <Widget>[
                      for (final int n in _order)
                        GestureDetector(
                          onTap: () => _tap(n),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            decoration: BoxDecoration(
                              color: n < _next
                                  ? const Color(0xFFE8F5E9)
                                  : const Color(0xFFFFF3D6),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: n < _next
                                    ? const Color(0xFF81C784)
                                    : const Color(0xFFF2C14E),
                                width: 1.6,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                '$n',
                                style: flatCairo(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  color: n < _next
                                      ? const Color(0xFF9E9E9E)
                                      : const Color(0xFF7A5200),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// سيمون: ٤ أنصاف ملوّنة بتضيء بالترتيب. كرّر الترتيب. كل جولة بتزيد لون.
class _SimonGame extends StatefulWidget {
  const _SimonGame();

  @override
  State<_SimonGame> createState() => _SimonGameState();
}

class _SimonGameState extends State<_SimonGame> with _GameShell {
  static const List<Color> _pads = <Color>[
    Color(0xFFE53935),
    Color(0xFF1E88E5),
    Color(0xFF43A047),
    Color(0xFFFDD835),
  ];

  final math.Random _rnd = math.Random();
  final List<int> _seq = <int>[];
  bool _started = false;
  bool _showing = false;
  int _lit = -1;
  int _input = 0;
  int _lives = 3;

  @override
  String get gameId => 'simon';

  @override
  int get coins => coinsFor(bonus: _seq.length);

  Future<void> _playSeq() async {
    setState(() {
      _showing = true;
      _input = 0;
    });
    for (final int p in List<int>.from(_seq)) {
      if (!mounted) return;
      setState(() => _lit = p);
      await Future<void>.delayed(const Duration(milliseconds: 420));
      if (!mounted) return;
      setState(() => _lit = -1);
      await Future<void>.delayed(const Duration(milliseconds: 170));
    }
    if (!mounted) return;
    setState(() => _showing = false);
  }

  Future<void> _nextRound() async {
    _seq.add(_rnd.nextInt(4));
    await _playSeq();
  }

  void _start() {
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _lives = 3;
      _seq.clear();
    });
    _nextRound();
  }

  void _tapPad(int i) {
    if (!_started || over || _showing) return;
    if (i == _seq[_input]) {
      setState(() => _input++);
      if (_input == _seq.length) {
        setState(() => score++);
        _nextRound();
      }
    } else {
      setState(() => _lives--);
      if (_lives <= 0) {
        endGame();
      } else {
        _playSeq();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'سيمون · $score',
      hint:
          'الألوان بتضيء بالترتيب — كرّر نفس الترتيب. كل جولة بتزيد لون، '
          'وعندك ٣ محاولات. الغلطة بتخصم محاولة وبتعيد الترتيب.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Text(
              _showing
                  ? 'بص كويس…'
                  : 'دورك · محاولات: ${'❤' * _lives}',
              style: flatCairo(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          Expanded(
            child: Center(
              child: Container(
                width: 260,
                height: 260,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: GridView.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  physics: const NeverScrollableScrollPhysics(),
                  children: <Widget>[
                    for (int i = 0; i < 4; i++)
                      GestureDetector(
                        onTap: () => _tapPad(i),
                        behavior: HitTestBehavior.opaque,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          decoration: BoxDecoration(
                            color: _lit == i
                                ? _pads[i]
                                : _pads[i].withValues(alpha: 0.42),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: _lit == i ? Colors.white : _pads[i],
                              width: _lit == i ? 5 : 2,
                            ),
                            boxShadow: _lit == i
                                ? <BoxShadow>[
                                    BoxShadow(
                                      color: _pads[i].withValues(alpha: 0.6),
                                      blurRadius: 18,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// شد الحبل: دوس بسرعة على الحبل. الخصم بيشد أسرع كل ثانية.
class _TugGame extends StatefulWidget {
  const _TugGame();

  @override
  State<_TugGame> createState() => _TugGameState();
}

class _TugGameState extends State<_TugGame> with _GameShell {
  static const double _roundSeconds = 22;

  Timer? _tick;
  bool _started = false;
  double _pull = 0.5;

  @override
  String get gameId => 'tug';

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  int get coins => coinsFor(bonus: score ~/ 3);

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      _pull = 0.5;
      timeLeft = _roundSeconds;
    });
    _tick = Timer.periodic(const Duration(milliseconds: 100), (Timer t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.1).clamp(0, _roundSeconds);
        // الخصم بيشد أسرع كل ما الوقت يعدي.
        final double fatigue = 1 - (timeLeft / _roundSeconds);
        _pull -= 0.008 + fatigue * 0.016;
        if (_pull <= 0) {
          _pull = 0;
          t.cancel();
          endGame();
        } else if (_pull >= 1) {
          _pull = 1;
          t.cancel();
          endGame();
        }
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
  }

  void _tug() {
    if (!_started || over) return;
    setState(() {
      _pull = (_pull + 0.045).clamp(0.0, 1.0);
      score++;
      PetSfx.chirp();
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'شد الحبل · $score',
      hint:
          'دوس بسرعة على الحبل عشان تسحبه ناحيتك. الخصم بيشد أسرع كل ثانية — '
          'خليك دايغًا في النص أو ناحية اليمين.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started) ...<Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(Color(0xFFFFC93C)),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        _pull > 0.55
                            ? 'إنت كسبان!'
                            : (_pull < 0.45 ? 'الخصم بيشد!' : 'في النص'),
                        style: flatCairo(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: _pull > 0.55
                              ? const Color(0xFF2E7D32)
                              : (_pull < 0.45
                                  ? const Color(0xFFC62828)
                                  : const Color(0xFF7A5200)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 34,
                        child: Stack(
                          alignment: Alignment.center,
                          children: <Widget>[
                            Container(
                              height: 12,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFE3D0),
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            Align(
                              alignment: Alignment(_pull * 2 - 1, 0),
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF8D6E63),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      GestureDetector(
                        onTap: _tug,
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          width: 150,
                          height: 74,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFC233),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              'دوس!',
                              style: flatCairo(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF5D3A00),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// صنّف الألوان: عنصر بيطلع بلون، دوس السلّة اللي بنفس اللون.
class _SortGame extends StatefulWidget {
  const _SortGame();

  @override
  State<_SortGame> createState() => _SortGameState();
}

class _SortGameState extends State<_SortGame> with _GameShell {
  static const double _roundSeconds = 25;
  static const List<(String, Color)> _baskets = <(String, Color)>[
    ('أحمر', Color(0xFFE53935)),
    ('أزرق', Color(0xFF1E88E5)),
    ('أخضر', Color(0xFF43A047)),
    ('أصفر', Color(0xFFFDD835)),
  ];

  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  int _item = 0;

  @override
  String get gameId => 'sort';

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  int get coins => coinsFor(bonus: score ~/ 4);

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      timeLeft = _roundSeconds;
      _item = _rnd.nextInt(4);
    });
    _tick = Timer.periodic(const Duration(milliseconds: 100), (Timer t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.1).clamp(0, _roundSeconds);
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
  }

  void _drop(int basket) {
    if (!_started || over) return;
    setState(() {
      if (basket == _item) {
        score++;
      } else {
        score = (score - 1).clamp(0, 999);
        timeLeft = (timeLeft - 1.5).clamp(0, _roundSeconds);
      }
      _item = _rnd.nextInt(4);
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'صنّف الألوان · $score',
      hint:
          'اللعبة بتطلّع لون، وإنت تدوس السلّة اللي بنفس اللون. '
          'الصح +١، والغلط بيخصم نقطة وثانية ونص.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(Color(0xFFFFC93C)),
                ),
              ),
            ),
          const Spacer(),
          if (_started)
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: _baskets[_item].$2,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: _baskets[_item].$2.withValues(alpha: 0.5),
                    blurRadius: 22,
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  Icons.shopping_basket_rounded,
                  color: Colors.white.withValues(alpha: 0.9),
                  size: 40,
                ),
              ),
            ),
          const Spacer(),
          if (_started)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Row(
                children: <Widget>[
                  for (int i = 0; i < 4; i++) ...<Widget>[
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _drop(i),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          height: 84,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: _baskets[i].$2,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                          child: Center(
                            child: Text(
                              _baskets[i].$1,
                              style: flatCairo(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// الصورة الناقصة: شبكة ألوان ناقصة خانة، اختار اللون اللي يكمّلها.
class _PuzzleGame extends StatefulWidget {
  const _PuzzleGame();

  @override
  State<_PuzzleGame> createState() => _PuzzleGameState();
}

class _PuzzleGameState extends State<_PuzzleGame> with _GameShell {
  static const double _roundSeconds = 28;
  static const List<Color> _palette = <Color>[
    Color(0xFFE53935),
    Color(0xFF1E88E5),
    Color(0xFF43A047),
    Color(0xFFFDD835),
    Color(0xFF8E24AA),
  ];

  final math.Random _rnd = math.Random();
  Timer? _tick;
  bool _started = false;
  List<int> _cells = <int>[];
  int _missing = 0;
  List<int> _options = <int>[];

  @override
  String get gameId => 'puzzle';

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  int get coins => coinsFor(bonus: score ~/ 4);

  void _newPattern() {
    // نمط بسيط: صفوف وأعمدة بألوان متبادلة، والخانة الناقصة وحدة منهم.
    final int a = _rnd.nextInt(_palette.length);
    int b = _rnd.nextInt(_palette.length);
    while (b == a) {
      b = _rnd.nextInt(_palette.length);
    }
    _cells = <int>[for (int i = 0; i < 9; i++) (i ~/ 3 + i % 3).isEven ? a : b];
    _missing = _rnd.nextInt(9);
    final int correct = _cells[_missing];
    final Set<int> opts = <int>{correct};
    while (opts.length < 3) {
      opts.add(_rnd.nextInt(_palette.length));
    }
    _options = opts.toList()..shuffle(_rnd);
  }

  void _start() {
    _tick?.cancel();
    setState(() {
      _started = true;
      over = false;
      score = 0;
      timeLeft = _roundSeconds;
      _newPattern();
    });
    _tick = Timer.periodic(const Duration(milliseconds: 100), (Timer t) {
      if (!mounted) return;
      setState(() {
        timeLeft = (timeLeft - 0.1).clamp(0, _roundSeconds);
        if (timeLeft <= 0) {
          t.cancel();
          endGame();
        }
      });
    });
  }

  void _pick(int colorIndex) {
    if (!_started || over) return;
    setState(() {
      if (colorIndex == _cells[_missing]) {
        score++;
      } else {
        score = (score - 1).clamp(0, 999);
        timeLeft = (timeLeft - 2).clamp(0, _roundSeconds);
      }
      _newPattern();
    });
  }

  @override
  Widget build(BuildContext context) {
    return shell(
      title: 'الصورة الناقصة · $score',
      hint:
          'في خانة واحدة ناقصة في الشبكة. شوف النمط واختار اللون اللي يكمّله. '
          'الصح +١، والغلط بيخصم نقطة وثانيتين.',
      onStart: _start,
      started: _started,
      coinsOverride: coins,
      body: Column(
        children: <Widget>[
          const SizedBox(height: 56),
          if (_started)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (timeLeft / _roundSeconds).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white24,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(Color(0xFFFFC93C)),
                ),
              ),
            ),
          Expanded(
            child: Center(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 28),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 220,
                      height: 220,
                      child: GridView.count(
                        crossAxisCount: 3,
                        mainAxisSpacing: 6,
                        crossAxisSpacing: 6,
                        physics: const NeverScrollableScrollPhysics(),
                        children: <Widget>[
                          for (int i = 0; i < 9; i++)
                            Container(
                              decoration: BoxDecoration(
                                color: i == _missing
                                    ? const Color(0xFFEFE3D0)
                                    : _palette[_cells.isEmpty ? 0 : _cells[i]],
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: i == _missing
                                  ? const Center(
                                      child: Icon(
                                        Icons.question_mark_rounded,
                                        color: Color(0xFF7A5200),
                                        size: 34,
                                      ),
                                    )
                                  : null,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        for (final int o in _options)
                          GestureDetector(
                            onTap: () => _pick(o),
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              width: 56,
                              height: 56,
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                color: _palette[o],
                                borderRadius: BorderRadius.circular(16),
                                border:
                                    Border.all(color: Colors.white, width: 3),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
