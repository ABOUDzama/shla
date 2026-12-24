import 'package:flutter/material.dart';

import '../mascot/farfoush_rig.dart';

/// غلاف لعبة مصغّرة: صورة اللعبة المرسومة (مطبخ، بالونات، صناديق…) وفوقها
/// **الشخصية المختارة** واقفة في النص على الأرض.
///
/// الصور المرسومة مش فيها شخصية، فالشخصية بتتركّب هنا من فريمات الـrig، وده
/// اللي بيخلّي الغلاف يتغيّر مع اختيار المستخدم (فرفوش الأزرق أو أي طير/حيوان
/// تاني) من غير ما نحتاج غلاف لكل شخصية.
class PetGameCover extends StatelessWidget {
  const PetGameCover({
    super.key,
    required this.asset,
    required this.color,
  });

  /// مسار صورة الغلاف، مثال: `assets/pet_games/food.webp`.
  final String asset;

  /// لون اللعبة: بيستخدم للإطار والظل لو الصورة لسه ما اتحمّلتش.
  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final double w = c.maxWidth;
        final double petH = w * 0.56;
        return ValueListenableBuilder<String>(
          valueListenable: FarfoushRig.skinNotifier,
          builder: (BuildContext context, String skin, Widget? _) {
            final String dir = FarfoushRig.framesFor(skin);
            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Image.asset(
                  asset,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (BuildContext ctx, Object e, StackTrace? st) =>
                      ColoredBox(color: color.withValues(alpha: 0.35)),
                ),
                // ظل بسيط تحت الشخصية عشان تبان واقفة على الأرض.
                Positioned(
                  left: w * 0.20,
                  right: w * 0.20,
                  bottom: petH * 0.03,
                  child: Container(
                    height: petH * 0.10,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.all(
                        Radius.elliptical(w, petH * 0.10),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: -petH * 0.01,
                  height: petH,
                  child: Image.asset(
                    '$dir/fr_idle2.webp',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (BuildContext ctx, Object e, StackTrace? st) =>
                        const SizedBox.shrink(),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
