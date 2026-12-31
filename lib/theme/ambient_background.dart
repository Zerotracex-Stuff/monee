import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../widgets/recede_route.dart';
import 'app_theme.dart';

/// Soft, slowly drifting ambient light behind the translucent surfaces.
///
/// The first version repainted a full-screen [CustomPaint] at 60fps forever,
/// which was one of the main lag sources. This version keeps the same look but:
///  - repaints only its own [RepaintBoundary] layer, never the content above;
///  - caps itself at ~12fps (the drift is slow, so this is visually identical);
///  - stops entirely when the ambient setting is off, when the app is in the
///    background, or when [TickerMode] is disabled.
class AmbientBackground extends StatefulWidget {
  final Widget child;
  const AmbientBackground({super.key, required this.child});

  @override
  State<AmbientBackground> createState() => _AmbientBackgroundState();
}

class _AmbientBackgroundState extends State<AmbientBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _frameStep = Duration(milliseconds: 80); // ~12.5 fps

  late final AnimationController _controller;
  Duration _lastFrame = Duration.zero;
  double _t = 0;
  bool _appActive = true;
  bool _ambientOn = true;
  bool _tickerOn = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 34),
    )..addListener(_onTick);
  }

  void _sync() {
    final run = _ambientOn && _tickerOn && _appActive;
    if (run && !_controller.isAnimating) {
      _lastFrame = Duration.zero;
      _controller.repeat();
    } else if (!run && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // `select` is build-only in provider; a plain listened lookup is the
    // supported way to read the setting when dependencies change.
    _ambientOn = Provider.of<AppState>(context).settings.ambient;
    _tickerOn = TickerMode.of(context);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _sync();
  }

  void _onTick() {
    final elapsed = _controller.lastElapsedDuration;
    if (elapsed == null) return;
    if (_lastFrame != Duration.zero && elapsed - _lastFrame < _frameStep) return;
    _lastFrame = elapsed;
    _t = _controller.value;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final ambientOn = context.select<AppState, bool>((s) => s.settings.ambient);
    final accent = context.select<AppState, int>((s) => s.settings.accent);
    final base = dark ? MoneeColors.bgDark : MoneeColors.bgLight;
    return ColoredBox(
      color: base,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (ambientOn)
            RepaintBoundary(
              child: CustomPaint(
                painter: _AmbientPainter(
                  t: _controller.isAnimating ? _t : 0.0,
                  dark: dark,
                  accent: Color(accent),
                ),
                size: Size.infinite,
              ),
            ),
          widget.child,
        ],
      ),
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
    final span = math.max(w, h);
    final angle = t * math.pi * 2;
    final accentHsl = HSLColor.fromColor(accent);
    final secondary = accentHsl
        .withHue((accentHsl.hue + 48) % 360)
        .withSaturation((accentHsl.saturation * 0.75).clamp(0.0, 1.0))
        .withLightness(0.62)
        .toColor();

    // Soft neutral paper light in the upper corner, then the accent blooms.
    _blob(
      canvas,
      Offset(w * (0.18 + 0.10 * math.sin(angle)), h * (0.16 + 0.05 * math.cos(angle * 0.8))),
      span * 0.52,
      accent.withValues(alpha: dark ? 0.30 : 0.24),
    );
    _blob(
      canvas,
      Offset(w * (0.88 + 0.09 * math.cos(angle * 0.9)), h * (0.32 + 0.07 * math.sin(angle * 1.1))),
      span * 0.46,
      secondary.withValues(alpha: dark ? 0.24 : 0.20),
    );
    _blob(
      canvas,
      Offset(w * (0.40 + 0.12 * math.cos(angle * 0.7 + 1.4)), h * (0.82 + 0.05 * math.sin(angle * 0.9 + 0.6))),
      span * 0.50,
      const Color(0xFF9FB6D9).withValues(alpha: dark ? 0.14 : 0.18),
    );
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

/// Scaffold that sits on top of the shared background.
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
    final scaffold = Scaffold(
      backgroundColor: Colors.transparent,
      appBar: appBar,
      body: body,
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
    );
    // Stack sheets sit on plain paper: no ambient light behind the sheet's
    // own cards, so the form stays quiet and the layers never look nested.
    if (SheetSurface.of(context)) {
      final bg = context.isDark ? MoneeColors.bgDark : MoneeColors.bgLight;
      return ColoredBox(color: bg, child: scaffold);
    }
    return AmbientBackground(child: scaffold);
  }
}
