import 'package:flutter/material.dart';

import '../theme/flat_theme.dart';
import 'mascot_controller.dart';
import 'farfoush_rig.dart';

/// فرفوش standing in his own place, with his speech bubble beside his head.
///
/// The bubble sits immediately to his left with a tail pointing at him, wraps at
/// a fixed max width instead of stretching, and is aligned to his head rather
/// than the middle of his body.
class MascotHero extends StatelessWidget {
  /// Mascot width in logical pixels; the height follows the exported frame.
  final double width;

  /// Where the bubble starts, as a fraction of the mascot's height.
  final double bubbleTop;

  static const double frameAspect = 356 / 464;

  const MascotHero({super.key, this.width = 160, this.bubbleTop = 0.08});

  @override
  Widget build(BuildContext context) {
    final height = width / frameAspect;
    return AnimatedBuilder(
      animation: MascotController.instance,
      builder: (context, _) {
        final line = MascotController.instance.line;
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // the rendered puppet: expression frames plus code motion
            FarfoushRig(size: height, expression: 'idle'),
            if (line != null)
              Padding(
                padding: EdgeInsets.only(top: height * bubbleTop),
                // the frame carries transparent margin around the character, so
                // the bubble closes that gap instead of leaving a hole
                child: Transform.translate(
                  offset: const Offset(16, 0),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 168),
                    child: MascotBubble(text: line),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class MascotBubble extends StatelessWidget {
  final String text;

  const MascotBubble({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: CustomPaint(size: const Size(7, 12), painter: _TailPainter()),
        ),
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: FlatColors.tileWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: FlatColors.ink.withValues(alpha: 0.08)),
            ),
            child: Text(
              text,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                height: 1.3,
                color: FlatColors.ink,
                // الفقاعة ممكن تترسم بره Material (فرفوش العايم)، وساعتها
                // بترث ستايل الخطأ: أحمر بخط أصفر تحت الكلام.
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The bubble's tail, pointing right at فرفوش.
class _TailPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, size.height / 2)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
    canvas.drawPath(
      path,
      Paint()
        ..color = FlatColors.ink.withValues(alpha: 0.08)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_TailPainter old) => false;
}
