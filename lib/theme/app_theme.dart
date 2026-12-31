import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Central haptic feedback helper. Respects the in-app haptics setting.
class Haptics {
  static bool enabled = true;

  static void tap() {
    if (enabled) HapticFeedback.selectionClick();
  }

  static void light() {
    if (enabled) HapticFeedback.lightImpact();
  }

  static void medium() {
    if (enabled) HapticFeedback.mediumImpact();
  }

  static void heavy() {
    if (enabled) HapticFeedback.heavyImpact();
  }

  static void success() {
    if (enabled) HapticFeedback.mediumImpact();
  }

  static void error() {
    if (enabled) HapticFeedback.vibrate();
  }
}

/// 8-point spacing grid.
class Space {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 40;
  static const double xxxl = 48;
  static const double huge = 64;
}

class Radii {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 20;
  static const double xl = 24;
  static const double pill = 999;
}

/// Monee palette: a quiet ink-on-paper ramp, one accent (mint), and muted
/// semantic hues that only carry meaning inside charts and labels.
class MoneeColors {
  // Accent
  static const Color mint = Color(0xFF4FD8B8);
  static const Color mintDeep = Color(0xFF0B7F6B);

  // Supporting chart hues, toned to sit on the neutral ramp.
  static const Color indigo = Color(0xFF6E79D6);
  static const Color pink = Color(0xFFD27A9E);
  static const Color amber = Color(0xFFD49A3F);
  static const Color coral = Color(0xFFC45A52);
  static const Color sky = Color(0xFF4C8FBF);
  static const Color slate = Color(0xFF7C858F);

  // Neutral ramp — warm paper (light) and graphite ink (dark).
  static const Color bgDark = Color(0xFF0F1113);
  static const Color surfaceDark = Color(0xFF171A1D);
  static const Color surfaceDarkRaised = Color(0xFF1E2226);
  static const Color bgLight = Color(0xFFF5F4F0);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceLightMuted = Color(0xFFEFEEE9);

  static const Color inkLight = Color(0xFF17191C);
  static const Color inkSecondaryLight = Color(0xFF5B6068);
  static const Color inkMutedLight = Color(0xFF8A8F96);
  static const Color inkDark = Color(0xFFF3F1EC);
  static const Color inkSecondaryDark = Color(0xFFA6ABB1);
  static const Color inkMutedDark = Color(0xFF7B8188);

  /// Deep ink card used for the balance moment on both themes.
  static const Color heroInk = Color(0xFF16191C);
  static const Color heroInkRaised = Color(0xFF202428);
  static const Color heroInkText = Color(0xFFF5F3EE);

  static const List<Color> accentChoices = [
    Color(0xFF4FD8B8),
    Color(0xFF0B7F6B),
    Color(0xFF6E79D6),
    Color(0xFF4C8FBF),
    Color(0xFFD27A9E),
    Color(0xFFD49A3F),
  ];

  static const List<Color> palette = [
    Color(0xFF3FA98E),
    Color(0xFF6E79D6),
    Color(0xFF4C8FBF),
    Color(0xFFD27A9E),
    Color(0xFFD49A3F),
    Color(0xFFC45A52),
    Color(0xFFB8862E),
    Color(0xFF5D9E6A),
    Color(0xFF5C86C9),
    Color(0xFF8E7CC3),
    Color(0xFFC46E93),
    Color(0xFF3F8FA6),
    Color(0xFF7C858F),
    Color(0xFFA8815C),
  ];

  static final List<LinearGradient> gradients = [
    for (final c in palette) LinearGradient(colors: [c, c]),
  ];

  /// Flat single-tone fill. Kept as a function so existing call sites stay
  /// source-compatible while the chrome stays quiet.
  static LinearGradient primaryGradient(int accent) {
    final base = Color(accent);
    return LinearGradient(colors: [base, base]);
  }

  static LinearGradient glassGradient(BuildContext context, {double strength = 1}) {
    final c = surfaceOf(context);
    return LinearGradient(colors: [c, c]);
  }

  static Color surfaceOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? surfaceDark : surfaceLight;
}

extension ThemeCtx on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get texts => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// Surface colour matching the current brightness.
  Color get surface => colors.surface;

  /// Hairline border colour from the neutral ramp.
  Color get hairline =>
      isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFF17191C).withValues(alpha: 0.08);

  /// Quiet raised surface used for cards.
  Color get softSurface => isDark ? MoneeColors.surfaceDarkRaised : MoneeColors.surfaceLight;

  /// Muted recessed surface used for insets and wells.
  Color get mutedSurface => isDark ? const Color(0xFF131618) : MoneeColors.surfaceLightMuted;

  /// Standard card hairline border.
  BorderSide get cardBorder => BorderSide(color: hairline, width: 1);

  double get bottomInset => MediaQuery.paddingOf(this).bottom;
  double get topInset => MediaQuery.paddingOf(this).top;
}

