import 'package:flutter/material.dart';
import '../widgets/theme_fx.dart';
import '../widgets/bottom_nav.dart';
import '../theme/design_system.dart';
import '../theme/flat_theme.dart';
import '../services/audio_service.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/game_model.dart';
import '../services/cup_service.dart';
import '../services/game_registry.dart';
import '../theme/funky_theme.dart';
import 'cup/cup_screen.dart';
import 'cup/cup_setup_screen.dart';

/// ألعاب ١٢٣٤ lobby: a card grid of illustrated game covers.
///
/// Flow is game-first: tap a cover, then pick the player count inside the
/// game itself. Covers are placeholder gradients + emoji until the
/// generated cover art lands (tagged 'غلاف مؤقت' honestly).
class ArcadeSectionScreen extends StatefulWidget {
  const ArcadeSectionScreen({super.key, this.embedded = false, this.onOpenCup});

  /// When true, renders without its own Scaffold (embedded as a home tab).
  final bool embedded;

  /// When set, the cup banner jumps to this callback (the cup home tab)
  /// instead of pushing the cup screens.
  final VoidCallback? onOpenCup;

  /// Player counts per ١٢٣٤ game title.
  static const Map<String, List<int>> playerCounts = {
    'أسرع رد فعل': [2, 3, 4],
    'حية الشلة': [2, 3, 4],
    'اضرب الخلد': [2, 3, 4],
    'جري الفراخ': [1, 2, 3, 4],
    'ميكرو ريسرز': [1, 2, 3, 4],
    'فليك الشلة': [1, 2, 3, 4],
    'جري الجون': [1, 2, 3, 4],
    'أطعم الحمامة': [1, 2, 3, 4],
    'لودو الشلة': [1, 2, 3, 4],
    'تمساح الشلة': [1, 2, 3, 4],
    'فلابي الشلة': [1, 2, 3, 4],
    'بلوكيد': [2, 4],
    'جولف الشلة': [1, 2, 3, 4],
    'تصويب الشلة': [1, 2, 3, 4],
    'حرب البطاريق': [1, 2],
    'وحش المدار': [1, 2, 3, 4],
    'كوالا الفضاء': [1, 2, 3, 4],
    'تحدّي الإيقاع': [1, 2, 3, 4],
    'برج التكديس': [1, 2, 3, 4],
    'طابِق اللون': [1, 2, 3, 4],
    'شريط التوقيت': [1, 2, 3, 4],
    'كرِّر النمط': [1, 2, 3, 4],
    'سباق النقر': [1, 2, 3, 4],
    'لا تفجّر البالون': [1, 2, 3, 4],
    'صيد السمك': [1, 2, 3, 4],
    'اقبض على لونك': [1, 2, 3, 4],
    'لوّن أرضك': [1, 2, 3, 4],
    'اجمع الفلوس': [1, 2, 3, 4],
    'صح ولا غلط؟': [1, 2, 3, 4],
    'ارمِ السكين': [1, 2, 3, 4],
    'مرّر القنبلة': [1, 2, 3, 4],
    'لصوص العضم': [1, 2, 3, 4],
    'شوط وما توقعهاش': [1, 2, 3, 4],
    'العدّاء المقلوب': [1, 2, 3, 4],
    'تنس القنابل': [1, 2, 3, 4],
    'حلبة الإقصاء': [1, 2, 3, 4],
    'الأرض بتختفي': [1, 2, 3, 4],
    'حرب كرات التلج': [1, 2, 3, 4],
    'المسارين': [1, 2, 3, 4],
    'اهرب من الحمم': [1, 2, 3, 4],
  };

