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
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 28;
  static const double pill = 999;
}

/// Brand palette shared by both themes.
class MoneeColors {
  static const Color mint = Color(0xFF4FD8B8);
  static const Color mintDeep = Color(0xFF16B894);
  static const Color indigo = Color(0xFF7C5CFF);
  static const Color indigoDeep = Color(0xFF5B3DF5);
  static const Color pink = Color(0xFFFF7AB6);
  static const Color amber = Color(0xFFFFC857);
  static const Color coral = Color(0xFFFF6B6B);
  static const Color sky = Color(0xFF58B8FF);
  static const Color slate = Color(0xFF7C8BA1);

  static const Color bgDark = Color(0xFF060913);
  static const Color surfaceDark = Color(0xFF101828);
  static const Color bgLight = Color(0xFFF2F5FA);
  static const Color surfaceLight = Color(0xFFFFFFFF);

  static const List<Color> accentChoices = [
    Color(0xFF4FD8B8),
    Color(0xFF7C5CFF),
    Color(0xFF58B8FF),
    Color(0xFFFF7AB6),
    Color(0xFFFFC857),
    Color(0xFFFF6B6B),
  ];

  static const List<Color> palette = [
    Color(0xFF4FD8B8),
    Color(0xFF7C5CFF),
    Color(0xFF58B8FF),
    Color(0xFFFF7AB6),
    Color(0xFFFFC857),
    Color(0xFFFF6B6B),
    Color(0xFFF59E0B),
    Color(0xFF34D399),
    Color(0xFF60A5FA),
    Color(0xFFA78BFA),
    Color(0xFFF472B6),
    Color(0xFF38BDF8),
    Color(0xFF94A3B8),
    Color(0xFFC08457),
  ];

  static final List<LinearGradient> gradients = [
    const LinearGradient(colors: [Color(0xFF1BD3A8), Color(0xFF2E8BFF)]),
    const LinearGradient(colors: [Color(0xFF7C5CFF), Color(0xFFD45CFF)]),
    const LinearGradient(colors: [Color(0xFF58B8FF), Color(0xFF2B6DFF)]),
    const LinearGradient(colors: [Color(0xFFFF7AB6), Color(0xFFFF9A62)]),
    const LinearGradient(colors: [Color(0xFFFFC857), Color(0xFFFF8A3D)]),
    const LinearGradient(colors: [Color(0xFFFF6B6B), Color(0xFFFF3D8B)]),
  ];

  static LinearGradient primaryGradient(int accent) {
    final base = Color(accent);
    final hsl = HSLColor.fromColor(base);
    final second = hsl.withHue((hsl.hue + 38) % 360).withLightness((hsl.lightness * 0.82).clamp(0.0, 1.0)).toColor();
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [base, second],
    );
  }

  static LinearGradient glassGradient(BuildContext context, {double strength = 1}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.11 * strength),
          Colors.white.withValues(alpha: 0.035 * strength),
        ],
      );
    }
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Colors.white.withValues(alpha: 0.85 * strength),
        Colors.white.withValues(alpha: 0.55 * strength),
      ],
    );
  }
}

extension ThemeCtx on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get texts => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// Surface colour matching the current brightness.
  Color get surface => colors.surface;

  /// Subtle tinted surface used for non-glass cards.
  Color get softSurface =>
      isDark ? Colors.white.withValues(alpha: 0.055) : Colors.white.withValues(alpha: 0.78);

  double get bottomInset => MediaQuery.paddingOf(this).bottom;
  double get topInset => MediaQuery.paddingOf(this).top;
}

