import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Marks a subtree as living inside a floating stack sheet so pages can drop
/// the full-screen ambient background and sit on plain paper instead.
class SheetSurface extends InheritedWidget {
  final bool active;

  const SheetSurface({super.key, this.active = true, required super.child});

  static bool of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<SheetSurface>()?.active ?? false;
  }

  @override
  bool updateShouldNotify(SheetSurface oldWidget) => active != oldWidget.active;
}

/// A premium page transition: the route underneath recedes while the new
/// route rises with a soft fade. Works with the [RecedeOnPush] wrapper used by
/// the main shell so the transaction list visibly pushes back as a detail page
/// opens.
class RecedePageRoute<T> extends PageRouteBuilder<T> {
  /// When [stack] is true the page is presented as a bottom-anchored sheet:
  /// rounded top corners, a drag handle, a dimmed tap-to-close barrier and
  /// swipe-down-to-close, while the route underneath recedes via [RecedeOnPush].
  final bool stack;

  RecedePageRoute({
    required WidgetBuilder builder,
    this.stack = false,
    super.settings,
  }) : super(
          opaque: false,
          barrierColor: Colors.black.withValues(alpha: stack ? 0.44 : 0.20),
          barrierDismissible: stack,
          transitionDuration: Duration(milliseconds: stack ? 420 : 480),
          reverseTransitionDuration: Duration(milliseconds: stack ? 320 : 380),
          pageBuilder: (context, animation, secondaryAnimation) => builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            // Pushing and popping use different motion so both directions feel
            // natural. On push the new page rises slightly, scales up and fades
            // in. On pop the outgoing page keeps its full size (no shrinking),
            // glides down a little and dissolves while the page underneath
            // recedes back into place.
            final isReverse = animation.status == AnimationStatus.reverse;
            final curve = isReverse
                ? Curves.easeInOutCubic
                : (stack ? Curves.easeOutQuint : Curves.easeOutCubic);
            final slide = animation
                .drive(CurveTween(curve: curve))
                .drive(Tween<Offset>(
                  begin: Offset(0, isReverse ? (stack ? 0.10 : 0.10) : (stack ? 0.16 : 0.075)),
                  end: Offset.zero,
                ));
            final scale = (isReverse || stack)
                ? const AlwaysStoppedAnimation<double>(1.0)
                : animation
                    .drive(CurveTween(curve: curve))
                    .drive(Tween<double>(begin: 0.965, end: 1.0));
            final fade = animation.drive(
              CurveTween(
                curve: Interval(
                  0.0,
                  isReverse ? 0.72 : (stack ? 0.42 : 0.55),
                  curve: Curves.easeOut,
                ),
              ),
            );
            final content = stack ? _buildFloatingCard(context, child) : child;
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = dark ? MoneeColors.bgDark : MoneeColors.bgLight;
    final handleColor = dark ? Colors.white.withValues(alpha: 0.22) : const Color(0xFF17191C).withValues(alpha: 0.18);
    const radius = BorderRadius.vertical(top: Radius.circular(30));
    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.48 : 0.22),
            blurRadius: 36,
            offset: const Offset(0, -10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: ColoredBox(
          color: sheetBg,
          child: Column(
            children: [
              SizedBox(
                height: 22,
                child: Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: handleColor,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: SheetSurface(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    removeLeft: true,
                    removeRight: true,
                    child: child,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(
        top: media.padding.top + 16,
        left: media.padding.left,
        right: media.padding.right,
      ),
      child: _FloatingSheetFrame(child: card),
    );
  }
}

/// Lets a sheet be dragged down by its handle (or any non-scrollable area) to
/// close. Scrollable content keeps ownership of vertical drags, so scrolling
/// the form never fights the sheet.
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
      _drag = (_drag + details.delta.dy).clamp(0.0, 320.0);
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_drag > 104 || velocity > 760) {
      // Keep the dragged offset while the route animates away so the sheet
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
