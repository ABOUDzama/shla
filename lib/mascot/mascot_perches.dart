import 'dart:ui' show Offset, Rect;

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

  /// الشاشة بتسجّل هنا إزاي تقيس الكروت من جديد. الطبقة بتناديها قبل كل
  /// طلعة، عشان الأرقام تبقى طازة وقت الاستخدام مش من أول تحميل.
  static VoidCallback? remeasure;
}
