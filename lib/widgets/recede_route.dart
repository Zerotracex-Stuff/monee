import 'package:flutter/material.dart';

/// A premium page transition: the route underneath recedes while the new
/// route rises with a soft fade. Works with the [RecedeOnPush] wrapper used by
/// the main shell so the transaction list visibly pushes back as a detail page
/// opens.
class RecedePageRoute<T> extends PageRouteBuilder<T> {
  /// When [stack] is true the route is presented as a floating, closable
  /// sheet: a rounded card inset from every edge with a drag handle, a dimmed
  /// tap-to-close barrier and swipe-down-to-close, while the route underneath
  /// recedes via [RecedeOnPush].
  final bool stack;

  RecedePageRoute({
    required WidgetBuilder builder,
    this.stack = false,
    super.settings,
  }) : super(
          opaque: false,
          barrierColor: Colors.black.withValues(alpha: stack ? 0.34 : 0.20),
          barrierDismissible: stack,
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
              content = _buildFloatingCard(context, child);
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

  static Widget _buildFloatingCard(BuildContext context, Widget child) {
    final media = MediaQuery.of(context);
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(30);
    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            Positioned(
              top: 8,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.34),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        10 + media.padding.left,
        media.padding.top + 26,
        10 + media.padding.right,
        media.padding.bottom + 10,
      ),
      child: MediaQuery.removePadding(
        context: context,
        removeTop: true,
        removeBottom: true,
        removeLeft: true,
        removeRight: true,
        child: _FloatingSheetFrame(child: card),
      ),
    );
  }
}

/// Lets a floating sheet be dragged down to close. Drags on the sheet's
/// header (and anywhere that is not a scrollable) move the card with the
/// finger; passing a threshold or flicking down pops the route.
class _FloatingSheetFrame extends StatefulWidget {
  final Widget child;
  const _FloatingSheetFrame({required this.child});

  @override
  State<_FloatingSheetFrame> createState() => _FloatingSheetFrameState();
}

class _FloatingSheetFrameState extends State<_FloatingSheetFrame> {
  double _drag = 0;
  bool _dragging = false;

  void _onDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dragging = true;
      _drag = (_drag + details.delta.dy).clamp(0.0, 280.0);
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_drag > 96 || velocity > 700) {
      // Keep the dragged offset while the route animates away so the card
      // continues from the user's finger instead of jumping back up first.
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _dragging = false;
      _drag = 0;
    });
  }

  void _onDragCancel() {
    if (_drag == 0 && !_dragging) return;
    setState(() {
      _dragging = false;
      _drag = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: _onDragUpdate,
      onVerticalDragEnd: _onDragEnd,
      onVerticalDragCancel: _onDragCancel,
      child: AnimatedSlide(
        offset: Offset(0, _drag / height),
        duration: _dragging ? Duration.zero : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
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
