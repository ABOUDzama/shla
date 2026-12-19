/// Art per game title (tile PNGs under assets/tiles). Shared by the home grid
/// and by the home-screen widget sync, which needs the same mapping to pick the
/// featured game's widget art.
import 'game_art_generated.dart';
import 'game_covers_arcade.dart';

const Map<String, String> kGameArt = {
  'حية الشلة': 'assets/tiles/snake.webp',
  'اضرب الخلد': 'assets/tiles/mole.webp',
  'جري الفراخ': 'assets/tiles/chicken_run.webp',
  'ميكرو ريسرز': 'assets/tiles/micro_racers.webp',
  'بلوكيد': 'assets/tiles/block_puzzle.webp',
  'جولف الشلة': 'assets/tiles/golf.webp',
    'الشيفرة': 'assets/tiles/code.webp',
    'تحدي الترتيب': 'assets/tiles/ranking.webp',
    'كلمتك وكلمتي': 'assets/tiles/word_match.webp',
    'تمثيل بالأفلام': 'assets/tiles/film_charades.webp',
    'حقيقي ولا خدعة': 'assets/tiles/truth_lie.webp',
    'كورة اللمسة': 'assets/tiles/touch_ball_scene.webp',
    'حجر ورقة مقص': 'assets/tiles/rps.webp',
    'خمّن الرقم': 'assets/tiles/guess_number.webp',
    'حساب سريع': 'assets/tiles/quick_math.webp',
    'صح ولا غلط': 'assets/tiles/quick_truth.webp',
    'ترتيب الأرقام': 'assets/tiles/number_order.webp',
    'الكلمة الناقصة': 'assets/tiles/missing_letter.webp',
    'تحدّي الإيقاع': 'assets/tiles/rhythm.webp',
    'هوكي الشلة': 'assets/tiles/hockey.webp',
    'لودو الشلة': 'assets/tiles/ludo.webp',
    'إكس أو': 'assets/tiles/xo.webp',
    'السيجة': 'assets/tiles/seega.webp',
    'جوبلت': 'assets/tiles/goblet.webp',
    'لعبة الأسئلة': 'assets/tiles/quiz.webp',
    'قنبلة الحروف': 'assets/tiles/letter_bomb.webp',
    'تحدي اللمس': 'assets/tiles/touch_challenge.webp',
    'تحدي التوازن': 'assets/tiles/balance.webp',
    'تحدي خمس ثواني': 'assets/tiles/five_seconds.webp',
    'الأسئلة المعكوسة': 'assets/tiles/reverse_questions.webp',
    'طلع الغريب': 'assets/tiles/odd_one_out.webp',
    'أول حرف': 'assets/tiles/first_letter.webp',
    'عكس العكاس': 'assets/tiles/reverse_reverse.webp',
    'مين أنا؟': 'assets/tiles/who_am_i.webp',
    'سلسلة الكلمات': 'assets/tiles/word_chain.webp',
    'صراحة ولا جرأة': 'assets/tiles/truth_or_dare.webp',
    'كوب': 'assets/tiles/cup_pong.webp',
    'ارسم وخمّن': 'assets/tiles/draw_guess.webp',
    'تمثيل صامت': 'assets/tiles/charades.webp',
    'حقيقة أو هبد': 'assets/tiles/truth_or_nonsense.webp',
    'أتوبيس كومبليت': 'assets/tiles/bus_complete.webp',
    'مين فينا؟': 'assets/tiles/who_among_us.webp',
    'كلمات ممنوعة': 'assets/tiles/forbidden_words.webp',
    'ذاكرة الشلة': 'assets/tiles/memory_shellty.webp',
    'كود نيمز': 'assets/tiles/code_names.webp',
    'حقيقي ولا AI': 'assets/tiles/real_or_ai.webp',
    'مين يعرف مين؟': 'assets/tiles/who_knows_whom.webp',
    'الرسام المزيف': 'assets/tiles/fake_artist.webp',
    'ثلاث جولات': 'assets/tiles/three_rounds.webp',
    'الغمّاز': 'assets/tiles/winker.webp',
    'كلمة عالحبل': 'assets/tiles/word_on_rope.webp',
    'شنطة السفر': 'assets/tiles/suitcase.webp',
    'المؤشر': 'assets/tiles/pointer.webp',
    'كلمة واحدة': 'assets/tiles/one_word.webp',
    'أقنعهم': 'assets/tiles/convince.webp',
    'خمّنها': 'assets/tiles/guess_it.webp',
    'مين قالها؟': 'assets/tiles/who_said_it.webp',
    'أكمل المثل': 'assets/tiles/proverbs.webp',
    'أندر كافر': 'assets/tiles/undercover.webp',
    'لو خيروك': 'assets/tiles/if_you_had_to.webp',
    'أنا عمري ما': 'assets/tiles/never_have_i.webp',
    'كلمة بكلمة': 'assets/tiles/word_by_word.webp',
    'الجاسوس': 'assets/tiles/spy.webp',
    'كلمة السر': 'assets/tiles/password.webp',
    'إيموجي إيه؟': 'assets/tiles/which_emoji.webp',
    'تليفون الرسم': 'assets/tiles/drawing_telephone.webp',
};

/// The hand-written map with the generated covers merged over it: every screen
/// reads this, so a newly generated cover shows up without touching them.
final Map<String, String> kGameArtAll = <String, String>{
  ...kGameArtGenerated,
  // أغلفة الأركيد كانت في خريطة لوحدها جوه الشاشة، فصفحة تعريف ٤٩ لعبة
  // كانت بتطلع مربع فاضي. ضمّها هنا يخلي كل لعبة ليها غلاف في كل شاشة.
  ...kArcadeCovers,
  // الغلاف الكرتوني بيكسب فوق أي غلاف قديم: الأركيد كان آخر واحد في الترتيب
  // فبياكل أغلفة kGameArt، والتايل في الهوم كان بيرجع للقديم.
  ...kGameArt,
};
