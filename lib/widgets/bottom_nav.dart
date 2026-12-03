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
  });

  static const Color accent = Color(0xFF6C5CE7);

  /// Space the bar takes at the bottom of the screen (8 + 56 + 8 + inset).
  /// Screens under the bar reserve this plus a little air.
  static double reserve(BuildContext context) =>
      72 + MediaQuery.of(context).viewPadding.bottom;

  final List<ShlaNavDestination> destinations;
  final int current;
  final ValueChanged<int> onSelect;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewPadding.bottom;
    final surface = dark ? const Color(0xFF1F1A2E) : Colors.white;
    final line = dark ? const Color(0xFF3A3352) : FlatColors.border;
    final idle = dark ? const Color(0xFFB5AECB) : const Color(0xFF7A7090);
    final pill = dark ? const Color(0xFF3B3366) : const Color(0xFFEAE6FF);
    final on = dark ? const Color(0xFFB9AEFF) : accent;
    return Container(
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: line, width: 1.5)),
      ),
      padding: EdgeInsets.fromLTRB(4, 8, 4, 8 + inset),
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
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 52,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? pillColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  active
                      ? (destination.activeIcon ?? destination.icon)
                      : destination.icon,
                  size: 24,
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
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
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