  /// Original illustrated covers (drawn in-house). Cards with a cover show
  /// the artwork; the rest keep the gradient placeholder until their art
  /// lands (tagged 'غلاف مؤقت').
  static const Map<String, String> covers = {
    'السيجة': 'assets/covers/seega.webp',
    'جوبلت': 'assets/covers/goblet.webp',
    'لعبة الأسئلة': 'assets/covers/quiz.webp',
    'قنبلة الحروف': 'assets/covers/letter_bomb.webp',
    'تحدي اللمس': 'assets/covers/touch_challenge.webp',
    'تحدي التوازن': 'assets/covers/balance.webp',
    'تحدي خمس ثواني': 'assets/covers/five_seconds.webp',
    'إكس أو': 'assets/covers/xo.webp',
    'طلع الغريب': 'assets/covers/odd_one_out.webp',
    'أول حرف': 'assets/covers/first_letter.webp',
    'عكس العكاس': 'assets/covers/reverse_reverse.webp',
    'مين أنا؟': 'assets/covers/who_am_i.webp',
    'سلسلة الكلمات': 'assets/covers/word_chain.webp',
    'صراحة ولا جرأة': 'assets/covers/truth_or_dare.webp',
    'كوب': 'assets/covers/cup_pong.webp',
    'رسالة حب': 'assets/covers/love_letter.webp',
    'ارسم وخمّن': 'assets/covers/draw_guess.webp',
    'تمثيل صامت': 'assets/covers/charades.webp',
    'حقيقة أو هبد': 'assets/covers/truth_or_nonsense.webp',
    'تحدي الترتيب': 'assets/covers/order_challenge.webp',
    'أتوبيس كومبليت': 'assets/covers/bus_complete.webp',
    'مين فينا؟': 'assets/covers/who_among_us.webp',
    'كلمات ممنوعة': 'assets/covers/forbidden_words.webp',
    'ذاكرة الشلة': 'assets/covers/memory_shellty.webp',
    'كود نيمز': 'assets/covers/code_names.webp',
    'حقيقي ولا خدعة': 'assets/covers/real_or_fake.webp',
    'حقيقي ولا AI': 'assets/covers/real_or_ai.webp',
    'مين يعرف مين؟': 'assets/covers/who_knows_whom.webp',
    'ثلاث جولات': 'assets/covers/three_rounds.webp',
    'الغمّاز': 'assets/covers/winker.webp',
    'كلمة عالحبل': 'assets/covers/word_on_rope.webp',
    'الأسئلة المعكوسة': 'assets/covers/reverse_questions.webp',
    'شنطة السفر': 'assets/covers/suitcase.webp',
    'المؤشر': 'assets/covers/pointer.webp',
    'كلمة واحدة': 'assets/covers/one_word.webp',
    'خمّنها': 'assets/covers/guess_it.webp',
    'مين قالها؟': 'assets/covers/who_said_it.webp',
    'أكمل المثل': 'assets/covers/proverbs.webp',
    'أندر كافر': 'assets/covers/undercover.webp',
    'مافيا': 'assets/covers/mafia.webp',
    'لو خيروك': 'assets/covers/if_you_had_to.webp',
    'أنا عمري ما': 'assets/covers/never_have_i.webp',
    'كلمة بكلمة': 'assets/covers/word_by_word.webp',
    'كلمة السر': 'assets/covers/password.webp',




    'حية الشلة': 'assets/covers/snake_arena.webp',
    'أسرع رد فعل': 'assets/covers/reaction.webp',
    'اضرب الخلد': 'assets/covers/whack_mole.webp',
    'جري الفراخ': 'assets/covers/chicken_run.webp',
    'أطعم الحمامة': 'assets/covers/pigeon.webp',
    'ميكرو ريسرز': 'assets/covers/micro_racers.webp',
    'فليك الشلة': 'assets/covers/flick.webp',
    'جري الجون': 'assets/covers/goal_rush.webp',
    'تحدّي الإيقاع': 'assets/covers/rhythm.webp',
    'هوكي الشلة': 'assets/covers/air_hockey.webp',
    'لودو الشلة': 'assets/covers/ludo.webp',
    'تمساح الشلة': 'assets/covers/crocodile.webp',
    'فلابي الشلة': 'assets/covers/flappy.webp',
    'بلوكيد': 'assets/covers/blocade.webp',
    'جولف الشلة': 'assets/covers/golf.webp',
    'تصويب الشلة': 'assets/covers/target.webp',
    'حرب البطاريق': 'assets/covers/penguins.webp',
    'وحش المدار': 'assets/covers/orbit_monster.webp',
    'كوالا الفضاء': 'assets/covers/space_koala.webp',
    'برج التكديس': 'assets/covers/stack_tower.webp',
    'طابِق اللون': 'assets/covers/color_match.webp',
    'شريط التوقيت': 'assets/covers/timing_bar.webp',
    'كرِّر النمط': 'assets/covers/pattern_memory.webp',
    'سباق النقر': 'assets/covers/tap_race.webp',
    'لا تفجّر البالون': 'assets/covers/balloon_pop.webp',
    'صيد السمك': 'assets/covers/fish_catch.webp',
    'اقبض على لونك': 'assets/covers/crab_snap.webp',
    'لوّن أرضك': 'assets/covers/snail_trail.webp',
    'اجمع الفلوس': 'assets/covers/cash_dash.webp',
    'صح ولا غلط؟': 'assets/covers/true_false.webp',
    'ارمِ السكين': 'assets/covers/knife_throw.webp',
    'مرّر القنبلة': 'assets/covers/fuse_pass.webp',
    'لصوص العضم': 'assets/covers/bone_bandits.webp',
    'شوط وما توقعهاش': 'assets/covers/keepy_kick.webp',
    'العدّاء المقلوب': 'assets/covers/flip_runner.webp',
    'تنس القنابل': 'assets/covers/bomb_tennis.webp',
    'حلبة الإقصاء': 'assets/covers/knockout_arena.webp',
    'الأرض بتختفي': 'assets/covers/vanishing_floor.webp',
    'حرب كرات التلج': 'assets/covers/snowball_fight.webp',
    'المسارين': 'assets/covers/twin_lanes.webp',
    'الكلمة المخفية': 'assets/covers/hidden_word.webp',
    'أربعة في صف': 'assets/covers/connect_four.webp',
    'الضامة': 'assets/covers/checkers.webp',
    'الطاولة': 'assets/covers/backgammon.webp',
    'دومينو': 'assets/covers/domino.webp',
    'أونو': 'assets/covers/uno.webp',
    'اهرب من الحمم': 'assets/covers/lava_escape.webp',
    'حرب الدبابات': 'assets/covers/tank_fight.webp',
    'الارتداد': 'assets/covers/rebound.webp',
    'تصويب السلة': 'assets/covers/swish_shot.webp',
    'كورة اللمسة': 'assets/covers/touch_ball.webp',
    'إيموجي إيه؟': 'assets/covers/which_emoji.webp',
    'تليفون الرسم': 'assets/covers/drawing_telephone.webp',
    'الرسام المزيف': 'assets/covers/fake_artist.webp',
    'أقنعهم': 'assets/covers/convince.webp',
    'الجاسوس': 'assets/covers/spy.webp',

  };

