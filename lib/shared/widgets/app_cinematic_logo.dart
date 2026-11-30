import 'package:flutter/material.dart';

/// The official application branding:
/// Just "F" written in pure Netflix Red on a pure AMOLED black background.
class AppCinematicLogo extends StatelessWidget {
  /// The size of the logo emblem (width and height).
  final double size;

  /// Whether to display the text label alongside/beneath the emblem.
  final bool showWordmark;

  /// Whether the wordmark should be positioned horizontally next to the emblem,
  /// or vertically beneath it.
  final bool horizontal;

  /// Scale multiplier for the emblem.
  final double scale;

  /// Optional forced dark mode override. If null, reads from theme.
  final bool? isDarkOverride;

  const AppCinematicLogo({
    super.key,
    this.size = 64,
    this.showWordmark = false,
    this.horizontal = true,
    this.scale = 1.0,
    this.isDarkOverride,
    double shimmerProgress = 0.0,
    Color? primaryColor,
    Color? secondaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = isDarkOverride ?? (theme.brightness == Brightness.dark);
    const redColor = Color(0xFFE50914);

    final emblemWidget = Transform.scale(
      scale: scale,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF000000) : Colors.white,
          borderRadius: BorderRadius.circular(size * 0.22),
          border: Border.all(
            color: isDark
                ? const Color(0xFF222222)
                : const Color(0xFFE0E0E0),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? redColor.withValues(alpha: 0.18)
                  : Colors.black12,
              blurRadius: 10,
              spreadRadius: 1,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          'F',
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: size * 0.68,
            fontWeight: FontWeight.w900,
            color: redColor,
            height: 1.0,
            letterSpacing: -0.5,
          ),
        ),
      ),
    );

    if (!showWordmark) {
      return emblemWidget;
    }

    final wordmarkWidget = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'Free',
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: size * 0.52,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
            color: isDark ? Colors.white : const Color(0xFF11141A),
            height: 1.1,
          ),
        ),
        Text(
          'Flix',
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: size * 0.52,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
            color: redColor,
            height: 1.1,
          ),
        ),
      ],
    );

    if (horizontal) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          emblemWidget,
          SizedBox(width: size * 0.28),
          wordmarkWidget,
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        emblemWidget,
        SizedBox(height: size * 0.24),
        wordmarkWidget,
      ],
    );
  }
}
