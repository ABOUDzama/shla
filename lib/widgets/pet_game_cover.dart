import 'package:flutter/material.dart';

import '../mascot/farfoush_rig.dart';

/// غلاف لعبة مصغّرة في صفحة «ألعاب فرفوش»: الشخصية المختارة هي صورة الغلاف،
/// على خلفية بلون اللعبة، مع أيقونة اللعبة في ركن صغير.
///
/// بيسمع `FarfoushRig.skinNotifier` فلو المستخدم غيّر الشخصية من الاستوديو
/// الأغلفة كلها بتتغير على طول من غير ما يقفل التطبيق. الافتراضي فرفوش
/// الأزرق (skin فاضي) زي أي مكان تاني في التطبيق.
class PetGameCover extends StatelessWidget {
  const PetGameCover({
    super.key,
    required this.color,
    required this.icon,
    this.size = 76,
  });

  final Color color;
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final double radius = size * 0.24;
    return ValueListenableBuilder<String>(
      valueListenable: FarfoushRig.skinNotifier,
      builder: (BuildContext context, String skin, Widget? _) {
        final String dir = FarfoushRig.framesFor(skin);
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Color.alphaBlend(Colors.white.withValues(alpha: 0.62), color),
                color,
              ],
            ),
            border: Border.all(
              color: Color.alphaBlend(Colors.black.withValues(alpha: 0.10), color),
              width: 1.6,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: color.withValues(alpha: 0.28),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Stack(
              children: <Widget>[
                // ضوء ناعم من فوق شمال — الغلاف يبان متضوّي مش لون مسطّح.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(-0.55, -0.85),
                        radius: 1.15,
                        colors: <Color>[
                          Colors.white.withValues(alpha: 0.55),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
                // أرضية بسيطة تحت الشخصية عشان متبقاش عايمة.
                Positioned(
                  left: size * 0.14,
                  right: size * 0.14,
                  bottom: size * 0.09,
                  child: Container(
                    height: size * 0.12,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.all(
                        Radius.elliptical(size, size * 0.12),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: size * 0.05,
                  right: size * 0.05,
                  top: size * 0.06,
                  bottom: size * 0.03,
                  child: Image.asset(
                    '$dir/fr_idle2.webp',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (BuildContext c, Object e, StackTrace? st) => Icon(
                      icon,
                      color: Colors.white,
                      size: size * 0.42,
                    ),
                  ),
                ),
                Positioned(
                  top: size * 0.06,
                  left: size * 0.06,
                  child: Container(
                    width: size * 0.30,
                    height: size * 0.30,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Icon(icon, size: size * 0.18, color: color),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