class AppTheme {
  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? MoneeColors.bgDark : MoneeColors.bgLight;
    final surface = isDark ? MoneeColors.surfaceDark : MoneeColors.surfaceLight;
    final raised = isDark ? MoneeColors.surfaceDarkRaised : MoneeColors.surfaceLightMuted;
    final ink = isDark ? MoneeColors.inkDark : MoneeColors.inkLight;
    final secondary = isDark ? MoneeColors.inkSecondaryDark : MoneeColors.inkSecondaryLight;
    final muted = isDark ? MoneeColors.inkMutedDark : MoneeColors.inkMutedLight;
    final accent = isDark ? const Color(0xFF5FE0C0) : MoneeColors.mintDeep;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: isDark ? const Color(0xFF06231E) : Colors.white,
      secondary: isDark ? const Color(0xFFB7BDC6) : MoneeColors.inkLight,
      onSecondary: isDark ? MoneeColors.inkLight : Colors.white,
      error: isDark ? const Color(0xFFE0736B) : MoneeColors.coral,
      onError: Colors.white,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: secondary,
      outline: isDark ? const Color(0xFF3A3F45) : const Color(0xFFD8D6D0),
      outlineVariant: isDark ? const Color(0xFF2A2E33) : const Color(0xFFE7E5DF),
      surfaceContainerHighest: raised,
      surfaceContainerHigh: isDark ? MoneeColors.surfaceDarkRaised : const Color(0xFFF3F2EE),
      surfaceContainer: isDark ? MoneeColors.surfaceDark : MoneeColors.bgLight,
      surfaceContainerLow: surface,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: ink,
      onInverseSurface: bg,
      inversePrimary: isDark ? MoneeColors.mint : const Color(0xFF5FE0C0),
      tertiary: isDark ? MoneeColors.mint : MoneeColors.mintDeep,
      onTertiary: isDark ? const Color(0xFF06231E) : Colors.white,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: bg,
      fontFamily: 'Manrope',
      splashFactory: InkRipple.splashFactory,
      visualDensity: VisualDensity.standard,
    );

    TextStyle sora(double size, double height, Color color, {double? tracking}) => TextStyle(
          fontFamily: 'Sora',
          fontSize: size,
          height: height,
          fontWeight: FontWeight.w600,
          letterSpacing: tracking,
          color: color,
        );

    TextStyle sans(double size, double height, Color color, FontWeight weight, {double? tracking}) => TextStyle(
          fontFamily: 'Manrope',
          fontSize: size,
          height: height,
          fontWeight: weight,
          letterSpacing: tracking,
          color: color,
        );

    final textTheme = base.textTheme.apply(
      fontFamily: 'Manrope',
      bodyColor: ink,
      displayColor: ink,
    ).copyWith(
      displayLarge: sora(40, 1.1, ink, tracking: -1.0),
      displayMedium: sora(34, 1.12, ink, tracking: -0.8),
      displaySmall: sora(30, 1.15, ink, tracking: -0.6),
      headlineLarge: sora(28, 1.18, ink, tracking: -0.5),
      headlineMedium: sora(24, 1.2, ink, tracking: -0.4),
      headlineSmall: sora(20, 1.25, ink, tracking: -0.2),
      titleLarge: sora(17, 1.3, ink, tracking: -0.1),
      titleMedium: sans(15.5, 1.35, ink, FontWeight.w600),
      titleSmall: sans(14, 1.35, ink, FontWeight.w600),
      bodyLarge: sans(15.5, 1.5, ink, FontWeight.w500),
      bodyMedium: sans(14, 1.5, secondary, FontWeight.w500),
      bodySmall: sans(12.5, 1.45, secondary, FontWeight.w500),
      labelLarge: sans(14.5, 1.2, ink, FontWeight.w600),
      labelMedium: sans(12.5, 1.25, secondary, FontWeight.w600),
      labelSmall: sans(11.5, 1.25, muted, FontWeight.w500),
    );

    InputDecorationTheme inputTheme = InputDecorationTheme(
      filled: true,
      fillColor: isDark ? MoneeColors.surfaceDarkRaised : MoneeColors.surfaceLightMuted,
      hintStyle: TextStyle(color: muted, fontWeight: FontWeight.w500),
      labelStyle: TextStyle(color: secondary, fontWeight: FontWeight.w500),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm + 2),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm + 2),
        borderSide: BorderSide(color: isDark ? const Color(0xFF2A2E33) : const Color(0xFFE1DFD9)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm + 2),
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm + 2),
        borderSide: BorderSide(color: scheme.error, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.sm + 2),
        borderSide: BorderSide(color: scheme.error, width: 1.5),
      ),
    );

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      inputDecorationTheme: inputTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: ink,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: IconThemeData(color: ink),
        systemOverlayStyle: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
          side: BorderSide(color: isDark ? const Color(0xFF262A2F) : const Color(0xFFE7E5DF)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: isDark ? const Color(0xFF262A2F) : const Color(0xFFE7E5DF),
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        modalBackgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: muted.withValues(alpha: 0.4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? MoneeColors.surfaceDarkRaised : MoneeColors.inkLight,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontFamily: 'Manrope',
          fontWeight: FontWeight.w500,
          fontSize: 13.5,
        ),
        actionTextColor: isDark ? const Color(0xFF5FE0C0) : MoneeColors.mint,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm + 2)),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        elevation: 0,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm + 2)),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          side: BorderSide(color: isDark ? const Color(0xFF2F343A) : const Color(0xFFDDDBD5)),
          textStyle: const TextStyle(fontFamily: 'Manrope', fontSize: 14.5, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm + 2)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          textStyle: const TextStyle(fontFamily: 'Manrope', fontSize: 14, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? MoneeColors.surfaceDarkRaised : MoneeColors.surfaceLight,
        selectedColor: accent.withValues(alpha: isDark ? 0.20 : 0.12),
        side: BorderSide(color: isDark ? const Color(0xFF2A2E33) : const Color(0xFFE1DFD9)),
        labelStyle: textTheme.labelMedium!,
        secondaryLabelStyle: textTheme.labelMedium!.copyWith(color: ink),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.pill)),
        showCheckmark: false,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return isDark ? const Color(0xFF06231E) : Colors.white;
          }
          return muted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return accent;
          return isDark ? const Color(0xFF2A2E33) : const Color(0xFFD8D6D0);
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: accent),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
        textStyle: textTheme.bodyLarge,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
      ),
    );
  }
}
