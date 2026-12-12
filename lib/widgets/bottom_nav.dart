import 'package:flutter/material.dart';

import '../theme/flat_theme.dart';

/// One destination in the bottom navigation.
class ShlaNavDestination {
  const ShlaNavDestination({
    required this.index,
    required this.label,
    required this.icon,
    this.activeIcon,
  });

  /// The tab index this destination selects.
  final int index;
  final String label;
  final IconData icon;
  final IconData? activeIcon;
}

/// The app's bottom navigation: a row of chunky tiles, each with a thick darker
/// bottom lip like the app's buttons. The selected tab is pressed in and filled
/// with the accent colour; the others are raised and white.
class ShlaBottomNav extends StatelessWidget {
  const ShlaBottomNav({
    super.key,
    required this.destinations,
    required this.current,
    required this.onSelect,
  });

  static const Color accent = Color(0xFF6C5CE7);

  /// Space the bar takes at the bottom of the screen. Screens under the bar
  /// reserve this plus a little air.
  static double reserve(BuildContext context) =>
      82 + MediaQuery.of(context).viewPadding.bottom;

  final List<ShlaNavDestination> destinations;
  final int current;
  final ValueChanged<int> onSelect;

  static Color _lip(Color c) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness - 0.2).clamp(0.0, 1.0)).toColor();
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewPadding.bottom;
    const raisedLip = Color(0xFFE2D2B8);
    return Container(
      decoration: BoxDecoration(
        color: FlatColors.bg,
        border: Border(top: BorderSide(color: FlatColors.border, width: 2)),
      ),
      padding: EdgeInsets.fromLTRB(8, 8, 8, 8 + inset),
      child: Row(
        children: <Widget>[
          for (final d in destinations) ...<Widget>[
            Expanded(
              child: _Chunk(
                destination: d,
                active: d.index == current,
                fill: d.index == current ? accent : FlatColors.tileWhite,
                lip: d.index == current ? _lip(accent) : raisedLip,
                fg: d.index == current ? FlatDecor.textOn(accent) : FlatColors.ink,
                onTap: () => onSelect(d.index),
              ),
            ),
            if (d != destinations.last) const SizedBox(width: 5),
          ],
        ],
      ),
    );
  }
}

/// One chunky tab: rounded tile with a thick darker bottom lip. The active tab
/// sits pressed in (shifted down, thinner lip).
class _Chunk extends StatelessWidget {
  const _Chunk({
    required this.destination,
    required this.active,
    required this.fill,
    required this.lip,
    required this.fg,
    required this.onTap,
  });

  final ShlaNavDestination destination;
  final bool active;
  final Color fill;
  final Color lip;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: active,
      button: true,
      label: destination.label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          height: 66,
          child: Align(
            alignment: active ? Alignment.bottomCenter : Alignment.topCenter,
            child: Container(
              width: double.infinity,
              height: active ? 60 : 62,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(16),
                border: Border(
                  bottom: BorderSide(color: lip, width: active ? 2 : 5),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    destination.activeIcon ?? destination.icon,
                    size: 27,
                    color: fg,
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      destination.label,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        height: 1.15,
                        fontWeight: FontWeight.w900,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
