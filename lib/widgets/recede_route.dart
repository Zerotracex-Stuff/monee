import 'package:flutter/material.dart';

/// A premium page transition: the route underneath recedes while the new
/// route rises with a soft fade. Works with the [RecedeOnPush] wrapper used by
/// the main shell so the transaction list visibly pushes back as a detail page
/// opens.
class RecedePageRoute<T> extends PageRouteBuilder<T> {
  /// When [stack] is true the incoming page becomes a rounded card inset from
  /// the top edge, so the receding page underneath stays visible around it —
  /// the stacked-card effect used when adding a transaction.
  final bool stack;

  RecedePageRoute({
    required WidgetBuilder builder,
    this.stack = false,
    super.settings,
  }) : super(
          opaque: false,
          barrierColor: Colors.black.withValues(alpha: 0.20),
          barrierDismissible: false,
          transitionDuration: const Duration(milliseconds: 480),
          reverseTransitionDuration: const Duration(milliseconds: 380),
          pageBuilder: (context, animation, secondaryAnimation) => builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            // Pushing and popping use different motion so both directions feel
            // natural. On push the new page rises slightly, scales up and fades
            // in. On pop the outgoing page keeps its full size (no shrinking),
            // glides down a little and dissolves while the page underneath
            // recedes back into place.
            final isReverse = animation.status == AnimationStatus.reverse;
            final curve = isReverse ? Curves.easeInOutCubic : Curves.easeOutCubic;
            final slide = animation
                .drive(CurveTween(curve: curve))
                .drive(Tween<Offset>(
                  begin: Offset(0, isReverse ? 0.10 : (stack ? 0.055 : 0.075)),
                  end: Offset.zero,
                ));
            final scale = isReverse
                ? const AlwaysStoppedAnimation<double>(1.0)
                : animation
                    .drive(CurveTween(curve: curve))
                    .drive(Tween<double>(begin: 0.965, end: 1.0));
            final fade = animation.drive(
              CurveTween(
                curve: Interval(
                  0.0,
                  isReverse ? 0.72 : 0.55,
                  curve: Curves.easeOut,
                ),
              ),
            );
            Widget content = child;
            if (stack) {
              final topInset = MediaQuery.paddingOf(context).top;
              content = Padding(
                padding: EdgeInsets.only(top: topInset > 0 ? 10 : 12),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
                  child: child,
                ),
              );
            }
            return FadeTransition(
              opacity: fade,
              child: SlideTransition(
                position: slide,
                child: ScaleTransition(scale: scale, child: content),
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
        final v = animation.value.clamp(0.0, 1.0);
        // Ease out when receding on push, ease in-out when returning on pop so
        // the page underneath expands back evenly instead of snapping late.
        final t = animation.status == AnimationStatus.reverse
            ? Curves.easeInOutCubic.transform(v)
            : Curves.easeOutCubic.transform(v);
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
