import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ثيمات التطبيق: ألوان السطح والنصوص واللمسات.
///
/// الثيم بيغيّر القشرة والأسطح بس، مش ألوان لعب اللعبة نفسها: الكروت
/// والكلام وحالات اللعب لازم تفضل مقروءة في كل ثيم، عشان كده كل ثيم
/// بيحدد ink و bg و surface بتباين محسوب، والكروت الملونة بتفضل زي ما هي.

/// شكل الكارت في الثيم — مش لون بس: الحواف والحدود والظل بيتغيروا معاه.
enum ShlaCardStyle { soft, sharp, ticket, pill, polaroid, inset, funky }

/// جزيئات الغلاف: كل ثيم ليه حركة مختلفة فوق غلاف اللعبة.
/// شكل الزرار بيتبع الثيم. كل ثيم بيختار شكله، فزرار الحلوى مش نفس شكل
/// زرار البامبو: مش لون بس، الحواف والحدود والظل بيتغيروا مع الثيم.
enum ShlaButtonStyle { soft, sharp, pill, ticket, block, outline, funky }

enum ShlaFx { none, sparkle, bubbles, snow, embers, petals, stars, rain, confetti, neon, dust, leaves, sand, pop }

class ShlaPalette {
  final Color bg;
  final Color bg2;
  final Color ink;
  final Color border;
  final Color surface;
  final Color heroA;
  final Color heroB;
  final Color accent;

  /// لون النص فوق الكروت الملونة: في الثيمات الغامقة لازم يبقى غامق،
  /// وإلا الكلام الأبيض على باستيل بيضيع.
  final Color onTile;
  final Color mintDark;
  final Color playerRed;
  final Color playerBlue;
  final Color mafia;
  final Color doctor;
  final Color detective;
  final Color villager;
  final Color night;
  final Color day;
  final List<Color> tilePastels;
  final bool isDark;

  /// شكل الكارت الافتراضي للثيم، والجزيئات اللي بتتحرك فوق أغلفة الألعاب.
  final ShlaCardStyle cardStyle;
  final ShlaFx fx;

  /// شكل الزراير بتاع الثيم (شكل + تعبئة، مش لون بس).
  final ShlaButtonStyle buttonStyle;

  const ShlaPalette({
    required this.bg,
    required this.bg2,
    required this.ink,
    required this.border,
    required this.surface,
    required this.heroA,
    required this.heroB,
    required this.accent,
    required this.onTile,
    required this.mintDark,
    required this.playerRed,
    required this.playerBlue,
    required this.mafia,
    required this.doctor,
    required this.detective,
    required this.villager,
    required this.night,
    required this.day,
    required this.tilePastels,
    required this.isDark,
    this.cardStyle = ShlaCardStyle.soft,
    this.fx = ShlaFx.none,
    this.buttonStyle = ShlaButtonStyle.soft,
  });
}

class ShlaTheme {
  final String id;
  final String name;
  final String tag;
  final String rarity;
  final ShlaPalette p;

  const ShlaTheme(this.id, this.name, this.tag, this.rarity, this.p);
}

const ShlaTheme kThemeCream = ShlaTheme('cream', 'فاتح', 'الأساسي', 'مجاني', ShlaPalette(
  bg: Color(0xFFFFF6E9),
  bg2: Color(0xFFFFEED8),
  ink: Color(0xFF2B2140),
  border: Color(0xFFEFE3D0),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFF3B2B63),
  heroB: Color(0xFF241C3A),
  accent: Color(0xFFFFC233),
  onTile: Color(0xFF2B2140),
  mintDark: Color(0xFF17795A),
  playerRed: Color(0xFFC63730),
  playerBlue: Color(0xFF2B5CD6),
  mafia: Color(0xFFFF5A5A),
  doctor: Color(0xFF35C99E),
  detective: Color(0xFF4D8DFF),
  villager: Color(0xFF9B7EDE),
  night: Color(0xFF3B3561),
  day: Color(0xFFFFB84D),
  tilePastels: [
    Color(0xFF9B7EDE), Color(0xFF4D8DFF), Color(0xFF35C99E),
    Color(0xFFFF8A5C), Color(0xFFFFC233), Color(0xFFFF6FA5),
  ],
  isDark: false,
  buttonStyle: ShlaButtonStyle.soft,
));

