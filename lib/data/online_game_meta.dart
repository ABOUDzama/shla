// عناوين وأيقونات ألعاب الأونلاين، عشان شاشة «إزاي تلعب» تطلع قبل أي
// لعبة أونلاين من مكان واحد بدل ما تتكتب في كل شاشة لوحدها.
import 'package:flutter/widgets.dart';

class OnlineGameMeta {
  final String title;
  final String emoji;
  const OnlineGameMeta(this.title, this.emoji);
}

const Map<String, OnlineGameMeta> kOnlineGameMeta = <String, OnlineGameMeta>{
  'xo': OnlineGameMeta('إكس أو', '❌⭕'),
  'seega': OnlineGameMeta('السيجة', '♟️'),
  'gobblet': OnlineGameMeta('جوبلت', '🔴🔵'),
  'codenames': OnlineGameMeta('كود نيمز', '🕵️'),
  'spy': OnlineGameMeta('الجاسوس', '🕵️'),
  'mafia': OnlineGameMeta('مافيا', '🔫'),
  'undercover': OnlineGameMeta('أندر كافر', '🥷'),
  'wavelength': OnlineGameMeta('المؤشر', '📶'),
  'heads_up': OnlineGameMeta('خمّنها', '🤔'),
  'just_one': OnlineGameMeta('كلمة واحدة', '1️⃣'),
  'psych': OnlineGameMeta('أقنعهم', '🤥'),
  'would_rather': OnlineGameMeta('لو خيروك', '🤔'),
  'five_seconds': OnlineGameMeta('تحدي الـ٥ ثواني', '⏱️'),
  'pictionary': OnlineGameMeta('ارسم وخمّن', '🎨'),
  'truth_or_dare': OnlineGameMeta('صراحة ولا جرأة', '😈'),
  'word_chain': OnlineGameMeta('سلسلة الكلمات', '⏱️'),
  'first_letter': OnlineGameMeta('أول حرف', '🔤'),
  'tick_tock_boom': OnlineGameMeta('قنبلة الحروف', '💣'),
  'quiz': OnlineGameMeta('لعبة الأسئلة', '🧠'),
  'who_am_i': OnlineGameMeta('مين أنا؟', '🎭'),
  'ranking_challenge': OnlineGameMeta('تحدي الترتيب', '🎯'),
  'bus_complete': OnlineGameMeta('أتوبيس كومبليت', '🚌'),
  'most_likely': OnlineGameMeta('مين فينا؟', '🫵'),
  'taboo': OnlineGameMeta('كلمات ممنوعة', '🙊'),
  'memory_match': OnlineGameMeta('ذاكرة الشلة', '🧠'),
  'emoji_guess': OnlineGameMeta('إيموجي إيه؟', '🧩'),
  'multi_touch': OnlineGameMeta('تحدي اللمس', '👆'),
  'balance_game': OnlineGameMeta('تحدي التوازن', '⚖️'),
  'reverse_quiz': OnlineGameMeta('الأسئلة المعكوسة', '🔄'),
  'odd_one_out': OnlineGameMeta('طلع الغريب', '🔍'),
  'opposite_game': OnlineGameMeta('عكس العكاس', '🙃'),
  'truth_or_lie': OnlineGameMeta('حقيقة أو هبد', '💡'),
  'ai_real': OnlineGameMeta('حقيقي ولا AI', '🤖'),
  'ghost_word': OnlineGameMeta('كلمة عالحبل', '👻'),
  'pair_quiz': OnlineGameMeta('مين يعرف مين؟', '🤝'),
  'wink_murder': OnlineGameMeta('الغمّاز', '😉'),
  'three_rounds': OnlineGameMeta('ثلاث جولات', '⏱️'),
  'fake_artist': OnlineGameMeta('الرسام المزيف', '🖌️'),
  'reactor_quiz': OnlineGameMeta('صح ولا غلط؟', '⚡'),
  'love_letter': OnlineGameMeta('رسالة حب', '💌'),
  'blocade': OnlineGameMeta('بلوكيد', '🧱'),
  'domino': OnlineGameMeta('دومينو', '🁣'),
  'ludo': OnlineGameMeta('لودو', '🎲'),
  'bluff': OnlineGameMeta('حقيقي ولا خدعة', '🤥'),
  'password': OnlineGameMeta('كلمة السر', '🔑'),
  'travel_bag': OnlineGameMeta('شنطة السفر', '🧳'),
  'word_story': OnlineGameMeta('كلمة بكلمة', '📖'),
  'who_said': OnlineGameMeta('مين قالها؟', '🗣️'),
  'proverb': OnlineGameMeta('أكمل المثل', '📜'),
  'never_have_i': OnlineGameMeta('أنا عمري ما', '🙅'),
  'charades': OnlineGameMeta('تمثيل صامت', '🎭'),
};

