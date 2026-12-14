# مسحة الألوان الثابتة → توكنات

كل استبدال هنا لقيمة `Color(0xFFxxxxxx)` كانت **مطابقة بالظبط** لقيمة في الثيم الافتراضي،
فاللوك في الثيم الافتراضي ما بيتغيرش، لكن اللون بقى يتبع باقي الثيمات بدل ما يفضل ثابت.

الإجمالي: **31 استبدال** في **16 ملف**.

| التوكن | العدد | ليه |
|---|---|---|
| `FlatColors.accent` | 10 | لون الإبراز؛ المفروض يتغير مع الثيم. |
| `FlatColors.ink` | 7 | لون الحبر الأساسي في الثيم؛ كان مكتوب ثابت فيبقى أسود حتى في الثيمات الغامقة. |
| `FlatColors.playerRed` | 3 | أحمر اللاعب؛ بدل ما يتكرر ثابت في أكتر من لعبة. |
| `FlatColors.mintDark` | 3 | أخضر النجاح؛ المفروض يتبع لوحة الثيم. |
| `FlatColors.border` | 3 | لون الحدود؛ ثابت كان بيكسر تناسق الحدود مع الثيم. |
| `FlatColors.tileWhite` | 2 | أبيض الكروت؛ بقى سطح الثيم. |
| `FlatColors.playerBlue` | 1 | أزرق اللاعب؛ نفس السبب. |
| `FlatColors.bg` | 1 | خلفية الشاشة؛ ثابت كان بيمنع الوضع الغامق. |
| `FlatColors.mafia` | 1 | أحمر المافيا؛ المفروض يتبع الثيم. |

## المواضع

| ملف | السطر الجديد |
|---|---|
| `lib/games/offline/backgammon_game.dart` | `static const Color _p2 = FlatColors.ink; // ink pieces` |
| `lib/games/offline/cash_dash_game.dart` | `: const FlatColors.accent,` |
| `lib/games/offline/checkers_game.dart` | `static const Color _p2 = FlatColors.ink; // ink` |
| `lib/games/offline/checkers_game.dart` | `const Color kCheckersP2 = FlatColors.ink;` |
| `lib/games/offline/checkers_game.dart` | `..color = const FlatColors.accent` |
| `lib/games/offline/checkers_game.dart` | `final paint = Paint()..color = const FlatColors.accent;` |
| `lib/games/offline/code_names_game.dart` | `team == 'red' ? const FlatColors.playerRed : const FlatColors.playerBlue;` |
| `lib/games/offline/colour_match_game.dart` | `FlatColors.playerBlue,` |
| `lib/games/offline/colour_match_game.dart` | `FlatColors.mintDark,` |
| `lib/games/offline/colour_match_game.dart` | `color: _secondsLeft <= 5 ? const FlatColors.playerRed : null,` |
| `lib/games/offline/flappy_game.dart` | `static const _pipeDark = FlatColors.mintDark;` |
| `lib/games/offline/mafia_game.dart` | `static const Color _flatBg = FlatColors.bg;` |
| `lib/games/offline/mafia_game.dart` | `static const Color _flatInk = FlatColors.ink;` |
| `lib/games/offline/mafia_game.dart` | `static const Color _flatBorder = FlatColors.border;` |
| `lib/games/offline/mafia_game.dart` | `return (const FlatColors.mafia, '🔫', 'مافيا');` |
| `lib/games/offline/pattern_memory_game.dart` | `static const Color _gold = FlatColors.accent;` |
| `lib/games/offline/penguins_game.dart` | `static const _ice = FlatColors.tileWhite;` |
| `lib/games/offline/telestrations_game.dart` | `Color _color = const FlatColors.ink;` |
| `lib/games/offline/telestrations_game.dart` | `FlatColors.ink,` |
| `lib/games/offline/timing_bar_game.dart` | `static const Color _gold = FlatColors.accent;` |
| `lib/games/offline/timing_bar_game.dart` | `? const FlatColors.mintDark` |
| `lib/games/offline/timing_bar_game.dart` | `: const FlatColors.playerRed,` |
| `lib/games/offline/uno_game.dart` | `UnoColor.wild: FlatColors.ink,` |
| `lib/games/offline/xo_game.dart` | `..color = const FlatColors.accent` |
| `lib/screens/bluetooth_screen.dart` | `? const FlatColors.accent` |
| `lib/widgets/base_game_scaffold.dart` | `border: Border.all(color: const FlatColors.border, width: 1.5),` |
| `lib/widgets/base_game_scaffold.dart` | `side: BorderSide(color: FlatColors.border, width: 1.5),` |
| `lib/widgets/domino_tile.dart` | `? const FlatColors.accent` |
| `lib/widgets/domino_tile.dart` | `colors: [FlatColors.tileWhite, Color(0xFFFBF6EA), Color(0xFFE9DFCB)],` |
| `lib/widgets/domino_tile.dart` | `color: const FlatColors.accent.withValues(alpha: 0.25),` |
| `lib/widgets/domino_tile.dart` | `color: const FlatColors.accent,` |
