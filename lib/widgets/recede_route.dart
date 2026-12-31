import 'package:flutter/material.dart';

/// A premium page transition: the route underneath recedes while the new
/// route rises with a soft fade. Works with the [RecedeOnPush] wrapper used by
/// the main shell so the transaction list visibly pushes back as a detail page
/// opens.
class RecedePageRoute<T> extends PageRouteBuilder<T> {
  RecedePageRoute({
    required WidgetBuilder builder,
    super.settings,
  }) : super(
          opaque: false,
          barrierColor: Colors.black.withValues(alpha: 0.20),
          barrierDismissible: false,
          transitionDuration: const Duration(milliseconds: 480),
          reverseTransitionDuration: const Duration(milliseconds: 380),
          pageBuilder: (context, animation, secondaryAnimation) => builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            final slide = Tween<Offset>(
              begin: const Offset(0, 0.075),
              end: Offset.zero,
            ).animate(curved);
            final scale = Tween<double>(begin: 0.965, end: 1.0).animate(curved);
            final fade = Tween<double>(begin: 0.0, end: 1.0).animate(
              CurvedAnimation(
                parent: animation,
                curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
              ),
            );
            return FadeTransition(
              opacity: fade,
              child: SlideTransition(
                position: slide,
                child: ScaleTransition(scale: scale, child: child),
              ),
            );
          },
        );
}

/// Wraps a route's content so it scales back and dims whenever another route
/// is pushed on top of it.
class RecedeOnPush extends StatelessWidget {
  final Widget child;
  const RecedeOnPush({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    final animation = route?.secondaryAnimation;
    if (animation == null) return child;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, wrapped) {
        final t = Curves.easeOutCubic.transform(animation.value.clamp(0.0, 1.0));
        return Transform.scale(
          scale: 1 - 0.055 * t,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30 * t),
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                if (wrapped != null) wrapped,
                if (t > 0)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ColoredBox(color: Colors.black.withValues(alpha: 0.42 * t)),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
