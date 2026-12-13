import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/foundation.dart';

/// حواف الكروت اللي فرفوش يقدر يقف عليها، في إحداثيات الشاشة.
///
/// الشاشة هي اللي بتقول للطبقة العايمة فوقها فين الكروت، لأن الطبقة مش
/// عارفة حاجة عن محتوى الصفحة. النقطة هي منتصف الحافة العلوية للكارت.
class MascotPerches {
  static final ValueNotifier<List<Offset>> points =
      ValueNotifier<List<Offset>>(const <Offset>[]);

  /// مناطق ممنوع يطير فوقها: صورة الشلة وصف الباكات. دي محتوى، ومش
  /// مقبول إنه يغطي وشوش.
  static final ValueNotifier<List<Rect>> avoid =
      ValueNotifier<List<Rect>>(const <Rect>[]);

  /// المناطق الممنوعة محوّلة لإحداثيات الطبقة نفسها.
  ///
  /// الشاشة بتقيس بكسل الشاشة، والطبقة بتحسب مكانها جوه الـStack بتاعها.
  /// من غير التحويل ده المقارنة بتقارن حاجتين في مكانين مختلفين، وده اللي
  /// خلّى الطير يقف على اسم لعبة رغم إن المنطقة مسجّلة.
  static List<Rect> localAvoid(Offset origin) => [
    for (final r in avoid.value) r.shift(-origin),
  ];

  /// هل المستطيل ده بيقطع نص/عنصر ممنوع؟
  static bool clashesIn(List<Rect> rects, Offset pos, Size size) {
    final r = pos & size;
    for (final a in rects) {
      if (a.overlaps(r)) return true;
    }
    return false;
  }

  /// أقرب مكان آمن لنفس العمود: بيفضل يطلع لفوق لحد ما يبقى مستطيل الطير
  /// مش قاطع أي حاجة ممنوعة. شبكة أمان للعرض، مش بديل عن اختيار مكان سليم.
  static Offset? nudgeClearIn(
    List<Rect> rects,
    Offset pos,
    Size size, {
    double minY = 0,
    double minX = 0,
    double maxX = double.infinity,
    double maxY = double.infinity,
  }) {
    if (!clashesIn(rects, pos, size)) return pos;
    // بحث حلزوني: أقرب مكان فاضي، مش «اطلع لفوق» بس. كارت كبير في نص الشاشة
    // (زي صورة الشلة) مفيش فوقه مكان، فلازم نجرب تحت وجنب كمان.
    for (var ring = 1; ring <= 70; ring++) {
      final d = ring * 12.0;
      final candidates = <Offset>[
        Offset(pos.dx, pos.dy - d),
        Offset(pos.dx, pos.dy + d),
        Offset(pos.dx - d, pos.dy),
        Offset(pos.dx + d, pos.dy),
        Offset(pos.dx - d, pos.dy - d),
        Offset(pos.dx + d, pos.dy - d),
        Offset(pos.dx - d, pos.dy + d),
        Offset(pos.dx + d, pos.dy + d),
      ];
      for (final c in candidates) {
        if (c.dy < minY || c.dx < minX) continue;
        if (c.dx + size.width > maxX) continue;
        if (c.dy + size.height > maxY) continue;
        if (!clashesIn(rects, c, size)) return c;
      }
    }
    return null;
  }

  /// آخر مستطيل اترسم فيه الطير. بيتسجّل من الطبقة نفسها، فالاختبارات
  /// بتقدر تتحقق إنه مابيقفش على نص في أي لحظة.
  static final ValueNotifier<Rect?> lastPlaced =
      ValueNotifier<Rect?>(null);

  /// الشاشة بتسجّل هنا إزاي تقيس الكروت من جديد. الطبقة بتناديها قبل كل
  /// طلعة، عشان الأرقام تبقى طازة وقت الاستخدام مش من أول تحميل.
  static VoidCallback? remeasure;
}
