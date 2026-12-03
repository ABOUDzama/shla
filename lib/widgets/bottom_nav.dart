import 'package:flutter/material.dart';

import '../theme/flat_theme.dart';

/// One destination in the bottom navigation.
class ShlaNavDestination {
  const ShlaNavDestination({
    required this.index,
    required this.label,
    required this.emoji,
    required this.color,
  });

  /// The tab index this destination selects.
  final int index;
  final String label;
  final String emoji;
  final Color color;
}

/// The app's bottom navigation: one chunky colour card per destination, in the
/// same visual language as the game tiles (bright colour + white label pill),
/// with no enclosing bar.
///
/// The bar is built from a list so the number of destinations is a data
/// question, not a layout one. Up to eight cards share the row: the gap and the
/// label size step down as the count grows, labels shrink to fit their card, and
/// the whole row sits above the gesture bar via the bottom safe-area inset.
class ShlaBottomNav extends StatelessWidget {
  const ShlaBottomNav({
    super.key,
    required this.destinations,
    required this.current,
    required this.onSelect,
    this.height = 76,
  });

  final List<ShlaNavDestination> destinations;
  final int current;
  final ValueChanged<int> onSelect;
  final double height;

  @override
  Widget build(BuildContext context) {
    final count = destinations.length;
    final gap = count >= 7 ? 5.0 : 8.0;
    final labelSize = count >= 7 ? 11.0 : 14.0;
    final emojiSize = count >= 7 ? 20.0 : 24.0;
    final inset = MediaQuery.of(context).viewPadding.bottom;
    return Container(
      color: FlatColors.bg,
      padding: EdgeInsets.fromLTRB(12, 8, 12, 10 + inset),
      child: Row(
        children: <Widget>[
          for (var i = 0; i < count; i++) ...<Widget>[
            if (i > 0) SizedBox(width: gap),
            Expanded(
              child: _NavCard(
                destination: destinations[i],
                active: destinations[i].index == current,
                height: height,
                labelSize: labelSize,
                emojiSize: emojiSize,
                onTap: () => onSelect(destinations[i].index),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NavCard extends StatelessWidget {
  const _NavCard({
    required this.destination,
    required this.active,
    required this.height,
    required this.labelSize,
    required this.emojiSize,
    required this.onTap,
  });

  final ShlaNavDestination destination;
  final bool active;
  final double height;
  final double labelSize;
  final double emojiSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = destination.color;
    return Semantics(
      selected: active,
      button: true,
      label: destination.label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 200),
          scale: active ? 1.0 : 0.93,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: active ? color : Color.lerp(color, Colors.white, 0.25),
              borderRadius: BorderRadius.circular(18),
              border: active ? Border.all(color: Colors.white, width: 3) : null,
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: color.withValues(alpha: active ? 0.45 : 0.22),
                  blurRadius: active ? 14 : 6,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  destination.emoji,
                  style: TextStyle(fontSize: emojiSize)
                      .copyWith(fontFamilyFallback: const <String>[
                    'Noto Color Emoji',
                  ]),
                ),
                const SizedBox(height: 3),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      destination.label,
                      maxLines: 1,
                      softWrap: false,
                      style: FlatDecor.title(size: labelSize),
                    ),
                  ),
                ),
                // The current tab gets a dot under the label as well as the
                // bright fill, so it reads at a glance.
                const SizedBox(height: 3),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.0),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
