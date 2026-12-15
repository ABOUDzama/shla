import 'package:flutter/material.dart';
import '../models/game_model.dart';
import '../games/offline/quiz_game.dart';
import '../games/offline/tick_tock_boom.dart';
import '../games/offline/multi_touch_screen.dart';
import '../games/offline/balance_game.dart';
import '../games/offline/five_seconds_game.dart';

import '../games/offline/reverse_quiz.dart';
import '../games/offline/odd_one_out.dart';
import '../games/offline/rock_paper_scissors_game.dart';
import '../games/offline/guess_number_game.dart';
import '../games/offline/quick_math_game.dart';
import '../games/offline/quick_truth_game.dart';
import '../games/offline/number_order_game.dart';
import '../games/offline/missing_letter_game.dart';
import '../games/offline/first_letter_game.dart';
import '../games/offline/opposite_day.dart';
import '../games/offline/xo_game.dart';
import '../games/offline/seega_game.dart';
import '../games/offline/who_am_i_game.dart';
import '../games/offline/word_chain_game.dart';
import '../games/offline/truth_or_dare_game.dart';

import '../games/offline/coup_game.dart';
import '../games/offline/love_letter_game.dart';
import '../games/offline/hangman_game.dart';
import '../games/offline/connect4_game.dart';
import '../games/offline/checkers_game.dart';
import '../games/offline/backgammon_game.dart';
import '../games/offline/domino_game.dart';
import '../games/offline/uno_game.dart';
import '../games/offline/telestrations_game.dart';
import '../games/offline/pictionary_game.dart';
import '../games/offline/charades_game.dart';
import '../games/offline/gobblet_game.dart';
import '../games/offline/truth_or_lie_game.dart';
import '../games/offline/ranking_challenge_game.dart';

import '../games/offline/bus_complete_game.dart';
import '../games/offline/most_likely_game.dart';
import '../games/offline/taboo_game.dart';
import '../games/offline/memory_game.dart';
import '../games/offline/emoji_guess_game.dart';
import '../games/offline/password_game.dart';
import '../games/offline/spy_game.dart';
import '../games/offline/undercover_game.dart';
import '../games/offline/mafia_game.dart';
import '../games/offline/would_rather_game.dart';
import '../games/offline/word_story_game.dart';
import '../games/offline/never_have_i_game.dart';
import '../games/offline/proverb_game.dart';
import '../games/offline/reaction_game.dart';
import '../games/offline/stack_tower_game.dart';
import '../games/offline/colour_match_game.dart';
import '../games/offline/timing_bar_game.dart';
import '../games/offline/pattern_memory_game.dart';
import '../games/offline/tap_race_game.dart';
import '../games/offline/balloon_pop_game.dart';
import '../games/offline/fish_catch_game.dart';
import '../games/offline/crab_snap_game.dart';
import '../games/offline/snail_trail_game.dart';
import '../games/offline/cash_dash_game.dart';
import '../games/offline/reactor_quiz_game.dart';
import '../games/offline/knife_throw_game.dart';
import '../games/offline/fuse_pass_game.dart';
import '../games/offline/bone_bandits_game.dart';
import '../games/offline/keepy_kick_game.dart';
import '../games/offline/flip_runner_game.dart';
import '../games/offline/bomb_tennis_game.dart';
import '../games/offline/knockout_arena_game.dart';
import '../games/offline/vanishing_floor_game.dart';
import '../games/offline/snowball_fight_game.dart';
import '../games/offline/twin_lanes_game.dart';
import '../games/offline/lava_escape_game.dart';
import '../games/offline/tank_fight_game.dart';
import '../games/offline/rebound_game.dart';
import '../games/offline/swish_shot_game.dart';
import '../games/offline/snake_arena_game.dart';
import '../games/offline/chicken_run_game.dart';
import '../games/offline/micro_racers_game.dart';
import '../games/offline/flick_soccer_game.dart';
import '../games/offline/goal_rush_game.dart';
import '../games/offline/pigeon_game.dart';
import '../games/offline/whack_mole_game.dart';
import '../games/offline/croc_game.dart';
import '../games/offline/flappy_game.dart';
import '../games/offline/blocade_game.dart';
import '../games/offline/minigolf_game.dart';
import '../games/offline/ballshoot_game.dart';
import '../games/offline/penguins_game.dart';
import '../games/offline/orbit_game.dart';
import '../games/offline/koala_game.dart';
import '../games/offline/ludo_game.dart';
import '../games/offline/rhythm_game.dart';
import '../games/offline/air_hockey_game.dart';
import '../games/offline/who_said_game.dart';
import '../games/offline/heads_up_game.dart';
import '../games/offline/psych_game.dart';
import '../games/offline/justone_game.dart';
import '../games/offline/wavelength_game.dart';
import '../games/offline/travel_bag_game.dart';
import '../games/offline/ghost_word_game.dart';
import '../games/offline/wink_murder_game.dart';
import '../games/offline/three_rounds_game.dart';
import '../games/offline/fake_artist_game.dart';
import '../games/offline/pair_quiz_game.dart';
import '../games/offline/codenames_game.dart';
import '../games/offline/bluff_game.dart';
import '../games/offline/ai_real_game.dart';
import '../games/offline/touch_ball_game.dart';
import '../theme/funky_theme.dart';

