import 'dart:math' as math;
import 'package:flutter/material.dart';

/// An ultra-premium, theatrical studio splash screen inspired by Netflix.
///
/// Features:
/// 1. Theatrical Title Reveal:
///    Studio laser typewriter sequencing:
///    F -> FR -> FRE -> FREE -> FREE F -> FREE FL -> FREE FLI -> FREE FLIX
///    -> lens flare sweep -> deletes backward back to "F"
/// 2. Iconic Netflix "Ta-Dum" Ribbon Explosion:
///    The "F" monogram ignites with vertical chromatic light ribbons and anamorphic
///    rays that shoot toward the viewer as the camera flies through into the home screen.
class SmoothSplashScreen extends StatefulWidget {
  final VoidCallback? onComplete;
  final bool isInitialized;
  final bool isDark;

  const SmoothSplashScreen({
    super.key,
    this.onComplete,
    this.isInitialized = true,
    this.isDark = true,
  });

  @override
  State<SmoothSplashScreen> createState() => _SmoothSplashScreenState();
}

class _SmoothSplashScreenState extends State<SmoothSplashScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _forward = [
    'F',
    'FR',
    'FRE',
    'FREE',
    'FREE F',
    'FREE FL',
    'FREE FLI',
    'FREE FLIX',
  ];

  static const List<String> _backward = [
    'FREE FLIX',
    'FREE FLI',
    'FREE FL',
    'FREE F',
    'FREE',
    'FRE',
    'FR',
    'F',
  ];

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2300),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onComplete?.call();
      }
    });

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _getText(double progress) {
    if (progress < 0.38) {
      final step = ((progress / 0.38) * _forward.length)
          .floor()
          .clamp(0, _forward.length - 1);
      return _forward[step];
    } else if (progress < 0.52) {
      return 'FREE FLIX';
    } else if (progress < 0.72) {
      final norm = (progress - 0.52) / (0.72 - 0.52);
      final step = (norm * _backward.length)
          .floor()
          .clamp(0, _backward.length - 1);
      return _backward[step];
    } else {
      return 'F';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    const netflixRed = Color(0xFFE50914);
    final bgColor = isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final progress = _controller.value;
          final text = _getText(progress);

          // Zoom parameters (starts at 0.74, fly-through finishes at 1.0)
          final isZooming = progress >= 0.74;
          final zoomNorm = isZooming
              ? ((progress - 0.74) / 0.26).clamp(0.0, 1.0)
              : 0.0;

          final zoomCurve = const Cubic(0.2, 0.0, 0.05, 1.0).transform(zoomNorm);
          final scale = 1.0 + zoomCurve * 8.5;

          // Dissolve into home screen near the end of the fly-through
          final opacity = (progress < 0.88)
              ? 1.0
              : (1.0 - Curves.easeIn.transform((progress - 0.88) / 0.12)).clamp(0.0, 1.0);

          return Opacity(
            opacity: opacity,
            child: DecoratedBox(
              decoration: BoxDecoration(color: bgColor),
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _TheatricalSplashPainter(
                    progress: progress,
                    zoomProgress: zoomNorm,
                    isZooming: isZooming,
                    isDark: isDark,
                  ),
                  child: Center(
                    child: Transform.scale(
                      scale: isZooming ? scale : 1.0,
                      child: isZooming
                          ? _buildMonogramF(netflixRed, zoomNorm)
                          : _buildTheatricalTypewriter(text, netflixRed, isDark, progress),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Builds the theatrical studio wordmark with laser cursor
  Widget _buildTheatricalTypewriter(
    String text,
    Color red,
    bool isDark,
    double progress,
  ) {
    if (text == 'F') {
      return Text(
        'F',
        style: TextStyle(
          fontFamily: 'Outfit',
          fontSize: 110,
          fontWeight: FontWeight.w900,
          color: red,
          height: 1.0,
          letterSpacing: -1.0,
          decoration: TextDecoration.none,
          shadows: [
            Shadow(
              color: red.withValues(alpha: 0.5),
              blurRadius: 20,
            ),
          ],
        ),
      );
    }

    final bool hasSpace = text.contains(' ');
    String firstPart = text;
    String? secondPart;

    if (hasSpace) {
      final parts = text.split(' ');
      firstPart = parts[0];
      secondPart = parts.length > 1 ? parts[1] : '';
    }

    // Laser cursor blink rate
    final cursorVisible = (progress * 20).floor() % 2 == 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          firstPart,
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: 42,
            fontWeight: FontWeight.w900,
            letterSpacing: 4.0,
            color: isDark ? const Color(0xFFF5F5F7) : const Color(0xFF11141A),
            height: 1.0,
            decoration: TextDecoration.none,
            shadows: [
              if (isDark)
                Shadow(
                  color: Colors.white.withValues(alpha: 0.25),
                  blurRadius: 14,
                ),
            ],
          ),
        ),
        if (secondPart != null) ...[
          const SizedBox(width: 8),
          Text(
            secondPart,
            style: TextStyle(
              fontFamily: 'Outfit',
              fontSize: 42,
              fontWeight: FontWeight.w900,
              letterSpacing: 4.0,
              color: red,
              height: 1.0,
              decoration: TextDecoration.none,
              shadows: [
                Shadow(
                  color: red.withValues(alpha: 0.6),
                  blurRadius: 16,
                ),
              ],
            ),
          ),
        ],
        // Cinematic laser beam cursor
        AnimatedOpacity(
          opacity: cursorVisible ? 1.0 : 0.2,
          duration: const Duration(milliseconds: 60),
          child: Container(
            width: 3.5,
            height: 38,
            margin: const EdgeInsets.only(left: 4),
            decoration: BoxDecoration(
              color: red,
              borderRadius: BorderRadius.circular(2),
              boxShadow: [
                BoxShadow(
                  color: red.withValues(alpha: 0.8),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Builds the Netflix-style dimensional monogram F
  Widget _buildMonogramF(Color red, double zoomNorm) {
    return Container(
      width: 120,
      height: 120,
      alignment: Alignment.center,
      child: Text(
        'F',
        style: TextStyle(
          fontFamily: 'Outfit',
          fontSize: 120,
          fontWeight: FontWeight.w900,
          color: red,
          height: 1.0,
          letterSpacing: -2.0,
          decoration: TextDecoration.none,
          shadows: [
            Shadow(
              color: red.withValues(alpha: (0.8 - zoomNorm * 0.4).clamp(0.0, 1.0)),
              blurRadius: 24,
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom painter for the theatrical light ribbons, anamorphic flare, and rays
class _TheatricalSplashPainter extends CustomPainter {
  final double progress;
  final double zoomProgress;
  final bool isZooming;
  final bool isDark;

  _TheatricalSplashPainter({
    required this.progress,
    required this.zoomProgress,
    required this.isZooming,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);

    if (!isDark) return;

    // 1. Ambient bottom horizon red glow (cinematic theater ambiance)
    final horizonPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, 0.4),
        radius: 1.1,
        colors: [
          const Color(0xFFE50914).withValues(alpha: 0.18),
          const Color(0xFF881337).withValues(alpha: 0.08),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), horizonPaint);

    // 2. Chromatic spectrum rays during the zoom-in explosion (The Netflix "Ta-Dum" ribbons)
    if (isZooming && zoomProgress > 0.02) {
      final rayCount = 16;
      final maxRadius = math.max(w, h) * (1.2 + zoomProgress * 1.5);
      final rayOpacity = (1.0 - zoomProgress * 0.85).clamp(0.0, 1.0);

      final ribbonColors = [
        const Color(0xFFE50914), // Netflix Red
        const Color(0xFFFF2A54), // Electric Ruby
        const Color(0xFF9333EA), // Purple
        const Color(0xFFB91C1C), // Deep Crimson
        const Color(0xFFF43F5E), // Coral
        const Color(0xFF7C3AED), // Violet
      ];

      for (int i = 0; i < rayCount; i++) {
        final angle = (i * 2 * math.pi / rayCount) + (zoomProgress * 0.3);
        final color = ribbonColors[i % ribbonColors.length];

        final rayPaint = Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: 0.45 * rayOpacity),
              color.withValues(alpha: 0.15 * rayOpacity),
              Colors.transparent,
            ],
            stops: const [0.0, 0.6, 1.0],
          ).createShader(Rect.fromCircle(center: center, radius: maxRadius))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 24.0 * (1.0 + zoomProgress * 2.0)
          ..blendMode = BlendMode.screen;

        final target = Offset(
          center.dx + math.cos(angle) * maxRadius,
          center.dy + math.sin(angle) * maxRadius,
        );

        canvas.drawLine(center, target, rayPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TheatricalSplashPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.zoomProgress != zoomProgress ||
        oldDelegate.isZooming != isZooming;
  }
}
