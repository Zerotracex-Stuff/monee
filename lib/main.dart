import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'data/app_state.dart';
import 'screens/lock_screen.dart';
import 'screens/onboarding_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/monee_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  final state = AppState();
  await state.init();
  runApp(
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: const MoneeApp(),
    ),
  );
}

class MoneeApp extends StatelessWidget {
  const MoneeApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeMode = context.select<AppState, String>((s) => s.settings.themeMode);
    final mode = switch (themeMode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return MaterialApp(
      title: 'Monee',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: const _RootGate(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final scale = media.textScaler.scale(1).clamp(1.0, 1.22).toDouble();
        final wrapped = MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(scale)),
          child: _LockGate(child: child ?? const SizedBox.shrink()),
        );
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            statusBarBrightness: dark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          ),
          child: wrapped,
        );
      },
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final onboardingDone = context.select<AppState, bool>((s) => s.settings.onboardingDone);
    final Widget screen = onboardingDone ? const MoneeShell() : const OnboardingScreen();
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 520),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.985, end: 1.0).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey<bool>(onboardingDone),
        child: screen,
      ),
    );
  }
}

/// Keeps the lock screen above every route, dialog and sheet so sensitive data
/// can never peek through when the app is locked.
class _LockGate extends StatelessWidget {
  final Widget child;
  const _LockGate({required this.child});

  @override
  Widget build(BuildContext context) {
    final locked = context.select<AppState, bool>(
      (s) => s.settings.onboardingDone && s.settings.pinEnabled && !s.unlocked,
    );
    if (!locked) return child;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        const Positioned.fill(child: LockScreen()),
      ],
    );
  }
}
