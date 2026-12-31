import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import 'app_theme.dart';

/// Soft, slowly drifting ambient light behind the glass surfaces.
class AmbientBackground extends StatefulWidget {
  final Widget child;
  const AmbientBackground({super.key, required this.child});

  @override
  State<AmbientBackground> createState() => _AmbientBackgroundState();
}

class _AmbientBackgroundState extends State<AmbientBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 26),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final ambientOn = context.select<AppState, bool>((s) => s.settings.ambient);
    final accent = context.select<AppState, int>((s) => s.settings.accent);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [Color(0xFF050811), Color(0xFF0A1224), Color(0xFF0E0A1E)]
                  : const [Color(0xFFF4F8FF), Color(0xFFE9F1FC), Color(0xFFF4EDFF)],
            ),
          ),
        ),
        if (ambientOn)
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => CustomPaint(
                painter: _AmbientPainter(
                  t: _controller.value,
                  dark: dark,
                  accent: Color(accent),
                ),
                size: Size.infinite,
              ),
            ),
          ),
        widget.child,
      ],
    );
  }
}

class _AmbientPainter extends CustomPainter {
  final double t;
  final bool dark;
  final Color accent;

  _AmbientPainter({required this.t, required this.dark, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final angle = t * math.pi * 2;
    final secondary = HSLColor.fromColor(accent)
        .withHue((HSLColor.fromColor(accent).hue + 52) % 360)
        .withLightness(0.62)
        .toColor();
    final tertiary = const Color(0xFF3D7BFF);

    _blob(
      canvas,
      Offset(w * (0.18 + 0.12 * math.sin(angle)), h * (0.16 + 0.06 * math.cos(angle * 0.8))),
      math.max(w, h) * 0.46,
      accent.withValues(alpha: dark ? 0.34 : 0.30),
    );
    _blob(
      canvas,
      Offset(w * (0.88 + 0.10 * math.cos(angle * 0.9)), h * (0.30 + 0.08 * math.sin(angle * 1.1))),
      math.max(w, h) * 0.42,
      secondary.withValues(alpha: dark ? 0.30 : 0.26),
    );
    _blob(
      canvas,
      Offset(w * (0.42 + 0.14 * math.cos(angle * 0.7 + 1.4)), h * (0.80 + 0.06 * math.sin(angle * 0.9 + 0.6))),
      math.max(w, h) * 0.52,
      tertiary.withValues(alpha: dark ? 0.20 : 0.16),
    );

    // Subtle grain-like star points for depth in dark mode.
    if (dark) {
      final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.07);
      for (var i = 0; i < 26; i++) {
        final dx = (i * 97.31) % w;
        final dy = (i * 53.77 + 19) % (h * 0.6);
        final r = (i % 3 == 0) ? 1.2 : 0.7;
        canvas.drawCircle(Offset(dx, dy), r, dotPaint);
      }
    }
  }

  void _blob(Canvas canvas, Offset center, double radius, Color color) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color, color.withValues(alpha: 0.0)],
        stops: const [0.0, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _AmbientPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.dark != dark || oldDelegate.accent != accent;
}

/// Scaffold that sits on top of the animated ambient background.
class AmbientScaffold extends StatelessWidget {
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final bool resizeToAvoidBottomInset;

  const AmbientScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.resizeToAvoidBottomInset = true,
  });

  @override
  Widget build(BuildContext context) {
    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: appBar,
        body: body,
        bottomNavigationBar: bottomNavigationBar,
        floatingActionButton: floatingActionButton,
        floatingActionButtonLocation: floatingActionButtonLocation,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      ),
    );
  }
}
