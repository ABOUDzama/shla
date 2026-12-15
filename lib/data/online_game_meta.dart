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
  'five_seconds': OnlineGameMeta('تحدي الـ ٥ ثواني', '⏱️'),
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
