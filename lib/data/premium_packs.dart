/// الباكات اللي بتتفتح مع الفتحة الواحدة.
///
/// دي باكات المواضيع اللي نزلت في آخر تحديثين (batch5 وbatch6): محتوى زيادة
/// مش أساسي، عشان اللي بيلعب ببلاش يلاقي اللعبة كاملة، واللي بيدفع يلاقي
/// محتوى أكتر مش لعبة تانية.
const Set<String> kPremiumPackIds = <String>{
  'heads_up_bath',
  'fake_artist_sea',
  'codenames_fruit',
  'just_one_veg',
  'five_seconds_occasions',
  'most_likely_trips',
  'taboo_car',
  'psych_general',
  'pair_quiz_prefs',
  'wavelength_work',
  'who_cartoon',
  'truth_egypt',
  'pair_money',
  'just_one_sea',
};

bool isPremiumPack(String id) => kPremiumPackIds.contains(id);