class AppTheme {
  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: MoneeColors.mint,
      brightness: brightness,
    ).copyWith(
      primary: MoneeColors.mintDeep,
      onPrimary: Colors.white,
      secondary: MoneeColors.indigo,
      onSecondary: Colors.white,
      surface: isDark ? MoneeColors.surfaceDark : MoneeColors.surfaceLight,
      onSurface: isDark ? const Color(0xFFF2F6FF) : const Color(0xFF0B1220),
      onSurfaceVariant: isDark ? const Color(0xFF9CA9C3) : const Color(0xFF5C6B84),
      outline: isDark ? const Color(0xFF334155) : const Color(0xFFD5DDE9),
      error: MoneeColors.coral,
      surfaceContainerHighest:
          isDark ? const Color(0xFF1A2438) : const Color(0xFFE8EEF6),
      surfaceContainerHigh:
          isDark ? const Color(0xFF141D2E) : const Color(0xFFEDF2F8),
      surfaceContainer: isDark ? const Color(0xFF101828) : const Color(0xFFF7F9FC),
      surfaceContainerLow:
          isDark ? const Color(0xFF0C1322) : const Color(0xFFFFFFFF),
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: isDark ? MoneeColors.bgDark : MoneeColors.bgLight,
      fontFamily: 'Manrope',
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
    );

    final textTheme = base.textTheme.apply(
      fontFamily: 'Manrope',
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    ).copyWith(
      displayLarge: TextStyle(
        fontFamily: 'Sora',
        fontSize: 40,
        height: 1.1,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.2,
        color: scheme.onSurface,
      ),
      displayMedium: TextStyle(
        fontFamily: 'Sora',
        fontSize: 34,
        height: 1.12,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.9,
        color: scheme.onSurface,
      ),
      displaySmall: TextStyle(
        fontFamily: 'Sora',
        fontSize: 28,
        height: 1.16,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: scheme.onSurface,
      ),
      headlineLarge: TextStyle(
        fontFamily: 'Sora',
        fontSize: 26,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: scheme.onSurface,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'Sora',
        fontSize: 22,
        height: 1.22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        color: scheme.onSurface,
      ),
      headlineSmall: TextStyle(
        fontFamily: 'Sora',
        fontSize: 19,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: scheme.onSurface,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Sora',
        fontSize: 17,
        height: 1.3,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
        color: scheme.onSurface,
      ),
      titleMedium: TextStyle(
        fontSize: 15.5,
        height: 1.3,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
        color: scheme.onSurface,
      ),
      titleSmall: TextStyle(
        fontSize: 13.5,
        height: 1.3,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
      bodyLarge: TextStyle(
        fontSize: 15.5,
        height: 1.45,
        fontWeight: FontWeight.w500,
        color: scheme.onSurface,
      ),
      bodyMedium: TextStyle(
        fontSize: 13.5,
        height: 1.45,
        fontWeight: FontWeight.w500,
        color: scheme.onSurface,
      ),
      bodySmall: TextStyle(
        fontSize: 12.5,
        height: 1.4,
        fontWeight: FontWeight.w500,
        color: scheme.onSurfaceVariant,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
        color: scheme.onSurface,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
        color: scheme.onSurfaceVariant,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.35,
        color: scheme.onSurfaceVariant,
      ),
    );

    InputDecorationTheme inputTheme = InputDecorationTheme(
      filled: true,
      fillColor: isDark ? Colors.white.withValues(alpha: 0.055) : Colors.white.withValues(alpha: 0.8),
      hintStyle: TextStyle(color: scheme.onSurfaceVariant.withValues(alpha: 0.75), fontWeight: FontWeight.w500),
      labelStyle: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: BorderSide(color: scheme.outline.withValues(alpha: 0.35)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: BorderSide(color: scheme.outline.withValues(alpha: isDark ? 0.35 : 0.7)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: const BorderSide(color: MoneeColors.mint, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: const BorderSide(color: MoneeColors.coral, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: const BorderSide(color: MoneeColors.coral, width: 1.6),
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
        foregroundColor: scheme.onSurface,
        titleTextStyle: textTheme.headlineSmall,
        iconTheme: IconThemeData(color: scheme.onSurface),
        systemOverlayStyle: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? const Color(0xFF121B2D) : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? const Color(0xFF0E1626) : Colors.white,
        modalBackgroundColor: isDark ? const Color(0xFF0E1626) : Colors.white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: 0.4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF1B2740) : const Color(0xFF101828),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontFamily: 'Manrope',
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
        ),
        actionTextColor: MoneeColors.mint,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        elevation: 0,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(fontFamily: 'Manrope', fontSize: 15, fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.6)),
          textStyle: const TextStyle(fontFamily: 'Manrope', fontSize: 14.5, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: MoneeColors.mintDeep,
          textStyle: const TextStyle(fontFamily: 'Manrope', fontSize: 14, fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white.withValues(alpha: 0.8),
        selectedColor: MoneeColors.mint.withValues(alpha: isDark ? 0.22 : 0.2),
        side: BorderSide(color: scheme.outline.withValues(alpha: 0.35)),
        labelStyle: textTheme.labelMedium!,
        secondaryLabelStyle: textTheme.labelMedium!.copyWith(color: scheme.onSurface),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.pill)),
        showCheckmark: false,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return scheme.onSurfaceVariant;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return scheme.outline.withValues(alpha: 0.4);
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outline.withValues(alpha: 0.3),
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: MoneeColors.mint,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: isDark ? const Color(0xFF152036) : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
        textStyle: textTheme.bodyMedium,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: isDark ? const Color(0xFF111A2C) : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: isDark ? const Color(0xFF111A2C) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
      ),
    );
  }
}
