import 'package:flutter/material.dart';

/// The warm table surface every board game plays on.
///
/// It fills the whole play area between the header and the hand/controls, so
/// there is never a band of bare background above or below the board. Game
/// chrome (player chips, turn line, dice, hints) sits inside the surface in the
/// [top] and [bottom] slots and the board is centred on the felt in between.
class GameTableSurface extends StatelessWidget {
  const GameTableSurface({
    super.key,
    required this.child,
    this.top,
    this.bottom,
    this.padding = const EdgeInsets.fromLTRB(10, 10, 10, 8),
    this.margin = const EdgeInsets.symmetric(horizontal: 10),
  });

  final Widget child;
  final Widget? top;
  final Widget? bottom;
  final EdgeInsets padding;
  final EdgeInsets margin;

  static const List<Color> gradient = <Color>[
    Color(0xFFF6E7CF),
    Color(0xFFEAD5B4),
  ];
  static const Color edge = Color(0xFFDCC29C);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: gradient,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: edge, width: 2),
      ),
      child: Column(
        children: <Widget>[
          ?top,
          Expanded(child: child),
          ?bottom,
        ],
      ),
    );
  }
}