  /// Emoji fallback for a ١٢٣٤ game title (used by the cup screens too).
  static String emojiOf(String title) => _emoji[title] ?? '🎮';

  static const Map<String, String> _emoji = {
    'أسرع رد فعل': '⚡',
    'حية الشلة': '🐍',
    'اضرب الخلد': '🔨',
    'جري الفراخ': '🐓',
    'ميكرو ريسرز': '🏁',
    'فليك الشلة': '⚽',
    'جري الجون': '🥅',
    'أطعم الحمامة': '🐦',
    'تحدّي الإيقاع': '🎵',
    'هوكي الشلة': '🏒',
    'لودو الشلة': '🎲',
    'تمساح الشلة': '🐊',
    'بلوكيد': '🧱',
    'فلابي الشلة': '🐦',
    'جولف الشلة': '⛳',
    'تصويب الشلة': '🎈',
    'حرب البطاريق': '🐧',
    'وحش المدار': '👾',
    'كوالا الفضاء': '🐨',
    'برج التكديس': '🧱',
    'طابِق اللون': '🎨',
    'شريط التوقيت': '🎯',
    'كرِّر النمط': '🧠',
    'سباق النقر': '👆',
    'لا تفجّر البالون': '🎈',
    'صيد السمك': '🐟',
    'اقبض على لونك': '🦀',
    'لوّن أرضك': '🐌',
    'اجمع الفلوس': '💰',
    'صح ولا غلط؟': '🧠',
    'ارمِ السكين': '🎯',
    'مرّر القنبلة': '💣',
    'لصوص العضم': '🦴',
    'شوط وما توقعهاش': '⚽',
    'العدّاء المقلوب': '🏃',
    'تنس القنابل': '🧨',
    'حلبة الإقصاء': '🎾',
    'الأرض بتختفي': '🧱',
    'حرب كرات التلج': '❄️',
    'المسارين': '🛣️',
    'اهرب من الحمم': '🌋',
    'حرب الدبابات': '🚜',
    'الارتداد': '🎾',
    'تصويب السلة': '🏀',
  };

  @override
  State<ArcadeSectionScreen> createState() => _ArcadeSectionScreenState();
}

class _ArcadeSectionScreenState extends State<ArcadeSectionScreen> {
  static const _emojiFallback = ['Noto Color Emoji'];

  @override
  void initState() {
    super.initState();
    CupService.instance.restore().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final games = GameRegistry.games.where((g) => g.arcade1234).toList();

    final body = SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Center(
                child: Text(
                  'ألعاب 1234',
                  style: GoogleFonts.cairo(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ).copyWith(fontFamilyFallback: _emojiFallback),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Center(
              child: Text(
                'اختار اللعبة، وبعدين حددوا عدد اللاعبين جواها',
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  color: FlatColors.ink.withValues(alpha: 0.75),
                ).copyWith(fontFamilyFallback: _emojiFallback),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: _CupBanner(
                emojiFallback: _emojiFallback,
                onOpenCup: widget.onOpenCup,
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 14)),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              widget.embedded ? ShlaBottomNav.reserve(context) + 16 : 24,
            ),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.92,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, i) => _ArcadeCard(
                  cover: ArcadeSectionScreen.covers[games[i].title],
                  game: games[i],
                  emoji: ArcadeSectionScreen._emoji[games[i].title] ?? '🎮',
                  counts:
                      ArcadeSectionScreen.playerCounts[games[i].title] ??
                      const [2, 3, 4],
                  onTap: () {
                    AudioService.playClick();
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => games[i].screen),
                    );
                  },
                ),
                childCount: games.length,
              ),
            ),
          ),
        ],
      ),
    );

    if (widget.embedded) {
      return Container(
        key: const ValueKey('arcade_section'),
        color: FlatColors.bg,
        child: body,
      );
    }
    return Scaffold(backgroundColor: FlatColors.bg, body: body);
  }
}

