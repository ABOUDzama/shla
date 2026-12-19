/// Art per game title (tile PNGs under assets/tiles). Shared by the home grid
/// and by the home-screen widget sync, which needs the same mapping to pick the
/// featured game's widget art.
import 'game_art_generated.dart';
import 'game_covers_arcade.dart';

const Map<String, String> kGameArt = {
    'إكس أو': 'assets/tiles/xo.webp',
    'السيجة': 'assets/tiles/seega.webp',
    'جوبلت': 'assets/tiles/goblet.webp',
    'لعبة الأسئلة': 'assets/tiles/questions.webp',
    'قنبلة الحروف': 'assets/tiles/letter_bomb.webp',
    'تحدي اللمس': 'assets/tiles/touch.webp',
    'تحدي التوازن': 'assets/tiles/balance.webp',
    'تحدي خمس ثواني': 'assets/tiles/five_seconds.webp',
    'الأسئلة المعكوسة': 'assets/tiles/reverse_quiz.webp',
    'طلع الغريب': 'assets/tiles/odd_one.webp',
    'أول حرف': 'assets/tiles/first_letter.webp',
    'عكس العكاس': 'assets/tiles/opposite.webp',
    'كلمة بكلمة': 'assets/tiles/story.webp',
    'الشيفرة': 'assets/tiles/code.webp',
    'لو خيروك': 'assets/tiles/would_rather.webp',
    'أنا عمري ما': 'assets/tiles/never_have_i.webp',
    'تحدي الترتيب': 'assets/tiles/ranking.webp',
    'أتوبيس كومبليت': 'assets/tiles/bus.webp',
    'مين فينا؟': 'assets/tiles/most_likely.webp',
    'كلمات ممنوعة': 'assets/tiles/taboo.webp',
    'ذاكرة الشلة': 'assets/tiles/memory.webp',
    'مين قالها؟': 'assets/tiles/who_said.webp',
    'أكمل المثل': 'assets/tiles/proverb.jpg',
    'أندر كافر': 'assets/tiles/undercover.webp',
    'الجاسوس': 'assets/tiles/spy.webp',
    'كلمة السر': 'assets/tiles/password.webp',
    'إيموجي إيه؟': 'assets/tiles/emoji_guess.webp',
    'كلمتك وكلمتي': 'assets/tiles/word_match.webp',
    'ارسم وخمّن': 'assets/tiles/draw.webp',
    'تمثيل صامت': 'assets/tiles/charades.webp',
    'تمثيل بالأفلام': 'assets/tiles/film_charades.webp',
    'حقيقة أو هبد': 'assets/tiles/truth_cap.webp',
    'كوب': 'assets/tiles/coup.webp',
    'صراحة ولا جرأة': 'assets/tiles/truth_dare.webp',
    'مين أنا؟': 'assets/tiles/who_am_i.webp',
    'سلسلة الكلمات': 'assets/tiles/word_chain.webp',
    'كود نيمز': 'assets/tiles/codenames.webp',
    'تليفون الرسم': 'assets/tiles/telestrations.webp',
    'حقيقي ولا خدعة': 'assets/tiles/truth_lie.webp',
    'حقيقي ولا AI': 'assets/tiles/ai_real.webp',
    'مين يعرف مين؟': 'assets/tiles/pair_quiz.webp',
    'الرسام المزيف': 'assets/tiles/fake_artist.webp',
    'ثلاث جولات': 'assets/tiles/three_rounds.webp',
    'الغمّاز': 'assets/tiles/wink_murder.webp',
    'كلمة عالحبل': 'assets/tiles/ghost_word.webp',
    'شنطة السفر': 'assets/tiles/travel_bag.webp',
    'المؤشر': 'assets/tiles/wavelength.webp',
    'كلمة واحدة': 'assets/tiles/just_one.webp',
    'أقنعهم': 'assets/tiles/psych.webp',
    'خمّنها': 'assets/tiles/heads_up.webp',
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
};

/// The hand-written map with the generated covers merged over it: every screen
/// reads this, so a newly generated cover shows up without touching them.
final Map<String, String> kGameArtAll = <String, String>{
  ...kGameArt,
  ...kGameArtGenerated,
  // أغلفة الأركيد كانت في خريطة لوحدها جوه الشاشة، فصفحة تعريف ٤٩ لعبة
  // كانت بتطلع مربع فاضي. ضمّها هنا يخلي كل لعبة ليها غلاف في كل شاشة.
  ...kArcadeCovers,
};
