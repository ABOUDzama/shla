/// Generated game covers, one per game that had none.
///
/// Written by tool/game_cover_import.py; merged over kGameArt by
/// kGameArtAll so every screen picks it up without edits.
///
/// File names are ASCII on purpose: an Arabic file name gets percent-encoded
/// in the APK asset table while Image.asset looks up the raw path, so the
/// cover silently falls back to the icon on device.
const Map<String, String> kGameArtGenerated = <String, String>{
  'حجر ورقة مقص': 'assets/covers/rock_paper_scissors.webp',
  'خمّن الرقم': 'assets/covers/guess_number.webp',
  'حساب سريع': 'assets/covers/quick_math.webp',
  'صح ولا غلط': 'assets/covers/true_or_false.webp',
  'ترتيب الأرقام': 'assets/covers/number_order.webp',
  'الكلمة الناقصة': 'assets/covers/missing_word.webp',
};