class _ArcadeCard extends StatelessWidget {
  final GameModel game;
  final String emoji;
  final List<int> counts;
  final VoidCallback onTap;

  const _ArcadeCard({
    required this.game,
    required this.emoji,
    required this.counts,
    required this.onTap,
    this.cover,
  });

  final String? cover;

  static const _emojiFallback = ['Noto Color Emoji'];
  static const _arDigits = ['١', '٢', '٣', '٤'];

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        AudioService.playClick();
        onTap();
      },
      child: Container(
        // نفس لغة الهوم: سطح أبيض، حد رفيع، وظل راكد، وحواف من سلّم التصميم.
        decoration: Ds.card(radius: Ds.rLg),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(game.color, Colors.white, 0.45)!,
                    Color.lerp(game.color, Colors.white, 0.7)!,
                  ],
                ),
              ),
            ),
            if (cover != null)
              Image.asset(
                cover!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Center(
                  child: Text(
                    emoji,
                    style: const TextStyle(fontSize: 46)
                        .copyWith(fontFamilyFallback: _emojiFallback),
                  ),
                ),
              )
            else
              Center(
                child: Text(
                  emoji,
                  style: const TextStyle(fontSize: 46)
                      .copyWith(fontFamilyFallback: _emojiFallback),
                ),
              ),
            // جزيئات الثيم فوق غلاف اللعبة في كروت الأركيد.
            const Positioned.fill(child: ThemeFxLayer(count: 16, scale: 1.7)),
            // تعتيم سفلي عشان الاسم يبان على أي غلاف.
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const <double>[0.42, 0.62, 1],
                      colors: <Color>[
                        Colors.transparent,
                        FlatColors.ink.withValues(alpha: 0.18),
                        FlatColors.ink.withValues(alpha: 0.82),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (cover == null)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: FlatColors.tileWhite,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: FlatColors.border),
                  ),
                  child: Text(
                    'غلاف مؤقت',
                    style: GoogleFonts.cairo(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: FlatColors.ink,
                    ).copyWith(fontFamilyFallback: _emojiFallback),
                  ),
                ),
              ),
            // الاسم وعدد اللاعبين على الغلاف نفسه: الكارت كله صورة.
            Positioned(
              left: 10,
              right: 10,
              bottom: 9,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    game.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      shadows: const <Shadow>[
                        Shadow(color: Color(0x66000000), blurRadius: 6),
                      ],
                    ).copyWith(fontFamilyFallback: _emojiFallback),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      for (final n in counts)
                        Container(
                          margin: const EdgeInsets.only(left: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            counts.length == 1
                                ? '${_arDigits[n - 1]} بس'
                                : _arDigits[n - 1],
                            style: GoogleFonts.cairo(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: FlatColors.ink,
                            ).copyWith(fontFamilyFallback: _emojiFallback),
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
    );
  }
}

/// Golden كأس الشلة banner on top of the ١٢٣٤ tab: starts a new cup, or
/// resumes the running one.
class _CupBanner extends StatelessWidget {
  final List<String> emojiFallback;
  final VoidCallback? onOpenCup;
  const _CupBanner({required this.emojiFallback, this.onOpenCup});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: CupService.instance,
      builder: (context, _) {
        final cup = CupService.instance;
        final running = cup.active && !cup.finished;
        final done = cup.active && cup.finished;
        final label = running
            ? 'الكأس شغال: الجولة ${cup.roundNumber} من ${cup.rounds} — كمّل'
            : done
            ? 'الكأس خلص! شوف البطل'
            : 'كأس الشلة';
        final sub = running
            ? 'ارجع كمّل البطولة من حيث وقفت'
            : done
            ? 'البطولة خلصت — افتح شاشة البطل'
            : 'بطولة جولات من ألعاب ١٢٣٤ — كل فوز بنقطة، والأكتر نقاط ياخد الكأس';
        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap:
              onOpenCup ??
              () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => (running || done)
                      ? const CupScreen()
                      : const CupSetupScreen(),
                ),
              ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: FlatColors.tilePastels[4],
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Text('🏆', style: TextStyle(fontSize: 36)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: GoogleFonts.cairo(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: FlatColors.ink,
                        ).copyWith(fontFamilyFallback: emojiFallback),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        style: GoogleFonts.cairo(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: FlatColors.ink.withValues(alpha: 0.75),
                        ).copyWith(fontFamilyFallback: emojiFallback),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: FlatColors.ink,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