class GameRegistry {
  static List<GameModel> games = [
    GameModel(
      title: 'إكس أو',
      description: 'لعبة إكس أو الكلاسيكية',
      icon: Icons.close,
      color: FunkyColors.mint,
      screen: TicTacToeGame(),
    ),
    GameModel(
      title: 'السيجة',
      description: 'لعبة السيجة الشعبية 3x3',
      icon: Icons.grid_3x3,
      color: FunkyColors.orange,
      screen: SeegaGame(),
    ),
    GameModel(
      title: 'جوبلت',
      description: 'تيك تاك تو بس الأحجام بتفرق! الكبير ياكل الصغير',
      icon: Icons.smart_toy,
      color: FunkyColors.pink,
      screen: GobbletGame(),
    ),
    GameModel(
      title: 'لعبة الأسئلة',
      description: 'أسئلة في مختلف المجالات مع تسجيل النقاط',
      icon: Icons.quiz,
      color: FunkyColors.amber,
      screen: QuizGame(),
    ),
    GameModel(
      title: 'قنبلة الحروف',
      description: 'قول كلمة قبل ما الموبايل ينفجر!',
      icon: Icons.timer,
      color: FunkyColors.coral,
      screen: TickTockBoom(),
    ),
    GameModel(
      title: 'تحدي اللمس',
      description: 'كل واحد يحط صباعه والتطبيق يختار واحد',
      icon: Icons.touch_app,
      color: FunkyColors.mint,
      screen: MultiTouchScreen(),
    ),
    GameModel(
      title: 'تحدي التوازن',
      description: 'حافظ على توازن الكرة أطول فترة ممكنة',
      icon: Icons.balance,
      color: FunkyColors.cyan,
      screen: BalanceGame(),
    ),
    GameModel(
      title: 'تحدي خمس ثواني',
      description: 'جاوب على السؤال في 5 ثواني بس',
      icon: Icons.speed,
      color: FunkyColors.magenta,
      screen: FiveSecondsGame(),
    ),
    GameModel(
      title: 'الأسئلة المعكوسة',
      description: 'الإجابة موجودة، خمن السؤال!',
      icon: Icons.swap_horiz,
      color: FunkyColors.mint,
      screen: ReverseQuiz(),
    ),
    GameModel(
      title: 'حجر ورقة مقص',
      description: 'أول واحد يكسب ٣ جولات ياخد المباراة',
      icon: Icons.back_hand,
      color: FunkyColors.sky,
      screen: RockPaperScissorsGame(),
    ),
    GameModel(
      title: 'خمّن الرقم',
      description: 'فرفوش اختار رقم — اعرف أقل محاولات',
      icon: Icons.tag,
      color: FunkyColors.lime,
      screen: GuessNumberGame(),
    ),
    GameModel(
      title: 'حساب سريع',
      description: '١٠ أسئلة — اختار الإجابة الصح',
      icon: Icons.calculate,
      color: FunkyColors.orange,
      screen: QuickMathGame(),
    ),
    GameModel(
      title: 'صح ولا غلط',
      description: 'جمل سريعة — ٣ أرواح وكل غلطة بتاكل واحدة',
      icon: Icons.fact_check_rounded,
      color: FunkyColors.mint,
      screen: QuickTruthGame(),
    ),
    GameModel(
      title: 'ترتيب الأرقام',
      description: 'دوس على ١ لـ ١٦ بالترتيب بأسرع وقت',
      icon: Icons.pin_rounded,
      color: FunkyColors.sky,
      screen: NumberOrderGame(),
    ),
    GameModel(
      title: 'الكلمة الناقصة',
      description: 'حرف ناقص — اختار الصح من ٤',
      icon: Icons.text_fields_rounded,
      color: FunkyColors.coral,
      screen: MissingLetterGame(),
    ),
    GameModel(
      title: 'طلع الغريب',
      description: 'مين الدخيل من الأربعة؟',
      icon: Icons.filter_3,
      color: FunkyColors.coral,
      screen: OddOneOut(),
    ),
    GameModel(
      title: 'أول حرف',
      description: 'قول كلمة بتبدأ بالحرف ده!',
      icon: Icons.font_download,
      color: FunkyColors.orange,
      screen: FirstLetterGame(),
    ),
    GameModel(
      title: 'عكس العكاس',
      description: 'أجب بإجابة غلط بسرعة!',
      icon: Icons.flip,
      color: FunkyColors.lime,
      screen: OppositeDay(),
    ),
    GameModel(
      title: 'مين أنا؟',
      description: 'خمّن الشخصية من التلميحات!',
      icon: Icons.person_search,
      color: FunkyColors.sky,
      screen: WhoAmIGame(),
    ),
    GameModel(
      title: 'سلسلة الكلمات',
      description: 'قول كلمة بتبدأ بآخر حرف من كلمة زميلك!',
      icon: Icons.record_voice_over,
      color: FunkyColors.lime,
      screen: WordChainGame(),
    ),
    GameModel(
      title: 'صراحة ولا جرأة',
      description: 'اللعبة الكلاسيكية للتحدي والصراحة',
      icon: Icons.casino,
      color: FunkyColors.magenta,
      screen: TruthOrDareGame(),
    ),
    GameModel(
      title: 'كوب',
      description:
          'كارتين مخفيين و2 عملة: ادّعي كارت، حدّي غيرك، احجب، واقتل.. آخر واحد فاضل يكسب 🃏',
      icon: Icons.style_rounded,
      color: FunkyColors.violet,
      screen: const CoupGame(),
    ),
    GameModel(
      title: 'رسالة حب',
      description:
          'اسحب كارت وارمي واحد، وخمّن واقنع وخبّي كارته.. آخر واحد صاحي ياخد القلب 💗',
      icon: Icons.favorite_rounded,
      color: FunkyColors.pink,
      screen: const LoveLetterGame(),
    ),
    GameModel(
      title: 'ارسم وخمّن',
      description: 'ارسم بصباعك والثاني يخمّن!',
      icon: Icons.brush,
      color: FunkyColors.sky,
      screen: PictionaryGame(),
    ),
    GameModel(
      title: 'تمثيل صامت',
      description: 'مثّل الكلمة بدون ما تتكلم!',
      icon: Icons.theater_comedy,
      color: FunkyColors.violet,
      screen: CharadesGame(),
    ),
    GameModel(
      title: 'حقيقة أو هبد',
      description: 'حقائق مدهشة بتظهر شوية شوية.. حقيقة ولا هبد؟',
      icon: Icons.lightbulb_outline,
      color: FunkyColors.cyan,
      screen: TruthOrLieGame(),
    ),
    GameModel(
      title: 'تحدي الترتيب',
      description: 'اكتب موضوع والـ AI يرتبهم سريًا، خمّن ترتيبهم!',
      icon: Icons.leaderboard_rounded,
      color: FunkyColors.coral,
      screen: RankingChallengeGame(),
    ),
    GameModel(
      title: 'أتوبيس كومبليت',
      description: 'لعبة الأتوبيس الشهيرة: ولد، بنت، جماد...',
      icon: Icons.directions_bus_rounded,
      color: FunkyColors.amber,
      screen: BusCompleteGame(),
    ),
    GameModel(
      title: 'مين فينا؟',
      description: 'مين أكتر واحد في الشلة ممكن يعمل كده؟ صوّتوا!',
      icon: Icons.how_to_vote_rounded,
      color: FunkyColors.lime,
      screen: MostLikelyGame(),
    ),
    GameModel(
      title: 'كلمات ممنوعة',
      description: 'وصّف الكلمة من غير ما تقول الممنوع!',
      icon: Icons.block_rounded,
      color: FunkyColors.coral,
      screen: TabooGame(),
    ),
    GameModel(
      title: 'ذاكرة الشلة',
      description: 'افتح كارتين متشابهين واجمع أكتر أزواج!',
      icon: Icons.psychology_rounded,
      color: FunkyColors.sky,
      screen: MemoryGame(),
    ),
    GameModel(
      title: 'كود نيمز',
      description: 'تلميح كلمة واحدة.. وفريقك يكشف العملاء قبل القاتل!',
      icon: Icons.grid_on,
      color: FunkyColors.sky,
      screen: CodenamesGame(),
    ),
    GameModel(
      title: 'حقيقي ولا خدعة',
      description: 'صورة قدام الشلة.. حقيقية ولا متلعبة؟ صوّتوا في سرية!',
      icon: Icons.image_search,
      color: FunkyColors.cyan,
      screen: BluffGame(),
    ),
    GameModel(
      title: 'حقيقي ولا AI',
      description: 'الصورة دي حقيقية ولا متولدة بالذكاء الاصطناعي؟ صوّتوا!',
      icon: Icons.smart_toy,
      color: FunkyColors.violet,
      screen: AiRealGame(),
    ),
    GameModel(
      title: 'مين يعرف مين؟',
      description: 'جاوب عن نفسك في سرية.. وشوف مين عارفك صح!',
      icon: Icons.handshake,
      color: FunkyColors.amber,
      screen: PairQuizGame(),
    ),
    GameModel(
      title: 'الرسام المزيف',
      description: 'واحد بيرسم من غير ما يعرف بيرسم إيه.. امسكه!',
      icon: Icons.brush,
      color: FunkyColors.pink,
      screen: FakeArtistGame(),
    ),
    GameModel(
      title: 'ثلاث جولات',
      description: 'نفس الأسماء 3 جولات: وصف، كلمة واحدة، تمثيل!',
      icon: Icons.timer,
      color: FunkyColors.violet,
      screen: ThreeRoundsGame(),
    ),
    GameModel(
      title: 'الغمّاز',
      description: 'بيقتل بالغمزة.. والمحقق معاه 3 اتهامات يمسكه!',
      icon: Icons.remove_red_eye,
      color: FunkyColors.coral,
      screen: WinkMurderGame(),
    ),
    GameModel(
      title: 'كلمة عالحبل',
      description: 'ضيف حرف وماتكملش الكلمة.. ولا تحدي اللي قبلك!',
      icon: Icons.abc,
      color: FunkyColors.violet,
      screen: GhostWordGame(),
    ),
    GameModel(
      title: 'شنطة السفر',
      description: 'قول الشنطة كلها من الذاكرة وضيف غرض.. اللي ينسى يخسر!',
      icon: Icons.luggage,
      color: FunkyColors.orange,
      screen: TravelBagGame(),
    ),
    GameModel(
      title: 'المؤشر',
      description: 'تلميح واحد.. وفريقك يقرا أفكارك على المؤشر!',
      icon: Icons.multiple_stop,
      color: FunkyColors.cyan,
      screen: WavelengthGame(),
    ),
    GameModel(
      title: 'كلمة واحدة',
      description: 'تلميحات بكلمة.. والمتشابه يتلغي! تعاونية ضد 13 كلمة',
      icon: Icons.lightbulb_outline,
      color: FunkyColors.amber,
      screen: JustOneGame(),
    ),
    GameModel(
      title: 'أقنعهم',
      description: 'اكتب إجابة مزيفة مقنعة واضحك على الشلة!',
      icon: Icons.psychology_alt,
      color: FunkyColors.violet,
      screen: PsychGame(),
    ),
    GameModel(
      title: 'خمّنها',
      description: 'الموبايل على جبهتك والشلة توصفلك.. خمّن قبل الوقت!',
      icon: Icons.phonelink_ring,
      color: FunkyColors.sky,
      screen: HeadsUpGame(),
    ),
    GameModel(
      title: 'مين قالها؟',
      description: 'إجابة سرية والشلة تخمن صاحبها!',
      icon: Icons.record_voice_over_rounded,
      color: FunkyColors.mint,
      screen: WhoSaidGame(),
    ),
    GameModel(
      title: 'أكمل المثل',
      description: 'كمّل المثل الشعبي صح قبل ما حد يسرقها منك!',
      icon: Icons.menu_book_rounded,
      color: FunkyColors.pink,
      screen: ProverbGame(),
    ),
    GameModel(
      title: 'أندر كافر',
      description: 'المدنيين معاهم كلمة والمتسللين شبهها.. اوصف واكشفهم!',
      icon: Icons.groups_rounded,
      color: FunkyColors.violet,
      screen: UndercoverGame(),
    ),
    GameModel(
      title: 'مافيا',
      description: 'مافيا خفية بينكم.. ليلًا بتقتل ونهارًا القرية بتحقق!',
      icon: Icons.nightlight_round,
      color: FunkyColors.pink,
      screen: MafiaGame(),
    ),
    GameModel(
      title: 'لو خيروك',
      description: 'اختيارين صعبين.. صوّت في السر وشوف مين مع مين!',
      icon: Icons.compare_arrows_rounded,
      color: FunkyColors.amber,
      screen: WouldRatherGame(),
    ),
    GameModel(
      title: 'أنا عمري ما',
      description: 'لعبة الاعترافات: اقرا الجملة ومين عملها يعترف!',
      icon: Icons.front_hand_rounded,
      color: FunkyColors.pink,
      screen: NeverHaveIGame(),
    ),
    GameModel(
      title: 'كلمة بكلمة',
      description: 'كل واحد يضيف كلمة.. ونشوف القصة هتوصل لفين!',
      icon: Icons.menu_book_rounded,
      color: FunkyColors.mint,
      screen: WordStoryGame(),
    ),
    GameModel(
      title: 'الجاسوس',
      description: 'واحد فيكم ميعرفش المكان.. اكشفوه قبل ما يعرفه!',
      icon: Icons.person_search_rounded,
      color: FunkyColors.violet,
      screen: SpyGame(),
    ),
    GameModel(
      title: 'كلمة السر',
      description: 'تلميح بكلمة واحدة والباقي يخمنوا كلمة السر',
      icon: Icons.key_rounded,
      color: FunkyColors.amber,
      screen: PasswordGame(),
    ),
    GameModel(
      title: 'إيموجي إيه؟',
      description: 'خمّن الكلمة أو الموقف من الإيموجي بس!',
      icon: Icons.emoji_emotions_rounded,
      color: FunkyColors.amber,
      screen: EmojiGuessGame(),
    ),
    GameModel(
      title: 'أسرع رد فعل',
      description:
          'الشاشة تقلب خضرا واللي يدوس الأول يكسب! دوس بدري = خصم نقطة',
      icon: Icons.bolt,
      color: FunkyColors.lime,
      screen: ReactionGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'حية الشلة',
      description: 'لفّ حيتك بزرار واحد، كل التفاح وكبّر، ومتخبطش في حد!',
      icon: Icons.turn_right,
      color: FunkyColors.mint,
      screen: SnakeArenaGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'اضرب الخلد',
      description:
          'الخلد بيطلع وينزل بسرعة.. اضربه في مربعك قبل ما يهرب واجمع أكتر نقط!',
      icon: Icons.grid_on,
      color: FunkyColors.lime,
      screen: WhackMoleGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'جري الفراخ',
      description:
          'اقلب الجاذبية بدوسة واحدة وانط فوق الحفر! آخر فرخة واقفة تكسب',
      icon: Icons.flutter_dash,
      color: FunkyColors.amber,
      screen: ChickenRunGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'ميكرو ريسرز',
      description:
          'سباق ميني بزرار واحد! بدّل بين ٣ حارات واهرب من الصناديق والزيت ولمّ البطاريات لحد خط النهاية',
      icon: Icons.speed,
      color: FunkyColors.orange,
      screen: MicroRacersGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'فليك الشلة',
      description:
          'كورة بالأزارير! اسحب قرصك ورا وسيبه يتفلّك على الكورة، وأول واحد يسجّل ٣ جوون يكسب',
      icon: Icons.sports_soccer,
      color: FunkyColors.mint,
      screen: FlickSoccerGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'جري الجون',
      description:
          'زرار واحد: سيبه يلفّ ودوسّه يجري! خبط الكورة في جون الخصم وأول واحد يوصل ٣ يكسب',
      icon: Icons.directions_run,
      color: FunkyColors.lime,
      screen: GoalRushGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'أطعم الحمامة',
      description:
          'مقلاع في ركنك وحمامة جعانة! دوس في الوقت الصح وأطعمها فتافيت العيش',
      icon: Icons.flutter_dash,
      color: FunkyColors.sky,
      screen: PigeonGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'تحدّي الإيقاع',
      description: 'اسمع الإيقاع وقلّده تصفيق 👏 أو دوس 👆.. أدق توقيت يكسب',
      icon: Icons.music_note,
      color: FunkyColors.violet,
      screen: const RhythmGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'هوكي الشلة',
      description:
          'اسحب المضرب واضرب القرص في جون الخصم! لاعبين وش في وش أو ضد بوت.. أول واحد يسجّل ٥ يكسب',
      icon: Icons.sports_hockey,
      color: FunkyColors.sky,
      screen: const AirHockeyGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'لودو الشلة',
      description:
          'لودو كلاسيك: طلّع أحجارك بـ٦، كُل اللي يقابلك، وأول واحد يدخل الأربعة البيت يكسب!',
      icon: Icons.casino,
      color: FunkyColors.lime,
      screen: const LudoGameScreen(),
      arcade1234: true,
    ),
    GameModel(
      title: 'تمساح الشلة',
      description:
          'دوس على ضرسة من ضروس التمساح.. واحدة فيهم موجوعة! اللي يقضمه يطلع خاسر وآخر واحد عايش يكسب 🐊',
      icon: Icons.cruelty_free,
      color: FunkyColors.mint,
      screen: const CrocGameScreen(),
      arcade1234: true,
    ),
    GameModel(
      title: 'بلوكيد',
      description:
          'وصّل بيدقك للضلع التاني قبل الكل.. تحرك خطوة أو حط حيطة تقفل على اللي قدامك 🧱',
      icon: Icons.grid_4x4,
      color: FunkyColors.sky,
      screen: const BlocadeGameScreen(),
      arcade1234: true,
    ),
    GameModel(
      title: 'فلابي الشلة',
      description:
          'دوس عشان الفرخة ترفع وتعدي من فتحات المواسير.. كل واحد رحلة واللي يعدي أكتر يكسب 🐦',
      icon: Icons.flight,
      color: FunkyColors.sky,
      screen: const FlappyGameScreen(),
      arcade1234: true,
    ),
    GameModel(
      title: 'جولف الشلة',
      description:
          '٣ حفر ميني جولف بالتناوب.. اسحب من الكورة وصوّب، وأقل ضربات يكسب ⛳',
      icon: Icons.golf_course,
      color: FunkyColors.mint,
      screen: const MiniGolfGameScreen(),
      arcade1234: true,
    ),
    GameModel(
      title: 'تصويب الشلة',
      description:
          'بلالين بتطير وانت تفرقعها! ١٢ بالونة لكل واحد بالتناوب.. اللي يفرقع أكتر يكسب 🎈',
      icon: Icons.sports_esports,
      color: FunkyColors.coral,
      screen: const BallShootGameScreen(),
      arcade1234: true,
    ),
    GameModel(
      title: 'حرب البطاريق',
      description:
          'مبارزة كرات تلج فوق جبل الجليد! اسحب من البطريق وصوّب.. أول واحد يصيب التاني يكسب 🐧',
      icon: Icons.ac_unit,
      color: FunkyColors.cyan,
      screen: const PenguinsGameScreen(),
      arcade1234: true,
    ),
    GameModel(
      title: 'وحش المدار',
      description:
          'الوحش بيلف حوالين كوكبه والنيازك نازلة! دوس تنط بين المدارين.. اللي يعيش أطول يكسب 👾',
      icon: Icons.public,
      color: FunkyColors.violet,
      screen: const OrbitGameScreen(),
      arcade1234: true,
    ),
    GameModel(
      title: 'كوالا الفضاء',
      description:
          'الكوالا في سفينته والنيازك نازلة! السفينة بتلف لوحدها وانت تضرب ليزر.. اللي يدمّر أكتر يكسب 🐨',
      icon: Icons.rocket_launch,
      color: FunkyColors.violet,
      screen: const KoalaGameScreen(),
      arcade1234: true,
    ),
    GameModel(
      title: 'برج التكديس',
      description:
          'طوبة بتتحرك يمين وشمال.. دوس في الوقت الصح وسقّطها! الجزء اللي يطلع برّه بيتقطع، واللي يوقّع الطوبة بيطلع برّه',
      icon: Icons.layers,
      color: FunkyColors.coral,
      screen: const StackTowerGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'طابِق اللون',
      description:
          'كلمة «أحمر» مكتوبة بالأزرق! دوس على لون الحبر مش معنى الكلمة.. ٤٥ ثانية و٣ قلوب',
      icon: Icons.palette,
      color: FunkyColors.pink,
      screen: const ColourMatchGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'شريط التوقيت',
      description:
          'إبرة بتجري على الشريط.. أوقفها في المنطقة الذهبية! ٥ محاولات لكل لاعب وأعلى مجموع يكسب',
      icon: Icons.speed,
      color: FunkyColors.amber,
      screen: const TimingBarGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'كرِّر النمط',
      description:
          'الشبكة بتنوّر مربعات ورا بعض.. احفظ الترتيب وكرّره! غلطة واحدة بتنهي جولتك',
      icon: Icons.grid_3x3,
      color: FunkyColors.violet,
      screen: const PatternMemoryGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'سباق النقر',
      description:
          'دوس على ركنك بأسرع ما تقدر لمدة ١٠ ثواني! أكتر نقرات يكسب السباق، وأول واحد يكسب سباقين ياخد الماتش',
      icon: Icons.touch_app,
      color: FunkyColors.orange,
      screen: const TapRaceGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'لا تفجّر البالون',
      description:
          'بالونة بتكبر وبتكبر.. أقفِل على أعلى رقم قبل ما تفرقع! اللي يفرقعها ياخد صفر',
      icon: Icons.celebration,
      color: FunkyColors.sky,
      screen: const BalloonPopGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'صيد السمك',
      description:
          'سمكة بتطلع في النص فجأة.. أول واحد يدوس على ركنه بعد السمكة الحلوة يصطادها! السمكة السودا سامة والدوس بدري بيخسر نقطة',
      icon: Icons.waves,
      color: FunkyColors.sky,
      screen: const FishCatchGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'اقبض على لونك',
      description:
          'دواير ملونة بتعدّي في النص.. دوس على دايرة لونك بس! دايرة لون غيرك النقطة بتروح له، والقنبلة السودا بتخسر نقطة',
      icon: Icons.bubble_chart,
      color: FunkyColors.coral,
      screen: const CrabSnapGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'لوّن أرضك',
      description:
          'اسحب صباعك ولوّن الأرض بلونك، وكل لون خصمك بتسرقه! بعد ٤٥ ثانية اللي ملوّن أكبر مساحة يكسب',
      icon: Icons.brush,
      color: FunkyColors.mint,
      screen: const SnailTrailGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'اجمع الفلوس',
      description:
          'فلوس بتعوم في النص.. اسحب العملة (١) أو الورقة (٣) لخزنتك قبل ما تختفي! أول واحد يوصل ١٥ جنيه يكسب',
      icon: Icons.monetization_on,
      color: FunkyColors.amber,
      screen: const CashDashGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'صح ولا غلط؟',
      description:
          'مسألة حساب بتطلع في النص.. لو صح دوس على ركنك بسرعة قبل غيرك! ولو غلط ودوست بتخسر نقطة. ١٠ أسئلة وأول واحد يوصل ٧ يكسب',
      icon: Icons.psychology,
      color: FunkyColors.violet,
      screen: const ReactorQuizGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'ارمِ السكين',
      description:
          'عجلة بتلف ومؤشر بيدور.. دوس في اللحظة اللي يبقى فيها في الأخضر! المنطقة بتصغّر والسكاكين القديمة والحمرا بيخسّروك',
      icon: Icons.explore,
      color: FunkyColors.cyan,
      screen: const KnifeThrowGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'مرّر القنبلة',
      description:
          'القنبلة بتلف في النص وفتيلها بيخلص! مرّرها للي بعدك في اللحظة الصح، ولو وقعت منك كل اللي غيرك بياخد نقطة. أول واحد يوصل ٣ نقط يكسب',
      icon: Icons.bolt,
      color: FunkyColors.coral,
      screen: const FusePassGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'لصوص العضم',
      description:
          'عضمة في نص الحلبة وكل كلب عايزها! اسحب كلبك يخطفها واهرب، ولمسة واحدة بتسرقها منك. اللي يمسكها ٢٠ ثانية يكسب',
      icon: Icons.pets,
      color: FunkyColors.amber,
      screen: const BoneBanditsGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'شوط وما توقعهاش',
      description:
          'كورة بتقع بالجاذبية في ركنك.. دوس تشوطها لفوق قبل ما تلمس الأرض! كل وقوع بيخسّرك قلب، وآخر واحد واقف يكسب',
      icon: Icons.sports_soccer,
      color: FunkyColors.mint,
      screen: const KeepyKickGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'العدّاء المقلوب',
      description:
          'دوس على حارتك عشان تقلب الجاذبية بين السقف والأرض وتعدّي من الطوب! آخر واحد واقف بيكسب الجولة، وأول واحد يكسب جولتين ياخد الماتش',
      icon: Icons.directions_run,
      color: FunkyColors.orange,
      screen: const FlipRunnerGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'تنس القنابل',
      description:
          'قنبلة بتتنطط في الملعب وبتسرّع مع كل ضربة! شوطها بعيد عن ربعك قبل ما فتيلها يخلص، ولو انفجرت عندك بتخسر قلب. آخر واحد عنده قلوب يكسب',
      icon: Icons.sports_volleyball,
      color: FunkyColors.coral,
      screen: const BombTennisGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'حلبة الإقصاء',
      description:
          'حلبة دائرية وكل لاعب كورة! اسحب كورتك ورا وسيبها تتفلّك في اللي قدامك عشان تطرده برّه. آخر كورة واقفة بتكسب الجولة، وأول واحد يكسب جولتين ياخد الماتش',
      icon: Icons.sports_esports,
      color: FunkyColors.violet,
      screen: const KnockoutArenaGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'الأرض بتختفي',
      description:
          'شبكة طوب وكل طوبة بتدوس عليها بتتكسر وتقع بعد ثانية! اسحب عشان تتحرك خطوة، وآخر واحد واقف يكسب',
      icon: Icons.grid_4x4,
      color: FunkyColors.sky,
      screen: const VanishingFloorGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'حرب كرات التلج',
      description:
          'كل لاعب في الحلبة بيرمي تلج على اللي قدامه! اسحب عشان تتحرك ودوس زرّك عشان ترمي على أقرب خصم. أكتر إصابات في ٦٠ ثانية يكسب',
      icon: Icons.ac_unit,
      color: FunkyColors.cyan,
      screen: const SnowballFightGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'المسارين',
      description:
          'حارتك مقسومة مسارين: عملات وعوائق بتعدّي! دوس فوق أو تحت عشان تبدّل المسار، لمّ العملات واهرب من العوائق. أكتر عملات في ٤٥ ثانية يكسب',
      icon: Icons.swap_horiz,
      color: FunkyColors.lime,
      screen: const TwinLanesGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'اهرب من الحمم',
      description:
          'حارة عمودية والطوب نازل والحمم طالعة! دوس عشان تنط للطوبة اللي فوقك قبل ما الحمم تلحقك. آخر واحد عايش يكسب',
      icon: Icons.whatshot,
      color: FunkyColors.coral,
      screen: const LavaEscapeGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'حرب الدبابات',
      description:
          'دبابتك بتلف لوحدها! دوس زرّك عشان تمشي وتضرب في الوقت الصح، وأول واحد يجيب ٥ إصابات يكسب',
      icon: Icons.shield,
      color: FunkyColors.coral,
      screen: const TankFightGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'الارتداد',
      description:
          'كورة بتتنطط في الملعب! اسحب مضربك على ضلعك عشان تردّها، ولو عدّت منك الناحية اللي قصادك بتسجّل. أول واحد يكسب ٥ جولات ياخد الماتش',
      icon: Icons.sports_tennis,
      color: FunkyColors.sky,
      screen: const ReboundGame(),
      badge: 'جديد',
      arcade1234: true,
    ),
    GameModel(
      title: 'تصويب السلة',
      description:
          'اسحب الكورة لفوق ناحية السلة وسيبها تطير بقوس! كل لاعب ليه دور، وأكتر سلّات قبل ما الوقت يخلص يكسب',
      icon: Icons.sports_basketball,
      color: FunkyColors.orange,
      screen: const SwishShotGame(),
      badge: 'جديد',
      arcade1234: true,
    ),

    GameModel(
      title: 'الكلمة المخفية',
      description:
          'واحد يختار كلمة سرية والتاني يخمّن حرف حرف. ٦ غلطات والكلمة بتتقفل!',
      icon: Icons.keyboard,
      color: FunkyColors.amber,
      screen: HangmanGame(),
      arcade1234: true,
    ),

    GameModel(
      title: 'أونو',
      description:
          'أونو ١٠٨ كارت: طابق اللون أو الرقم، كروت خاصة، واللي إيده تفضى يكسب.',
      icon: Icons.style,
      color: FunkyColors.pink,
      screen: UnoGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'تليفون الرسم',
      description:
          'سلسلة على موبايل واحد: رسم، تخمين، رسم، وفي الآخر فك السلسلة.',
      icon: Icons.brush,
      color: FunkyColors.sky,
      screen: TelestrationsGame(),
    ),
    GameModel(
      title: 'دومينو',
      description:
          'دومينو ٢٨ حجر: طابق الأطراف، اسحب من المخزن، واللي يخلص حجره يكسب.',
      icon: Icons.view_module,
      color: FunkyColors.mint,
      screen: DominoGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'الطاولة',
      description: 'طاولة: ١٥ قطعة، زهر، ضرب القطع للبار، والخروج من البيت.',
      icon: Icons.casino,
      color: FunkyColors.amber,
      screen: BackgammonGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'الضامة',
      description:
          'ضامة مصرية: ١٢ قطعة لكل واحد، أكل إجباري، وترقية لبنت في آخر صف.',
      icon: Icons.grid_on,
      color: FunkyColors.violet,
      screen: CheckersGame(),
      arcade1234: true,
    ),
    GameModel(
      title: 'أربعة في صف',
      description:
          '٧ أعمدة و٦ صفوف: نزّل قرصك وخلي ٤ ورا بعض أفقي أو رأسي أو بالعرض.',
      icon: Icons.view_column,
      color: FunkyColors.coral,
      screen: Connect4Game(),
      arcade1234: true,
    ),
    GameModel(
      title: 'كورة اللمسة',
      description:
          'كورة ملونة بتلف على الشاشة وبتصغّر.. اللون بيحدد صاحبها، وهو بس اللي يلمسها قبل ما تطير!',
      icon: Icons.sports_volleyball,
      color: FunkyColors.orange,
      screen: const TouchBallGame(),
    ),
    // كورة الشلة (SoccerGame) removed from the playable list by user request
    // (2026-11-26 00:45); code kept in games/offline/soccer_*.dart.
  ];
}