/// ثيم «هادي»: دافي ومريح، ألوان ترابية مهوّدة، وكروت بإطار أبيض
/// (بولارويد) — يعني الثيم بيغيّر شكل الغلاف نفسه مش لونه بس.
const ShlaTheme kThemeCalm = ShlaTheme('calm', 'هادي', 'دفء وهدوء', 'مجاني', ShlaPalette(
  bg: Color(0xFFF1E6D2),
  bg2: Color(0xFFE4D6BC),
  ink: Color(0xFF332F28),
  border: Color(0xFFCDBB9B),
  surface: Color(0xFFFFFBF2),
  heroA: Color(0xFF6B6151),
  heroB: Color(0xFF40392E),
  accent: Color(0xFF9C7B3F),
  onTile: Color(0xFF33302B),
  mintDark: Color(0xFF4F6B57),
  playerRed: Color(0xFFA9574F),
  playerBlue: Color(0xFF54708C),
  mafia: Color(0xFFC98B84),
  doctor: Color(0xFF8FA98F),
  detective: Color(0xFF8CA3B8),
  villager: Color(0xFFA79BB0),
  night: Color(0xFF4A4750),
  day: Color(0xFFD9B978),
  tilePastels: [
    Color(0xFFA8B79B), Color(0xFFC9A28F), Color(0xFF9FB3C8),
    Color(0xFFD8C9A8), Color(0xFFB9A7B5), Color(0xFFB0AE8C),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.sharp,
  buttonStyle: ShlaButtonStyle.soft,
));

const ShlaTheme kThemeNight = ShlaTheme('night', 'ليلي', 'هدوء بعد نص الليل', 'نادر', ShlaPalette(
  bg: Color(0xFF15122A),
  bg2: Color(0xFF1E1938),
  ink: Color(0xFFF4EEFF),
  border: Color(0xFF342C56),
  surface: Color(0xFF221C3D),
  heroA: Color(0xFF3B2B63),
  heroB: Color(0xFF120F22),
  accent: Color(0xFF9B7EDE),
  onTile: Color(0xFF171129),
  mintDark: Color(0xFF5BE8B0),
  playerRed: Color(0xFFFF9A9A),
  playerBlue: Color(0xFF9DBBFF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFF3B3561),
  day: Color(0xFFFFC061),
  tilePastels: [
    Color(0xFF9B7EDE), Color(0xFF4D8DFF), Color(0xFF35C99E),
    Color(0xFFFF8A5C), Color(0xFFFFC233), Color(0xFFFF6FA5),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.outline,
));

const ShlaTheme kThemeNeon = ShlaTheme('neon', 'نيون', 'أضواء المدينة', 'أسطوري', ShlaPalette(
  bg: Color(0xFF080B16),
  bg2: Color(0xFF111629),
  ink: Color(0xFFE9FBFF),
  border: Color(0xFF1D2740),
  surface: Color(0xFF111A2C),
  heroA: Color(0xFF12203A),
  heroB: Color(0xFF06090F),
  accent: Color(0xFF00E5FF),
  onTile: Color(0xFF070B16),
  mintDark: Color(0xFF3DF2C0),
  playerRed: Color(0xFFFF8FB0),
  playerBlue: Color(0xFF7FE7FF),
  mafia: Color(0xFFFF3DA6),
  doctor: Color(0xFF00E5C0),
  detective: Color(0xFF00B3FF),
  villager: Color(0xFF9B7EDE),
  night: Color(0xFF1B2A4A),
  day: Color(0xFFFFD166),
  tilePastels: [
    Color(0xFF7B5CFF), Color(0xFF00B3FF), Color(0xFF00E5C0),
    Color(0xFFFF6FA5), Color(0xFFFFD166), Color(0xFFFF3DA6),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.outline,
));

const ShlaTheme kThemeDesert = ShlaTheme('desert', 'صحراء', 'شمس ورمال', 'نادر', ShlaPalette(
  bg: Color(0xFFF7E7C8),
  bg2: Color(0xFFEFD8AE),
  ink: Color(0xFF4A3117),
  border: Color(0xFFE0C79A),
  surface: Color(0xFFFFF9EE),
  heroA: Color(0xFF8A5A2B),
  heroB: Color(0xFF5A3617),
  accent: Color(0xFFE07A2B),
  onTile: Color(0xFF3A2410),
  mintDark: Color(0xFF2F7A4F),
  playerRed: Color(0xFFA83A22),
  playerBlue: Color(0xFF1F5C8B),
  mafia: Color(0xFFD9583B),
  doctor: Color(0xFF4E9E6A),
  detective: Color(0xFF3C7FB5),
  villager: Color(0xFF9A6B3F),
  night: Color(0xFF5A3617),
  day: Color(0xFFE9A23B),
  tilePastels: [
    Color(0xFFC98B4B), Color(0xFF6FA8C7), Color(0xFF6FBF8B),
    Color(0xFFD97B4A), Color(0xFFE9B949), Color(0xFFC77FA0),
  ],
  isDark: false,
  buttonStyle: ShlaButtonStyle.ticket,
));

const ShlaTheme kThemeSea = ShlaTheme('sea', 'بحر', 'مياه عميقة', 'نادر', ShlaPalette(
  bg: Color(0xFFE7F4F7),
  bg2: Color(0xFFD3EAEF),
  ink: Color(0xFF0E3040),
  border: Color(0xFFBFDDE3),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFF12556B),
  heroB: Color(0xFF082C3A),
  accent: Color(0xFF00A6C0),
  onTile: Color(0xFF0A2A34),
  mintDark: Color(0xFF0E7C6B),
  playerRed: Color(0xFFB03A45),
  playerBlue: Color(0xFF1D5FA8),
  mafia: Color(0xFFE06070),
  doctor: Color(0xFF2FBFA8),
  detective: Color(0xFF3D8FD6),
  villager: Color(0xFF5F8FA8),
  night: Color(0xFF0F3D4C),
  day: Color(0xFFF2B24A),
  tilePastels: [
    Color(0xFF4FB3C9), Color(0xFF4D8DFF), Color(0xFF35C99E),
    Color(0xFFFF9A6C), Color(0xFFFFC233), Color(0xFF7FD1E0),
  ],
  isDark: false,
  buttonStyle: ShlaButtonStyle.pill,
));

const ShlaTheme kThemeRoyal = ShlaTheme('royal', 'ذهبي', 'قصر وذهب', 'أسطوري', ShlaPalette(
  bg: Color(0xFF211A33),
  bg2: Color(0xFF2C2247),
  ink: Color(0xFFFFF3D6),
  border: Color(0xFF463563),
  surface: Color(0xFF2B2246),
  heroA: Color(0xFF4A2F6E),
  heroB: Color(0xFF1A1428),
  accent: Color(0xFFFFC233),
  onTile: Color(0xFF1F1830),
  mintDark: Color(0xFF6FE8B8),
  playerRed: Color(0xFFFFA08A),
  playerBlue: Color(0xFFA9C4FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF7FA8FF),
  villager: Color(0xFFC9A8FF),
  night: Color(0xFF2B2140),
  day: Color(0xFFFFC94D),
  tilePastels: [
    Color(0xFF9B7EDE), Color(0xFF4D8DFF), Color(0xFF35C99E),
    Color(0xFFFF8A5C), Color(0xFFFFC233), Color(0xFFFF6FA5),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.sharp,
));


const ShlaTheme kThemeOcean = ShlaTheme('ocean', 'تحت الماء', 'قاع البحر', 'أسطوري', ShlaPalette(
  bg: Color(0xFF04212F),
  bg2: Color(0xFF0A3446),
  ink: Color(0xFFE6FBFF),
  border: Color(0xFF14506A),
  surface: Color(0xFF0D3A4E),
  heroA: Color(0xFF0C4A63),
  heroB: Color(0xFF031620),
  accent: Color(0xFF35E0D0),
  onTile: Color(0xFF04202E),
  mintDark: Color(0xFF4FF0D4),
  playerRed: Color(0xFFFF9AA8),
  playerBlue: Color(0xFF8FD4FF),
  mafia: Color(0xFFFF6B8A),
  doctor: Color(0xFF35E0C0),
  detective: Color(0xFF4FB8FF),
  villager: Color(0xFF6FD6C8),
  night: Color(0xFF08303F),
  day: Color(0xFFFFD166),
  tilePastels: [
    Color(0xFF3FB8C9), Color(0xFF4D8DFF), Color(0xFF35C99E),
    Color(0xFFFF9A6C), Color(0xFFFFC233), Color(0xFF6FD6C8),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.pill,
));

const ShlaTheme kThemeSpace = ShlaTheme('space', 'في الفضاء', 'مدار بعيد', 'أسطوري', ShlaPalette(
  bg: Color(0xFF05040E),
  bg2: Color(0xFF0D0A1F),
  ink: Color(0xFFF2ECFF),
  border: Color(0xFF241E45),
  surface: Color(0xFF12102A),
  heroA: Color(0xFF2A1F55),
  heroB: Color(0xFF07050F),
  accent: Color(0xFFC9A7FF),
  onTile: Color(0xFF08061A),
  mintDark: Color(0xFF6FF0D0),
  playerRed: Color(0xFFFF9AB4),
  playerBlue: Color(0xFFA9C4FF),
  mafia: Color(0xFFFF6B8A),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF7FA8FF),
  villager: Color(0xFFC9A8FF),
  night: Color(0xFF120F2A),
  day: Color(0xFFFFD166),
  tilePastels: [
    Color(0xFF9B7EDE), Color(0xFF6AA0FF), Color(0xFF4FDDB0),
    Color(0xFFFF8A5C), Color(0xFFFFD166), Color(0xFFFF6FA5),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.outline,
));

const ShlaTheme kThemeTemple = ShlaTheme('temple', 'معبد قديم', 'حجر ونقش', 'نادر', ShlaPalette(
  bg: Color(0xFFE9D9BA),
  bg2: Color(0xFFD8C199),
  ink: Color(0xFF3A2A16),
  border: Color(0xFFBFA275),
  surface: Color(0xFFF5E9D0),
  heroA: Color(0xFF8A6431),
  heroB: Color(0xFF4A3418),
  accent: Color(0xFFC8842B),
  onTile: Color(0xFF3A2A16),
  mintDark: Color(0xFF2F6B4A),
  playerRed: Color(0xFF9E3A22),
  playerBlue: Color(0xFF1F5A86),
  mafia: Color(0xFFC8553B),
  doctor: Color(0xFF4E9E6A),
  detective: Color(0xFF3C7FB5),
  villager: Color(0xFF8A6A3F),
  night: Color(0xFF4A3418),
  day: Color(0xFFE0A23B),
  tilePastels: [
    Color(0xFFC98B4B), Color(0xFF6FA8C7), Color(0xFF6FBF8B),
    Color(0xFFD97B4A), Color(0xFFE9B949), Color(0xFFC77FA0),
  ],
  isDark: false,
  buttonStyle: ShlaButtonStyle.sharp,
));

const ShlaTheme kThemeLava = ShlaTheme('lava', 'بركان', 'نار وحمم', 'أسطوري', ShlaPalette(
  bg: Color(0xFF170B0A),
  bg2: Color(0xFF2B1310),
  ink: Color(0xFFFFEDE3),
  border: Color(0xFF4A241C),
  surface: Color(0xFF291512),
  heroA: Color(0xFF6B1F12),
  heroB: Color(0xFF1A0908),
  accent: Color(0xFFFF7A2F),
  onTile: Color(0xFF1A0B08),
  mintDark: Color(0xFF7FE8B0),
  playerRed: Color(0xFFFFA08A),
  playerBlue: Color(0xFFA9C4FF),
  mafia: Color(0xFFFF5A3D),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF7FA8FF),
  villager: Color(0xFFFFB37A),
  night: Color(0xFF2B1210),
  day: Color(0xFFFFC24D),
  tilePastels: [
    Color(0xFFFF8A5C), Color(0xFFFFC233), Color(0xFFFF6FA5),
    Color(0xFFD97B4A), Color(0xFFFFD166), Color(0xFFC77FA0),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.sharp,
));

const ShlaTheme kThemePixel = ShlaTheme('pixel', 'بكسل', 'لعبة قديمة', 'نادر', ShlaPalette(
  bg: Color(0xFF101830),
  bg2: Color(0xFF1B2547),
  ink: Color(0xFFF7F7FF),
  border: Color(0xFF2E3C68),
  surface: Color(0xFF1E2A4E),
  heroA: Color(0xFF2B3E7A),
  heroB: Color(0xFF0C1226),
  accent: Color(0xFFFFD93D),
  onTile: Color(0xFF0A1024),
  mintDark: Color(0xFF5BE8B0),
  playerRed: Color(0xFFFF9AA8),
  playerBlue: Color(0xFF8FB4FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFF1B2547),
  day: Color(0xFFFFD93D),
  tilePastels: [
    Color(0xFF9B7EDE), Color(0xFF4D8DFF), Color(0xFF35C99E),
    Color(0xFFFF8A5C), Color(0xFFFFC233), Color(0xFFFF6FA5),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.block,
));

const ShlaTheme kThemeCity = ShlaTheme('city', 'مدينة ٢٠٩٠', 'أنوار وبرج', 'نادر', ShlaPalette(
  bg: Color(0xFF0A0F1E),
  bg2: Color(0xFF131B33),
  ink: Color(0xFFEAF2FF),
  border: Color(0xFF26314F),
  surface: Color(0xFF152039),
  heroA: Color(0xFF1E3A6B),
  heroB: Color(0xFF070B16),
  accent: Color(0xFF4FD1FF),
  onTile: Color(0xFF080D1A),
  mintDark: Color(0xFF5BE8B0),
  playerRed: Color(0xFFFF9AA8),
  playerBlue: Color(0xFF8FB4FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFF9B7EDE),
  night: Color(0xFF131B33),
  day: Color(0xFFFFC24D),
  tilePastels: [
    Color(0xFF4FD1FF), Color(0xFF4D8DFF), Color(0xFF35C99E),
    Color(0xFFFF8A5C), Color(0xFFFFC233), Color(0xFF9B7EDE),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.outline,
));

const ShlaTheme kThemeRain = ShlaTheme('rain', 'مطر ورعد', 'ليل بيغزر', 'نادر', ShlaPalette(
  bg: Color(0xFF0E1720),
  bg2: Color(0xFF1B2A38),
  ink: Color(0xFFE9F3FB),
  border: Color(0xFF2C3E4E),
  surface: Color(0xFF17242F),
  heroA: Color(0xFF25415A),
  heroB: Color(0xFF0A1119),
  accent: Color(0xFF6FB3E0),
  onTile: Color(0xFF0A131A),
  mintDark: Color(0xFF57D9A8),
  playerRed: Color(0xFFFF9AA8),
  playerBlue: Color(0xFF8FB4FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFF101B26),
  day: Color(0xFFFFE07A),
  tilePastels: [
    Color(0xFF7FB2E5), Color(0xFF6FD3C6), Color(0xFF9BB8F0),
    Color(0xFFFFA97A), Color(0xFFFFD46B), Color(0xFFFF93B8),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.soft,
));

const ShlaTheme kThemeSnow = ShlaTheme('snow', 'تلج', 'صقيع وبياض', 'نادر', ShlaPalette(
  bg: Color(0xFFE3F0FA),
  bg2: Color(0xFFC7DEF0),
  ink: Color(0xFF15283C),
  border: Color(0xFFBBD6E9),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFF9CCBEA),
  heroB: Color(0xFFEFF8FF),
  accent: Color(0xFF3E86B8),
  onTile: Color(0xFF0F2030),
  mintDark: Color(0xFF1F8A66),
  playerRed: Color(0xFFB33A4B),
  playerBlue: Color(0xFF2F5FB0),
  mafia: Color(0xFFE05A6B),
  doctor: Color(0xFF35B98F),
  detective: Color(0xFF5A8FE0),
  villager: Color(0xFF8E7BD6),
  night: Color(0xFFDCEBF7),
  day: Color(0xFFF2C33D),
  tilePastels: [
    Color(0xFFB7DCF2), Color(0xFFA8D8E8), Color(0xFFC6E3D6),
    Color(0xFFF7CBA6), Color(0xFFF5DE9B), Color(0xFFEBC0D8),
  ],
  isDark: false,
  buttonStyle: ShlaButtonStyle.sharp,
));

const ShlaTheme kThemeJungle = ShlaTheme('jungle', 'غابة', 'ضوء بين الشجر', 'نادر', ShlaPalette(
  bg: Color(0xFF0B1F16),
  bg2: Color(0xFF143124),
  ink: Color(0xFFE8F7EC),
  border: Color(0xFF26503A),
  surface: Color(0xFF123024),
  heroA: Color(0xFF1E5334),
  heroB: Color(0xFF081510),
  accent: Color(0xFF7FD98A),
  onTile: Color(0xFF07130D),
  mintDark: Color(0xFF5BE8A8),
  playerRed: Color(0xFFFF9AA8),
  playerBlue: Color(0xFF8FB4FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFF0C2318),
  day: Color(0xFFF2E27A),
  tilePastels: [
    Color(0xFF8FD97F), Color(0xFF6FD3B8), Color(0xFFB9E07A),
    Color(0xFFFFA97A), Color(0xFFFFD46B), Color(0xFF9BD1E8),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.pill,
));

const ShlaTheme kThemeLibrary = ShlaTheme('library', 'مكتبة قديمة', 'ورق وجلد', 'نادر', ShlaPalette(
  bg: Color(0xFF211610),
  bg2: Color(0xFF33221A),
  ink: Color(0xFFF4E5D3),
  border: Color(0xFF4C3526),
  surface: Color(0xFF2B1D15),
  heroA: Color(0xFF5A3B24),
  heroB: Color(0xFF150E09),
  accent: Color(0xFFC89B5A),
  onTile: Color(0xFF1A100A),
  mintDark: Color(0xFF63C79A),
  playerRed: Color(0xFFFFA0A8),
  playerBlue: Color(0xFF9CB6F0),
  mafia: Color(0xFFE8675F),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF7FA6E8),
  villager: Color(0xFFBFA3D6),
  night: Color(0xFF241811),
  day: Color(0xFFE8C070),
  tilePastels: [
    Color(0xFFD9B382), Color(0xFFC9A0A8), Color(0xFFA8C0A0),
    Color(0xFFE0A86A), Color(0xFFE5C878), Color(0xFFB3A8D6),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.ticket,
));

const ShlaTheme kThemeMarket = ShlaTheme('market', 'سوق مصري', 'فوانيس وخيام', 'نادر', ShlaPalette(
  bg: Color(0xFF2A1408),
  bg2: Color(0xFF3E1F0C),
  ink: Color(0xFFFDEFDD),
  border: Color(0xFF5C3413),
  surface: Color(0xFF341A0B),
  heroA: Color(0xFF7A3F12),
  heroB: Color(0xFF1B0C04),
  accent: Color(0xFFFFB14E),
  onTile: Color(0xFF1C0D04),
  mintDark: Color(0xFF6FD8A8),
  playerRed: Color(0xFFFFA79A),
  playerBlue: Color(0xFF9FB6F0),
  mafia: Color(0xFFF0624B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF7FA6E8),
  villager: Color(0xFFC6A3E0),
  night: Color(0xFF2C170A),
  day: Color(0xFFFFC65C),
  tilePastels: [
    Color(0xFFF0A05A), Color(0xFFE8C067), Color(0xFFD98A6A),
    Color(0xFFB7D07A), Color(0xFFEFA8B8), Color(0xFF8FC8D8),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.ticket,
));

const ShlaTheme kThemeBrass = ShlaTheme('brass', 'نحاس وتروس', 'ماكينة شغالة', 'نادر', ShlaPalette(
  bg: Color(0xFF191410),
  bg2: Color(0xFF2A2118),
  ink: Color(0xFFF1E7D7),
  border: Color(0xFF4B3B27),
  surface: Color(0xFF241C14),
  heroA: Color(0xFF5C4423),
  heroB: Color(0xFF120E0A),
  accent: Color(0xFFD9A441),
  onTile: Color(0xFF14100A),
  mintDark: Color(0xFF63C79A),
  playerRed: Color(0xFFFFA79A),
  playerBlue: Color(0xFF9FB6F0),
  mafia: Color(0xFFE8675F),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF7FA6E8),
  villager: Color(0xFFC6A3E0),
  night: Color(0xFF1E1811),
  day: Color(0xFFE8C070),
  tilePastels: [
    Color(0xFFD9A441), Color(0xFFC9A86A), Color(0xFFA8BFA0),
    Color(0xFFE0A86A), Color(0xFFE5C878), Color(0xFFA8A8C6),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.block,
));

const ShlaTheme kThemeCafe = ShlaTheme('cafe', 'مقهى قاهري', 'مشربية ولمبة', 'نادر', ShlaPalette(
  bg: Color(0xFF241A12),
  bg2: Color(0xFF352619),
  ink: Color(0xFFF7EAD9),
  border: Color(0xFF4C3625),
  surface: Color(0xFF2C2016),
  heroA: Color(0xFF6B4526),
  heroB: Color(0xFF170F09),
  accent: Color(0xFFC98A4B),
  onTile: Color(0xFF1A1109),
  mintDark: Color(0xFF63C79A),
  playerRed: Color(0xFFFFA79A),
  playerBlue: Color(0xFF9FB6F0),
  mafia: Color(0xFFE8675F),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF7FA6E8),
  villager: Color(0xFFC6A3E0),
  night: Color(0xFF241811),
  day: Color(0xFFE8C070),
  tilePastels: [
    Color(0xFFD9A86A), Color(0xFFC9A0A8), Color(0xFFA8C0A0),
    Color(0xFFE0A86A), Color(0xFFE5C878), Color(0xFFB3A8D6),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.soft,
));

const ShlaTheme kThemeStadium = ShlaTheme('stadium', 'ملعب كورة', 'نور كشافات', 'نادر', ShlaPalette(
  bg: Color(0xFF0B1A11),
  bg2: Color(0xFF132A1C),
  ink: Color(0xFFEBF8EF),
  border: Color(0xFF24462F),
  surface: Color(0xFF102018),
  heroA: Color(0xFF1E5C34),
  heroB: Color(0xFF070F0A),
  accent: Color(0xFF6FE08A),
  onTile: Color(0xFF07130C),
  mintDark: Color(0xFF5BE8A8),
  playerRed: Color(0xFFFF9AA8),
  playerBlue: Color(0xFF8FB4FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFF0C2116),
  day: Color(0xFFF2E27A),
  tilePastels: [
    Color(0xFF8FD97F), Color(0xFF6FD3B8), Color(0xFFB9E07A),
    Color(0xFFFFA97A), Color(0xFFFFD46B), Color(0xFF9BD1E8),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.block,
));

const ShlaTheme kThemeClassroom = ShlaTheme('classroom', 'فصل وسبورة', 'طباشير وورق', 'نادر', ShlaPalette(
  bg: Color(0xFFF4F0E5),
  bg2: Color(0xFFE8E1D1),
  ink: Color(0xFF1E2A24),
  border: Color(0xFFCFC7B4),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFFBBD3C0),
  heroB: Color(0xFFFBF9F2),
  accent: Color(0xFF3C7A5A),
  onTile: Color(0xFF12201A),
  mintDark: Color(0xFF1F8A66),
  playerRed: Color(0xFFB33A4B),
  playerBlue: Color(0xFF2F5FB0),
  mafia: Color(0xFFE05A6B),
  doctor: Color(0xFF35B98F),
  detective: Color(0xFF5A8FE0),
  villager: Color(0xFF8E7BD6),
  night: Color(0xFFDDE7DD),
  day: Color(0xFFF2C33D),
  tilePastels: [
    Color(0xFFBFD9C4), Color(0xFFC7D6E6), Color(0xFFE3D6B4),
    Color(0xFFF7CBA6), Color(0xFFF5DE9B), Color(0xFFEBC0D8),
  ],
  isDark: false,
  buttonStyle: ShlaButtonStyle.soft,
));

const ShlaTheme kThemeBeach = ShlaTheme('beach', 'شاطئ', 'رمل وشمس', 'نادر', ShlaPalette(
  bg: Color(0xFFFDF4E2),
  bg2: Color(0xFFF7E4C6),
  ink: Color(0xFF14344A),
  border: Color(0xFFE3D2B4),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFF8ED3E8),
  heroB: Color(0xFFFFF8EC),
  accent: Color(0xFF2E8FB8),
  onTile: Color(0xFF0D2B3C),
  mintDark: Color(0xFF1F8A66),
  playerRed: Color(0xFFB33A4B),
  playerBlue: Color(0xFF2F5FB0),
  mafia: Color(0xFFE05A6B),
  doctor: Color(0xFF35B98F),
  detective: Color(0xFF5A8FE0),
  villager: Color(0xFF8E7BD6),
  night: Color(0xFFE7F1F5),
  day: Color(0xFFF2B93D),
  tilePastels: [
    Color(0xFFF7D9A0), Color(0xFF9FD8E8), Color(0xFFBFE3C4),
    Color(0xFFF7CBA6), Color(0xFFF5DE9B), Color(0xFFEBC0D8),
  ],
  isDark: false,
  buttonStyle: ShlaButtonStyle.pill,
));

const ShlaTheme kThemeFarm = ShlaTheme('farm', 'مزرعة', 'خطوط وزرع', 'نادر', ShlaPalette(
  bg: Color(0xFFF0F7E4),
  bg2: Color(0xFFDFEDCB),
  ink: Color(0xFF22331C),
  border: Color(0xFFC9DCB2),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFFC2DFA2),
  heroB: Color(0xFFF9FDF2),
  accent: Color(0xFF4E8B3A),
  onTile: Color(0xFF14200F),
  mintDark: Color(0xFF1F8A66),
  playerRed: Color(0xFFB33A4B),
  playerBlue: Color(0xFF2F5FB0),
  mafia: Color(0xFFE05A6B),
  doctor: Color(0xFF35B98F),
  detective: Color(0xFF5A8FE0),
  villager: Color(0xFF8E7BD6),
  night: Color(0xFFDCE8CE),
  day: Color(0xFFF2C33D),
  tilePastels: [
    Color(0xFFCFE3A8), Color(0xFFA8D8B0), Color(0xFFE8DFA0),
    Color(0xFFF7CBA6), Color(0xFFF5DE9B), Color(0xFFEBC0D8),
  ],
  isDark: false,
  buttonStyle: ShlaButtonStyle.ticket,
));

const ShlaTheme kThemeAmusement = ShlaTheme('amusement', 'ملاهي', 'عجلة وأعلام', 'نادر', ShlaPalette(
  bg: Color(0xFF1A1030),
  bg2: Color(0xFF2A1848),
  ink: Color(0xFFF5ECFF),
  border: Color(0xFF3F2B64),
  surface: Color(0xFF241540),
  heroA: Color(0xFF5B2E8E),
  heroB: Color(0xFF120A22),
  accent: Color(0xFFFF7BC0),
  onTile: Color(0xFF140A26),
  mintDark: Color(0xFF5BE8B0),
  playerRed: Color(0xFFFF9AA8),
  playerBlue: Color(0xFF8FB4FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFF1E1236),
  day: Color(0xFFFFD93D),
  tilePastels: [
    Color(0xFFFF9AD0), Color(0xFF9BB8F0), Color(0xFF8FD9C0),
    Color(0xFFFFB27A), Color(0xFFFFE07A), Color(0xFFC3A6F0),
  ],
  isDark: true,
  buttonStyle: ShlaButtonStyle.block,
));


const ShlaTheme kThemeCandy = ShlaTheme('candy', 'حلوى', 'سكر وملونات', 'نادر', ShlaPalette(
  bg: Color(0xFFFFF1F6),
  bg2: Color(0xFFFFE0EC),
  ink: Color(0xFF3B1B2A),
  border: Color(0xFFF3C9DC),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFFFF9EC7),
  heroB: Color(0xFFB98FE8),
  accent: Color(0xFFE8467C),
  onTile: Color(0xFF3B1B2A),
  mintDark: Color(0xFF4FC79A),
  playerRed: Color(0xFFFF7A6A),
  playerBlue: Color(0xFF6AA0FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFFFFE0EC),
  day: Color(0xFFE8467C),
  tilePastels: [
    Color(0xFFFF9EC7), Color(0xFF9BE7D6), Color(0xFFFFE08A), Color(0xFFB7A6F5), Color(0xFFFFB08A), Color(0xFF8FD3F4),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.polaroid,
  fx: ShlaFx.confetti,
  buttonStyle: ShlaButtonStyle.pill,
));

const ShlaTheme kThemeSepia = ShlaTheme('sepia', 'صور قديمة', 'فوتوغراف قديم', 'نادر', ShlaPalette(
  bg: Color(0xFFF5EEDF),
  bg2: Color(0xFFEADFC8),
  ink: Color(0xFF3E3226),
  border: Color(0xFFD6C6A8),
  surface: Color(0xFFFFFBF0),
  heroA: Color(0xFFB08A5A),
  heroB: Color(0xFF7A5C3A),
  accent: Color(0xFF9C6B3F),
  onTile: Color(0xFF3E3226),
  mintDark: Color(0xFF4FC79A),
  playerRed: Color(0xFFFF7A6A),
  playerBlue: Color(0xFF6AA0FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFFEADFC8),
  day: Color(0xFF9C6B3F),
  tilePastels: [
    Color(0xFFC8A97E), Color(0xFFAFC2A0), Color(0xFFD6A8A0), Color(0xFFB8B0D0), Color(0xFFE0C08A), Color(0xFFA0B8C0),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.polaroid,
  fx: ShlaFx.dust,
  buttonStyle: ShlaButtonStyle.ticket,
));

const ShlaTheme kThemeArctic = ShlaTheme('arctic', 'قطب', 'تلج وأزرق', 'نادر', ShlaPalette(
  bg: Color(0xFFF2F9FF),
  bg2: Color(0xFFE1F0FF),
  ink: Color(0xFF12314A),
  border: Color(0xFFC6DFF2),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFF9FD0F0),
  heroB: Color(0xFF5A9FD0),
  accent: Color(0xFF2E7EC0),
  onTile: Color(0xFF12314A),
  mintDark: Color(0xFF4FC79A),
  playerRed: Color(0xFFFF7A6A),
  playerBlue: Color(0xFF6AA0FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFFE1F0FF),
  day: Color(0xFF2E7EC0),
  tilePastels: [
    Color(0xFFAFD8F2), Color(0xFFC7E8FF), Color(0xFF9FD0F0), Color(0xFFD9F0FF), Color(0xFF8FC0E8), Color(0xFFB0E0F0),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.sharp,
  fx: ShlaFx.snow,
  buttonStyle: ShlaButtonStyle.sharp,
));

const ShlaTheme kThemeDune = ShlaTheme('dune', 'كثبان', 'رمل وغروب', 'نادر', ShlaPalette(
  bg: Color(0xFFFBF2E2),
  bg2: Color(0xFFF3E3C8),
  ink: Color(0xFF3A2A18),
  border: Color(0xFFE0C9A0),
  surface: Color(0xFFFFFBF0),
  heroA: Color(0xFFD9A05A),
  heroB: Color(0xFF8A5A2A),
  accent: Color(0xFFC06A30),
  onTile: Color(0xFF3A2A18),
  mintDark: Color(0xFF4FC79A),
  playerRed: Color(0xFFFF7A6A),
  playerBlue: Color(0xFF6AA0FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFFF3E3C8),
  day: Color(0xFFC06A30),
  tilePastels: [
    Color(0xFFE8C08A), Color(0xFFD9A05A), Color(0xFFC08A6A), Color(0xFFE0D0A0), Color(0xFFD0B080), Color(0xFFC9A070),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.ticket,
  fx: ShlaFx.sand,
  buttonStyle: ShlaButtonStyle.block,
));

const ShlaTheme kThemeCyber = ShlaTheme('cyber', 'سايبر', 'نيون وليل', 'أسطوري', ShlaPalette(
  bg: Color(0xFF070B16),
  bg2: Color(0xFF0E1626),
  ink: Color(0xFFE8F7FF),
  border: Color(0xFF1E3A5A),
  surface: Color(0xFF0B1220),
  heroA: Color(0xFF00E5FF),
  heroB: Color(0xFFB000FF),
  accent: Color(0xFF00E5FF),
  onTile: Color(0xFFE8F7FF),
  mintDark: Color(0xFF4FC79A),
  playerRed: Color(0xFFFF7A6A),
  playerBlue: Color(0xFF6AA0FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFF0E1626),
  day: Color(0xFF00E5FF),
  tilePastels: [
    Color(0xFF00E5FF), Color(0xFFB000FF), Color(0xFF00FFA3), Color(0xFFFF2D95), Color(0xFFFFE600), Color(0xFF6A5BFF),
  ],
  isDark: true,
  cardStyle: ShlaCardStyle.sharp,
  fx: ShlaFx.neon,
  buttonStyle: ShlaButtonStyle.outline,
));

const ShlaTheme kThemeBamboo = ShlaTheme('bamboo', 'بامبو', 'أخضر هادي', 'نادر', ShlaPalette(
  bg: Color(0xFFF3F8EE),
  bg2: Color(0xFFE4EFD8),
  ink: Color(0xFF1E3320),
  border: Color(0xFFC8DCC0),
  surface: Color(0xFFFDFFFA),
  heroA: Color(0xFF7FB069),
  heroB: Color(0xFF3E6B48),
  accent: Color(0xFF4E8C5A),
  onTile: Color(0xFF1E3320),
  mintDark: Color(0xFF4FC79A),
  playerRed: Color(0xFFFF7A6A),
  playerBlue: Color(0xFF6AA0FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFFE4EFD8),
  day: Color(0xFF4E8C5A),
  tilePastels: [
    Color(0xFFA8D0A0), Color(0xFFC8E0B0), Color(0xFF9BC9A0), Color(0xFFD8E8C0), Color(0xFF88B890), Color(0xFFB8D8A8),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.pill,
  fx: ShlaFx.leaves,
  buttonStyle: ShlaButtonStyle.pill,
));

const ShlaTheme kThemePaper = ShlaTheme('paper', 'ورق', 'حبر على ورق', 'نادر', ShlaPalette(
  bg: Color(0xFFF7F7F5),
  bg2: Color(0xFFEFEFEC),
  ink: Color(0xFF20201E),
  border: Color(0xFFDADAD6),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFF6E6E68),
  heroB: Color(0xFF3A3A36),
  accent: Color(0xFF8A8A82),
  onTile: Color(0xFF20201E),
  mintDark: Color(0xFF4FC79A),
  playerRed: Color(0xFFFF7A6A),
  playerBlue: Color(0xFF6AA0FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFFEFEFEC),
  day: Color(0xFF8A8A82),
  tilePastels: [
    Color(0xFFE8E8E4), Color(0xFFD8D8D2), Color(0xFFC8C8C0), Color(0xFFEDEDE8), Color(0xFFDEDED8), Color(0xFFE2E2DC),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.ticket,
  fx: ShlaFx.none,
  buttonStyle: ShlaButtonStyle.soft,
));

const ShlaTheme kThemeInk = ShlaTheme('ink', 'حبر', 'أزرق عميق', 'نادر', ShlaPalette(
  bg: Color(0xFF0B1A33),
  bg2: Color(0xFF122645),
  ink: Color(0xFFEAF2FF),
  border: Color(0xFF24406B),
  surface: Color(0xFF13294A),
  heroA: Color(0xFF4A8CFF),
  heroB: Color(0xFF2A4E8A),
  accent: Color(0xFF4A8CFF),
  onTile: Color(0xFFEAF2FF),
  mintDark: Color(0xFF4FC79A),
  playerRed: Color(0xFFFF7A6A),
  playerBlue: Color(0xFF6AA0FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFF122645),
  day: Color(0xFF4A8CFF),
  tilePastels: [
    Color(0xFF2F5A9E), Color(0xFF4A8CFF), Color(0xFF3A7AD0), Color(0xFF5AA0E8), Color(0xFF2A6AC0), Color(0xFF6AA8F0),
  ],
  isDark: true,
  cardStyle: ShlaCardStyle.inset,
  fx: ShlaFx.sparkle,
  buttonStyle: ShlaButtonStyle.outline,
));

const ShlaTheme kThemeCoral = ShlaTheme('coral', 'شعب مرجانية', 'مرجان وفيروز', 'أسطوري', ShlaPalette(
  bg: Color(0xFFEFFFFD),
  bg2: Color(0xFFD8FBF6),
  ink: Color(0xFF0F3B3A),
  border: Color(0xFFB8EDE6),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFFFF8A7A),
  heroB: Color(0xFF2AB0A8),
  accent: Color(0xFFE85A4A),
  onTile: Color(0xFF0F3B3A),
  mintDark: Color(0xFF4FC79A),
  playerRed: Color(0xFFFF7A6A),
  playerBlue: Color(0xFF6AA0FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFFD8FBF6),
  day: Color(0xFFE85A4A),
  tilePastels: [
    Color(0xFFFF9A8A), Color(0xFF7FE0D8), Color(0xFFFFC08A), Color(0xFF8FD8FF), Color(0xFFFFB0C8), Color(0xFF9AE8C0),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.pill,
  fx: ShlaFx.bubbles,
  buttonStyle: ShlaButtonStyle.pill,
));

const ShlaTheme kThemeEmber = ShlaTheme('ember', 'جمر', 'نار هادية', 'أسطوري', ShlaPalette(
  bg: Color(0xFF1A0E0A),
  bg2: Color(0xFF2A150E),
  ink: Color(0xFFFFE9D8),
  border: Color(0xFF4A2418),
  surface: Color(0xFF241209),
  heroA: Color(0xFFFF7A3A),
  heroB: Color(0xFF8A3A1A),
  accent: Color(0xFFFF7A3A),
  onTile: Color(0xFFFFE9D8),
  mintDark: Color(0xFF4FC79A),
  playerRed: Color(0xFFFF7A6A),
  playerBlue: Color(0xFF6AA0FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFF2A150E),
  day: Color(0xFFFF7A3A),
  tilePastels: [
    Color(0xFFFF8A4A), Color(0xFFFFB06A), Color(0xFFD85A2A), Color(0xFFFFC88A), Color(0xFFC04A2A), Color(0xFFFF9A5A),
  ],
  isDark: true,
  cardStyle: ShlaCardStyle.sharp,
  fx: ShlaFx.embers,
  buttonStyle: ShlaButtonStyle.sharp,
));

const ShlaTheme kThemeMilkyway = ShlaTheme('milkyway', 'درب التبانة', 'نجوم بعيدة', 'أسطوري', ShlaPalette(
  bg: Color(0xFF0D0A1E),
  bg2: Color(0xFF171233),
  ink: Color(0xFFEDE9FF),
  border: Color(0xFF2A2350),
  surface: Color(0xFF141028),
  heroA: Color(0xFF8A7AFF),
  heroB: Color(0xFF3A2E6A),
  accent: Color(0xFF8A7AFF),
  onTile: Color(0xFFEDE9FF),
  mintDark: Color(0xFF4FC79A),
  playerRed: Color(0xFFFF7A6A),
  playerBlue: Color(0xFF6AA0FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFF171233),
  day: Color(0xFF8A7AFF),
  tilePastels: [
    Color(0xFF6A5ACD), Color(0xFF9A8AE8), Color(0xFF4A3A8A), Color(0xFFB0A0FF), Color(0xFF7A6AD8), Color(0xFFC0B0FF),
  ],
  isDark: true,
  cardStyle: ShlaCardStyle.soft,
  fx: ShlaFx.stars,
  buttonStyle: ShlaButtonStyle.outline,
));

const ShlaTheme kThemeMonsoon = ShlaTheme('monsoon', 'موسم الأمطار', 'سحاب ومطر', 'نادر', ShlaPalette(
  bg: Color(0xFF141A20),
  bg2: Color(0xFF1E2630),
  ink: Color(0xFFE6EEF5),
  border: Color(0xFF2E3A46),
  surface: Color(0xFF1A222B),
  heroA: Color(0xFF6AA8D8),
  heroB: Color(0xFF2E4256),
  accent: Color(0xFF6AA8D8),
  onTile: Color(0xFFE6EEF5),
  mintDark: Color(0xFF4FC79A),
  playerRed: Color(0xFFFF7A6A),
  playerBlue: Color(0xFF6AA0FF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF4FDDB0),
  detective: Color(0xFF6AA0FF),
  villager: Color(0xFFB39BEE),
  night: Color(0xFF1E2630),
  day: Color(0xFF6AA8D8),
  tilePastels: [
    Color(0xFF4A6A88), Color(0xFF6AA8D8), Color(0xFF3A5872), Color(0xFF7AB8E0), Color(0xFF54748E), Color(0xFF8AC0E8),
  ],
  isDark: true,
  cardStyle: ShlaCardStyle.inset,
  fx: ShlaFx.rain,
  buttonStyle: ShlaButtonStyle.soft,
));

/// ثيم فانكي: مش إعادة تلوين. الكارت شكله مختلف (حواف مش متماثلة + حد تخين +
/// ظل ناشف ملوّن)، الزرار شكله مختلف (لسان سفلي تخين + ظل ناشف)، والحركة
/// على الغلاف مربعات ألوان بتتنطط. اللوحة كلها ألوان صارخة.
const ShlaTheme kThemeFunky = ShlaTheme('funky', 'فانكي', 'ألوان بتتراقص', 'أسطوري', ShlaPalette(
  bg: Color(0xFFFFF4D6),
  bg2: Color(0xFFFFE1B8),
  ink: Color(0xFF2A0F45),
  border: Color(0xFF3B1259),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFFFF3D8B),
  heroB: Color(0xFF7A2CFF),
  accent: Color(0xFF00D9A5),
  onTile: Color(0xFF2A0F45),
  mintDark: Color(0xFF00A37A),
  playerRed: Color(0xFFFF3D8B),
  playerBlue: Color(0xFF2E7BFF),
  mafia: Color(0xFFFF4D6D),
  doctor: Color(0xFF00D9A5),
  detective: Color(0xFF2E7BFF),
  villager: Color(0xFF9B5CFF),
  night: Color(0xFF3A1259),
  day: Color(0xFFFFC93C),
  tilePastels: [
    Color(0xFFFF3D8B), Color(0xFF7ED957), Color(0xFF00D9A5), Color(0xFF9B5CFF), Color(0xFFFF8A3D), Color(0xFFFFC93C),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.funky,
  fx: ShlaFx.pop,
  buttonStyle: ShlaButtonStyle.funky,
));

/// تلات ثيمات على روح الفانكي: ألوان صارخة بتتخانق مع بعض، حد غامق تخين، وظل
/// ناشف من غير تمويه. مش إعادة تلوين لثيم قديم — كل واحد منهم لوحة وحركة
/// وشكل زرار مختلف، زي الفانكي.
///
/// ليمون: أساس أخضر ليموني مع بمبي صارخ، إحساس فقاعات وصيف.
const ShlaTheme kThemeLemon = ShlaTheme('lemon', 'ليمون', 'حمضيات وبمبي', 'أسطوري', ShlaPalette(
  bg: Color(0xFFF4FFD9),
  bg2: Color(0xFFE6FFC0),
  ink: Color(0xFF14331A),
  border: Color(0xFF1B4A22),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFF57C400),
  heroB: Color(0xFF0B7A3B),
  accent: Color(0xFFFF2E88),
  onTile: Color(0xFF14331A),
  mintDark: Color(0xFF0B7A3B),
  playerRed: Color(0xFFE8462E),
  playerBlue: Color(0xFF1F6BFF),
  mafia: Color(0xFFFF3B5C),
  doctor: Color(0xFF12B76A),
  detective: Color(0xFF1F6BFF),
  villager: Color(0xFF7A3BFF),
  night: Color(0xFF123A22),
  day: Color(0xFFFFD400),
  tilePastels: [
    Color(0xFFA8E600), Color(0xFFFF2E88), Color(0xFF00C2A8), Color(0xFFFFC61A), Color(0xFF7A3BFF), Color(0xFF2ECC71),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.pill,
  fx: ShlaFx.bubbles,
  buttonStyle: ShlaButtonStyle.funky,
));

/// ستيكر: ورق أبيض وخط أسود تخين وألوان أقلام ماركر، إحساس كوميكس.
const ShlaTheme kThemeSticker = ShlaTheme('sticker', 'ستيكر', 'خط أسود وألوان ماركر', 'أسطوري', ShlaPalette(
  bg: Color(0xFFFFFFFF),
  bg2: Color(0xFFF3F3F3),
  ink: Color(0xFF111111),
  border: Color(0xFF111111),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFFFF3B30),
  heroB: Color(0xFFFFB800),
  accent: Color(0xFF0A84FF),
  onTile: Color(0xFF111111),
  mintDark: Color(0xFF128A4A),
  playerRed: Color(0xFFFF3B30),
  playerBlue: Color(0xFF0A84FF),
  mafia: Color(0xFFFF2D55),
  doctor: Color(0xFF34C759),
  detective: Color(0xFF0A84FF),
  villager: Color(0xFFAF52DE),
  night: Color(0xFF1C1C1E),
  day: Color(0xFFFFD60A),
  tilePastels: [
    Color(0xFFFF3B30), Color(0xFFFFD60A), Color(0xFF0A84FF), Color(0xFF34C759), Color(0xFFAF52DE), Color(0xFFFF9500),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.funky,
  fx: ShlaFx.sparkle,
  buttonStyle: ShlaButtonStyle.block,
));

/// كرنفال: أحمر قرمزي وكحلي غامق وذهبي، إحساس علم مهرجان وأعلام بتترفرف.
const ShlaTheme kThemeCarnival = ShlaTheme('carnival', 'كرنفال', 'علم وألوان بتترفرف', 'أسطوري', ShlaPalette(
  bg: Color(0xFFFFF3E2),
  bg2: Color(0xFFFFE6C7),
  ink: Color(0xFF2B0B14),
  border: Color(0xFF4A0D1E),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFFD6143C),
  heroB: Color(0xFF3B1B8F),
  accent: Color(0xFFFFB703),
  onTile: Color(0xFF2B0B14),
  mintDark: Color(0xFF00796B),
  playerRed: Color(0xFFD6143C),
  playerBlue: Color(0xFF2E4BD6),
  mafia: Color(0xFFE63946),
  doctor: Color(0xFF00A6A6),
  detective: Color(0xFF2E4BD6),
  villager: Color(0xFF6A4BC4),
  night: Color(0xFF2A0A2E),
  day: Color(0xFFFFB703),
  tilePastels: [
    Color(0xFFD6143C), Color(0xFFFFB703), Color(0xFF00A6A6), Color(0xFF6A4BC4), Color(0xFFFF6B35), Color(0xFF8BC34A),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.ticket,
  fx: ShlaFx.confetti,
  buttonStyle: ShlaButtonStyle.funky,
));

// ── الدفعة الجديدة ────────────────────────────────────────────────────────────
const ShlaTheme kThemeGlass = ShlaTheme('glass', 'شفاف', 'زجاج على ضوء', 'أسطوري', ShlaPalette(
  bg: Color(0xFFEDF3F8),
  bg2: Color(0xFFF8FBFE),
  ink: Color(0xFF14202B),
  border: Color(0xFFDCE7F0),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFF1D3B57),
  heroB: Color(0xFF0F2438),
  accent: Color(0xFF57D3FF),
  onTile: Color(0xFF14202B),
  mintDark: Color(0xFF1B8F7A),
  playerRed: Color(0xFFE05A5A),
  playerBlue: Color(0xFF3E7BFF),
  mafia: Color(0xFFFF6B6B),
  doctor: Color(0xFF3FC9A5),
  detective: Color(0xFF4E8DFF),
  villager: Color(0xFF8AA7FF),
  night: Color(0xFF3A4A66),
  day: Color(0xFFFFC65C),
  tilePastels: [
    Color(0xFF8FD6FF), Color(0xFFA9C4FF), Color(0xFF9BE7D8), Color(0xFFBFD4E6), Color(0xFFD5E8F7), Color(0xFF7FC8F0),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.soft,
  fx: ShlaFx.bubbles,
  buttonStyle: ShlaButtonStyle.pill,
));

const ShlaTheme kThemeSakura = ShlaTheme('sakura', 'ساكورا', 'ورد على مهله', 'نادر', ShlaPalette(
  bg: Color(0xFFFFF2F6),
  bg2: Color(0xFFFFE3EE),
  ink: Color(0xFF3A1B2A),
  border: Color(0xFFF7D8E5),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFFB85B84),
  heroB: Color(0xFF6E3A63),
  accent: Color(0xFFE85C8A),
  onTile: Color(0xFF3A1B2A),
  mintDark: Color(0xFF2F8F6B),
  playerRed: Color(0xFFD9486F),
  playerBlue: Color(0xFF6A7BD6),
  mafia: Color(0xFFE85C8A),
  doctor: Color(0xFF57BFA0),
  detective: Color(0xFF7B8FE0),
  villager: Color(0xFFB58BD8),
  night: Color(0xFF5B3350),
  day: Color(0xFFFFB3C9),
  tilePastels: [
    Color(0xFFFFB3C9), Color(0xFFFFD3E0), Color(0xFFC9B6F0), Color(0xFF9FE0CE), Color(0xFFFFE0A8), Color(0xFFF6A6C0),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.pill,
  fx: ShlaFx.petals,
  buttonStyle: ShlaButtonStyle.pill,
));

const ShlaTheme kThemeReef = ShlaTheme('reef', 'مرجان بحر', 'قاع البحر', 'نادر', ShlaPalette(
  bg: Color(0xFFEAF9FB),
  bg2: Color(0xFFD4EFF7),
  ink: Color(0xFF0C2E38),
  border: Color(0xFFBFE6EE),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFF0E7C8C),
  heroB: Color(0xFF0B3B4E),
  accent: Color(0xFFFF7A59),
  onTile: Color(0xFF0C2E38),
  mintDark: Color(0xFF147D6B),
  playerRed: Color(0xFFE2553F),
  playerBlue: Color(0xFF2A7FD4),
  mafia: Color(0xFFFF7A59),
  doctor: Color(0xFF2FC3A8),
  detective: Color(0xFF3C8FE0),
  villager: Color(0xFF7FA8E8),
  night: Color(0xFF123B52),
  day: Color(0xFFFFC96B),
  tilePastels: [
    Color(0xFF7FE0D2), Color(0xFF6FC7F0), Color(0xFFFFA98C), Color(0xFFFFD79B), Color(0xFF9FE3B8), Color(0xFF8FB8F0),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.soft,
  fx: ShlaFx.bubbles,
  buttonStyle: ShlaButtonStyle.soft,
));

const ShlaTheme kThemeSteam = ShlaTheme('steam', 'بخار', 'حمّام دافي', 'نادر', ShlaPalette(
  bg: Color(0xFFF2EFE9),
  bg2: Color(0xFFE7E2D9),
  ink: Color(0xFF2A2A26),
  border: Color(0xFFDCD5C7),
  surface: Color(0xFFFFFFFF),
  heroA: Color(0xFF6F7D74),
  heroB: Color(0xFF3D4A44),
  accent: Color(0xFFC9A227),
  onTile: Color(0xFF2A2A26),
  mintDark: Color(0xFF2C7A63),
  playerRed: Color(0xFFC0553F),
  playerBlue: Color(0xFF4A6FA8),
  mafia: Color(0xFFC0553F),
  doctor: Color(0xFF3F9C86),
  detective: Color(0xFF4A6FA8),
  villager: Color(0xFF8E86A8),
  night: Color(0xFF39423E),
  day: Color(0xFFD9B45C),
  tilePastels: [
    Color(0xFFCFC7B6), Color(0xFFA9BEB4), Color(0xFFE0CDA8), Color(0xFFB7C2CC), Color(0xFFD8C8C0), Color(0xFFBFC9A8),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.inset,
  fx: ShlaFx.dust,
  buttonStyle: ShlaButtonStyle.block,
));

const ShlaTheme kThemeAndalusi = ShlaTheme('andalusi', 'أندلسي', 'زخرفة وقرميد', 'أسطوري', ShlaPalette(
  bg: Color(0xFFFBF3E2),
  bg2: Color(0xFFF3E5C8),
  ink: Color(0xFF2B1B12),
  border: Color(0xFFE3D0A6),
  surface: Color(0xFFFFFDF7),
  heroA: Color(0xFF1F5E52),
  heroB: Color(0xFF10302B),
  accent: Color(0xFFC0562B),
  onTile: Color(0xFF2B1B12),
  mintDark: Color(0xFF1B6B57),
  playerRed: Color(0xFFB8452C),
  playerBlue: Color(0xFF2C5F8A),
  mafia: Color(0xFFB8452C),
  doctor: Color(0xFF2E8C72),
  detective: Color(0xFF2C5F8A),
  villager: Color(0xFF8A6FA8),
  night: Color(0xFF1E3A34),
  day: Color(0xFFD9A24A),
  tilePastels: [
    Color(0xFF2E8C72), Color(0xFFC0562B), Color(0xFF2C5F8A), Color(0xFFD9A24A), Color(0xFF8A6FA8), Color(0xFF6FA89B),
  ],
  isDark: false,
  cardStyle: ShlaCardStyle.sharp,
  fx: ShlaFx.dust,
  buttonStyle: ShlaButtonStyle.ticket,
));

const ShlaTheme kThemeStars = ShlaTheme('stars', 'نجوم', 'سما ليل', 'أسطوري', ShlaPalette(
  bg: Color(0xFF0C1330),
  bg2: Color(0xFF141C40),
  ink: Color(0xFFEDF1FF),
  border: Color(0xFF2B3468),
  surface: Color(0xFF1B2450),
  heroA: Color(0xFF2B3A8F),
  heroB: Color(0xFF111A45),
  accent: Color(0xFFFFD86B),
  onTile: Color(0xFFEDF1FF),
  mintDark: Color(0xFF3FC9A5),
  playerRed: Color(0xFFFF6B7A),
  playerBlue: Color(0xFF6B9BFF),
  mafia: Color(0xFFFF6B7A),
  doctor: Color(0xFF3FC9A5),
  detective: Color(0xFF6B9BFF),
  villager: Color(0xFFB79BFF),
  night: Color(0xFF1A2350),
  day: Color(0xFFFFD86B),
  tilePastels: [
    Color(0xFF4A5FC1), Color(0xFF6B9BFF), Color(0xFFB79BFF), Color(0xFF3FC9A5), Color(0xFFFFD86B), Color(0xFF8FA0FF),
  ],
  isDark: true,
  cardStyle: ShlaCardStyle.soft,
  fx: ShlaFx.stars,
  buttonStyle: ShlaButtonStyle.pill,
));

const List<ShlaTheme> kThemes = [
  kThemeCream,
  kThemeCalm,
  kThemeFunky,
  kThemeLemon, kThemeSticker, kThemeCarnival,
  kThemeCandy,
  kThemeSepia, kThemeArctic, kThemeDune, kThemeCyber, kThemeBamboo, kThemePaper, kThemeInk, kThemeCoral, kThemeEmber, kThemeMilkyway, kThemeMonsoon,
  kThemeNight,
  kThemeNeon,
  kThemeDesert,
  kThemeSea,
  kThemeRoyal,
  kThemeOcean,
  kThemeSpace,
  kThemeTemple,
  kThemeLava,
  kThemePixel,
  kThemeCity,
  kThemeRain,
  kThemeSnow,
  kThemeJungle,
  kThemeLibrary,
  kThemeMarket,
  kThemeBrass,
  kThemeCafe,
  kThemeStadium,
  kThemeClassroom,
  kThemeBeach,
  kThemeFarm,
  kThemeAmusement,
  kThemeGlass,
  kThemeSakura,
  kThemeReef,
  kThemeSteam,
  kThemeAndalusi,
  kThemeStars,
];

/// الثيمات المتاحة من غير ما المستخدم يفتح النسخة الكاملة.
/// «فاتح» هو الافتراضي، و«هادي» مجاني زي ما هو مكتوب على الكارت بتاعه.
const Set<String> kFreeThemeIds = {'cream', 'calm'};

bool isFreeTheme(String id) => kFreeThemeIds.contains(id);

ShlaTheme themeById(String? id) {
  for (final t in kThemes) {
    if (t.id == id) return t;
  }
  return kThemeCream;
}

/// الثيم المختار. بيتحفظ، وبيتغيّر من المتجر بعد الفتحة الواحدة بس.
class ThemeService {
  static const String _key = 'shla_theme_v1';

  static final ValueNotifier<ShlaTheme> current =
      ValueNotifier<ShlaTheme>(kThemeCream);

  static ShlaPalette get palette => current.value.p;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    current.value = themeById(prefs.getString(_key));
  }

  /// بيرجّع false لو الثيم مش مجاني والفتحة مقفولة.
  static Future<bool> setTheme(String id, {required bool unlocked}) async {
    final t = themeById(id);
    if (!isFreeTheme(t.id) && !unlocked) return false;
    current.value = t;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, t.id);
    return true;
  }

  /// لما الفتحة تتقفل، الثيم المجاني هو اللي بيفضل.
  static Future<void> resetIfLocked({required bool unlocked}) async {
    if (!unlocked && !isFreeTheme(current.value.id)) {
      current.value = kThemeCream;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, kThemeCream.id);
    }
  }
}
