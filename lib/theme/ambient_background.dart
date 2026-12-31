import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import 'app_theme.dart';

/// The quiet surface the whole app sits on.
///
/// Previously this was a 26-second looping blob animation repainted on every
/// frame, which kept the GPU busy under every scrolling list. The background is
/// now static: one tinted neutral ramp, with an optional soft paper falloff
/// when the ambient setting is on. Nothing here triggers a repaint.
class AmbientBackground extends StatelessWidget {
  final Widget child;
  const AmbientBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final ambientOn = context.select<AppState, bool>((s) => s.settings.ambient);
    final base = dark ? MoneeColors.bgDark : MoneeColors.bgLight;
    return ColoredBox(
      color: base,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (ambientOn)
            RepaintBoundary(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: dark
                        ? const [Color(0xFF15181B), Color(0xFF0F1113), Color(0xFF0D0F11)]
                        : const [Color(0xFFF8F7F3), Color(0xFFF5F4F0), Color(0xFFF1EFEA)],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// Scaffold that sits on the shared background.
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