/// خطوات «إزاي تلعب» لكل لعبة. أي لعبة مش موجودة هنا بتعرض وصفها من
/// سجل الألعاب (سطر واحد)، فاللي بيتكتب هنا لازم يكون خطوات حقيقية.
const Map<String, List<String>> kOnlineGameSteps = <String, List<String>>{
  'five_seconds': <String>[
    'اللاعب بيقرأ السؤال، ومعه ٥ ثواني بس للإجابة.',
    'عدّ الثواني بيبدأ أول ما تقرا السؤال، فمتضيّعش وقت في التفكير.',
    'لو عدّيت الـ٥ ثواني من غير إجابة، الجولة بتروح على اللاعب اللي بعده.',
  ],
  'mafia': <String>[
    'الأدوار بتتوزع سرًا: مافيا، دكتور، محقق، وباقي اللاعبين مواطنين.',
    'بالليل المافيا بتختار ضحية، والدكتور بيحمي واحد، والمحقق بيسأل عن لاعب.',
    'بالنهار الكل بيتناقش ويصوّت مين يشيلوه من اللعبة.',
    'المافيا بتكسب لما عددهم يساوي عدد المواطنين، والمواطنين بيكسبوا لما يشيلوا المافيا كلها.',
  ],
  'codenames': <String>[
    'في شبكة ٢٥ كلمة، فريقين: أحمر وأزرق.',
    'قائد كل فريق شايف كلمات فريقه بس، وبيقول كلمة تلميح واحدة + رقم.',
    'الفريق بيختار الكلمات اللي تلمح لها من غير ما يفتح كلمة الفريق التاني أو القاتل.',
    'الفريق اللي يفتح كلماته كلها الأول بيكسب.',
  ],
  'xo': <String>[
    'الشبكة ٣×٣، واللاعبين بيتناوبوا على الخانات.',
    'اللي يكمّل صف أو عمود أو قطر بعلامته الأول بيكسب.',
    'لو الشبكة اتملت من غير فايز، الجولة تعادل.',
  ],
  'seega': <String>[
    'كل لاعب بيحط قطعه على الشبكة ٣×٣.',
    'بعد مرحلة الحط، الحركة بتبدأ، والقطعة اللي بين قطعتين للخصم بتتاكل.',
    'اللي يفضل معاه قطع على الشبكة بيكسب.',
  ],
  'gobblet': <String>[
    'قطع بأحجام مختلفة: الصغير بيتحط جوه الكبير.',
    'الكبير يقدر يغطي على قطعة صغيرة موجودة، ويظهرها تاني لما يتحرك.',
    'اللي يكمّل ٣ قطع من نفس لونه بيكسب.',
  ],
  'spy': <String>[
    'كل اللاعبين بيعرفوا الكلمة السرية ما عدا الجاسوس.',
    'كل واحد بيقول وصف قصير للكلمة من غير ما يقولها.',
    'بعد كل الجولات الكل بيصوّت مين الجاسوس، والجاسوس بيحاول يخمّن الكلمة.',
  ],
  'bluff': <String>[
    'الكروت بتتوزع، واللاعب بيعلن رقم بيلعب عليه.',
    'ممكن تعلن الحقيقة، وممكن تبلّف — والباقي بيقرروا يصدّقوا ولا يشكّوا.',
    'اللي بيتكشف بيلف ياخد الكروت، واللي يخلص كروته الأول بيكسب.',
  ],
  'quiz': <String>[
    'الأسئلة بتظهر واحد ورا التاني مع اختيارات.',
    'كل إجابة صح بتاخد نقط، والإجابة الغلط مش بتاخد حاجة.',
    'اللي معاه أعلى مجموع نقاط في الآخر بيكسب.',
  ],
  'charades': <String>[
    'اللاعب بيوصف الكلمة لزمايله من غير ما ينطق الكلمة نفسها.',
    'الفريق بيحاول يخمّن في أسرع وقت قبل ما الوقت يخلص.',
    'كل كلمة صح بتاخد نقطة، وأعلى فريق نقاط بيكسب.',
  ],
  'pictionary': <String>[
    'اللاعب بيرسم الكلمة على الشاشة من غير حروف أو كلام.',
    'الفريق بيخمّن، والرسمة كل ما تكون أوضح النقطة بتيجي أسرع.',
    'أعلى فريق نقاط في الآخر بيكسب.',
  ],
  'heads_up': <String>[
    'الموبايل بيتحط على الجبهة والكلمة بتظهر للباقي.',
    'الباقي بيوصفوا الكلمة من غير ما ينطقوها، وانت بتخمّن.',
    'الميل لفوق أو لتحت بيعدّي الكلمة، والوقت محسوب.',
  ],
  'just_one': <String>[
    'كل لاعب بيكتب تلميح واحد للكلمة السرية من غير ما يكرر تلميح حد.',
    'التلميحات اللي بتتشابه بتتشال، والباقي بس اللي بيوصل للخمّن.',
    'الفريق بيكسب لما يخمّن الكلمة من التلميحات المتفق عليها.',
  ],
  'domino': <String>[
    'كل لاعب بيبدأ بست كروت، والباقي بيتبني بيه.',
    'بتلعب كارت طرفه مطابق لطرف الكارت الموجود على الطاولة.',
    'اللي يخلص كروته الأول بيكسب الجولة.',
  ],
  'ludo': <String>[
    'كل لاعب عنده ٤ قطع في البيت.',
    'الزهر بيرمي وبيحرك القطعة، ولازم ٦ عشان القطعة تطلع.',
    'اللي يوصل قطعه كلها للنهاية الأول بيكسب.',
  ],
};
