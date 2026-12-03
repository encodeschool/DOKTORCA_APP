import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import '../core/theme.dart';

class GlassBottomBar extends StatelessWidget {
  static const double contentHeight = 70;
  static const double minimumBottomSpacing = 8;

  static double reservedHeight(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return contentHeight +
        (safeBottom > minimumBottomSpacing ? safeBottom : minimumBottomSpacing);
  }

  const GlassBottomBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: reservedHeight(context),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 0, 12, minimumBottomSpacing),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SizedBox(
              width: double.infinity,
              height: contentHeight,
              key: const ValueKey('glass-bottom-bar'),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.pine.withAlpha(24),
                      blurRadius: 22,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: scheme.surface.withAlpha(
                          scheme.brightness == Brightness.light ? 224 : 232,
                        ),
                        border: Border.all(
                          color: scheme.brightness == Brightness.light
                              ? Colors.white.withAlpha(220)
                              : Colors.white.withAlpha(38),
                        ),
                      ),
                      child: Row(
                        children: [
                          for (var index = 0;
                              index < destinations.length;
                              index++)
                            Expanded(
                              child: _DestinationButton(
                                destination: destinations[index],
                                selected: index == selectedIndex,
                                onTap: () => onDestinationSelected(index),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DestinationButton extends StatelessWidget {
  const _DestinationButton({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final NavigationDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = selected ? scheme.primary : scheme.onSurfaceVariant;
    final icon = selected && destination.selectedIcon != null
        ? destination.selectedIcon!
        : destination.icon;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Tooltip(
        message: destination.label,
        child: Semantics(
          button: true,
          selected: selected,
          label: destination.label,
          child: Material(
            color: selected ? scheme.primary.withAlpha(20) : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 58,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconTheme(
                      data: IconThemeData(size: 19, color: foreground),
                      child: icon,
                    ),
                    const SizedBox(height: 3),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(
                        destination.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 9.5,
                          height: 1,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
