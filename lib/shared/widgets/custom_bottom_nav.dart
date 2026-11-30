import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:freeflix/l10n/generated/app_localizations.dart';

import '../focus/app_focus.dart';
import 'matte_glass_pill.dart';

/// An ultra-premium, studio-grade bottom navigation dock inspired by
/// top-tier streaming platforms (Netflix, Apple TV+).
///
/// Features:
/// - Crisp typography labels with optical kerning under each icon
/// - Gliding top active neon indicator that tracks the current destination
/// - Seamless icon state transitions with micro-scale bounce
/// - Frosted glass acrylic depth with subtle specular highlight
/// - Full WCAG contrast adherence and TV/keyboard D-pad focus indicators
class CustomBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final void Function(int) onTap;

  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const double height = 68;

  /// The dock's offset from the screen bottom.
  static double bottomInsetFor(BuildContext context) =>
      math.max(MediaQuery.viewPaddingOf(context).bottom - 8, 12);

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final destinations = <_BottomNavDestination>[
      _BottomNavDestination(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
        label: localizations.home,
      ),
      _BottomNavDestination(
        icon: Icons.search_rounded,
        selectedIcon: Icons.search_rounded,
        label: localizations.search,
      ),
      _BottomNavDestination(
        icon: Icons.explore_outlined,
        selectedIcon: Icons.explore_rounded,
        label: localizations.explore,
      ),
      _BottomNavDestination(
        icon: Icons.video_library_outlined,
        selectedIcon: Icons.video_library_rounded,
        label: localizations.library,
      ),
      _BottomNavDestination(
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings_rounded,
        label: localizations.settings,
      ),
    ];

    final colorScheme = Theme.of(context).colorScheme;
    final tabCount = destinations.length;

    final tabs = <Widget>[
      for (final (i, d) in destinations.indexed)
        Expanded(
          child: _NavTabCell(
            destination: d,
            isSelected: i == currentIndex,
            onTap: () {
              HapticFeedback.selectionClick();
              onTap(i);
            },
          ),
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final fullWidth = constraints.maxWidth.clamp(0.0, 440.0);
        final tabWidth = fullWidth / tabCount;
        final clampedIndex = currentIndex.clamp(0, tabCount - 1);

        return Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: SizedBox(
            width: fullWidth,
            height: height,
            child: MatteGlassPill(
              surfaceColor: colorScheme.surface.withValues(alpha: 0.8),
              child: Material(
                type: MaterialType.transparency,
                child: Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    // Top hairline specular glass reflection
                    Positioned(
                      top: 0,
                      left: 20,
                      right: 20,
                      height: 1.0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.white.withValues(alpha: 0.18),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Gliding top neon indicator bar that tracks the active tab
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      top: 0,
                      left: clampedIndex * tabWidth + (tabWidth - 28) / 2,
                      width: 28,
                      height: 3,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xFFE50914),
                          borderRadius: BorderRadius.circular(2),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x99E50914),
                              blurRadius: 8,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Interactive Tab cells (Icon + Label)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: tabs,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NavTabCell extends StatefulWidget {
  final _BottomNavDestination destination;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavTabCell({
    required this.destination,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_NavTabCell> createState() => _NavTabCellState();
}

class _NavTabCellState extends State<_NavTabCell> {
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const netflixRed = Color(0xFFE50914);

    final activeColor = netflixRed;
    final inactiveColor = isDark
        ? const Color(0xFF8E95A5)
        : colorScheme.onSurfaceVariant;

    final activeTextColor = isDark ? Colors.white : const Color(0xFF11141A);
    final inactiveTextColor = isDark
        ? const Color(0xFF757D8A)
        : colorScheme.onSurfaceVariant.withValues(alpha: 0.8);

    return Semantics(
      button: true,
      selected: widget.isSelected,
      label: widget.destination.label,
      child: Tooltip(
        message: widget.destination.label,
        child: AnimatedContainer(
          duration: AppFocus.duration,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: AppFocus.border(
              context,
              focused: showFocusIndicator(context, _isFocused),
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(26),
            focusColor: Colors.transparent,
            hoverColor: netflixRed.withValues(alpha: 0.08),
            splashFactory: NoSplash.splashFactory,
            onFocusChange: (focused) => setState(() => _isFocused = focused),
            onTap: widget.onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 4),
                // Icon with subtle scale feedback on selection
                AnimatedScale(
                  scale: widget.isSelected ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  child: Icon(
                    widget.isSelected
                        ? widget.destination.selectedIcon
                        : widget.destination.icon,
                    color: widget.isSelected ? activeColor : inactiveColor,
                    size: 22,
                  ),
                ),
                const SizedBox(height: 3),
                // Crisp studio label underneath
                Text(
                  widget.destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 10.5,
                    fontWeight: widget.isSelected
                        ? FontWeight.w700
                        : FontWeight.w500,
                    letterSpacing: 0.2,
                    color: widget.isSelected
                        ? activeTextColor
                        : inactiveTextColor,
                  ),
                ),
                const SizedBox(height: 2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavDestination {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const _BottomNavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}
