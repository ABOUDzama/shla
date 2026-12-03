import 'package:flutter/material.dart';

import '../theme/flat_theme.dart';

/// Look of the bar: [chunky] raised tiles with a thick bottom lip, [block] one
/// saturated colour block carrying white tabs.
enum ShlaNavStyle { chunky, block }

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

/// The app's bottom navigation: a flat bar on the app surface, drawn icons and
/// short labels, one accent colour. The selected tab carries the accent through
/// a filled pill behind a heavier icon and a bold label.
class ShlaBottomNav extends StatelessWidget {
  const ShlaBottomNav({
    super.key,
    required this.destinations,
    required this.current,
    required this.onSelect,
    this.dark = false,
    this.style,
  });

  /// Default look when [style] is not given.
  static ShlaNavStyle defaultStyle = ShlaNavStyle.chunky;

  final ShlaNavStyle? style;

  static const Color accent = Color(0xFF6C5CE7);

  /// Space the bar takes at the bottom of the screen (68 + 10 + inset).
  /// Screens under the bar reserve this plus a little air.
  static double reserve(BuildContext context) =>
      82 + MediaQuery.of(context).viewPadding.bottom;

  final List<ShlaNavDestination> destinations;
  final int current;
  final ValueChanged<int> onSelect;
  final bool dark;

  static Color _lip(Color c) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness - 0.2).clamp(0.0, 1.0)).toColor();
  }

  Widget _chunky(BuildContext context) {
    final inset = MediaQuery.of(context).viewPadding.bottom;
    const cream = Color(0xFFFFFFFF);
    final creamLip = const Color(0xFFE2D2B8);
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
                fill: d.index == current ? accent : cream,
                lip: d.index == current ? _lip(accent) : creamLip,
                fg: d.index == current ? Colors.white : FlatColors.ink,
                onTap: () => onSelect(d.index),
              ),
            ),
            if (d != destinations.last) const SizedBox(width: 5),
          ],
        ],
      ),
    );
  }

  Widget _block(BuildContext context) {
    final inset = MediaQuery.of(context).viewPadding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(6, 10, 6, 8 + inset),
      decoration: BoxDecoration(
        color: accent,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: <BoxShadow>[
          BoxShadow(
              color: accent.withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, -4)),
        ],
      ),
      child: Row(
        children: <Widget>[
          for (final d in destinations)
            Expanded(
              child: _Chunk(
                destination: d,
                active: d.index == current,
                fill: d.index == current ? Colors.white : Colors.transparent,
                lip: d.index == current ? _lip(const Color(0xFFFFB84D)) : Colors.transparent,
                fg: d.index == current ? accent : Colors.white,
                lipWidth: d.index == current ? 4 : 0,
                onTap: () => onSelect(d.index),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = style ?? defaultStyle;
    if (st == ShlaNavStyle.chunky) return _chunky(context);
    if (st == ShlaNavStyle.block) return _block(context);
    final inset = MediaQuery.of(context).viewPadding.bottom;
    final surface = dark ? const Color(0xFF1F1A2E) : Colors.white;
    final line = dark ? const Color(0xFF3A3352) : FlatColors.border;
    final idle = dark ? const Color(0xFFB5AECB) : const Color(0xFF7A7090);
    final pill = dark ? const Color(0xFF3B3366) : const Color(0xFFEAE6FF);
    final on = dark ? const Color(0xFFB9AEFF) : accent;
    return Padding(
      padding: EdgeInsets.fromLTRB(14, 0, 14, 10 + inset),
      child: Container(
        height: 68,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: line, width: 2),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: (dark ? Colors.black : const Color(0xFF8A6A3A))
                  .withValues(alpha: dark ? 0.45 : 0.18),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: <Widget>[
            for (final d in destinations)
              Expanded(
                child: _NavItem(
                  destination: d,
                  active: d.index == current,
                  onColor: on,
                  idleColor: idle,
                  pillColor: pill,
                  onTap: () => onSelect(d.index),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.active,
    required this.onColor,
    required this.idleColor,
    required this.pillColor,
    required this.onTap,
  });

  final ShlaNavDestination destination;
  final bool active;
  final Color onColor;
  final Color idleColor;
  final Color pillColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? onColor : idleColor;
    return Semantics(
      selected: active,
      button: true,
      label: destination.label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 54,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? pillColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  active
                      ? (destination.activeIcon ?? destination.icon)
                      : destination.icon,
                  size: 26,
                  color: color,
                ),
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
                    height: 1.2,
                    fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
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
    this.lipWidth = 5,
  });

  final ShlaNavDestination destination;
  final bool active;
  final Color fill;
  final Color lip;
  final Color fg;
  final double lipWidth;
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
                border: lipWidth == 0
                    ? null
                    : Border(
                        bottom: BorderSide(
                            color: lip,
                            width: active && lipWidth == 5 ? 2 : lipWidth)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(destination.activeIcon ?? destination.icon,
                      size: 27, color: fg),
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
