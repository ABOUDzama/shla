import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shella/games/offline/pictionary_game.dart';

/// عيب حقيقي اتصلح: الرسمة مكانتش بتظهر للي بيرسم غير بعد التسليم، لأن
/// الـpainter القديم والجديد بيشاوروا على نفس الليستة فمقارنة الطول بترجع
/// «مفيش تغيير».
void main() {
  test('الرسمة بتتحدث وهي بتترسم (نفس الليستة بتكبر)', () {
    final strokes = <DrawPoint>[
      DrawPoint(const Offset(10, 10), Colors.black, 4),
    ];
    final before = DrawingPainter(strokes);
    // نفس الليستة بتكبر زي onPanUpdate بالظبط
    strokes.add(DrawPoint(const Offset(40, 40), Colors.black, 4));
    final after = DrawingPainter(strokes);
    expect(
      after.shouldRepaint(before),
      isTrue,
      reason: 'لازم يعيد الرسم وطول الليستة زاد بنفس المرجع',
    );
  });

  test('مسح الرسمة بيترسم كمان', () {
    final strokes = <DrawPoint>[
      DrawPoint(const Offset(10, 10), Colors.black, 4),
    ];
    final before = DrawingPainter(strokes);
    strokes.clear();
    expect(DrawingPainter(strokes).shouldRepaint(before), isTrue);
  });
}
