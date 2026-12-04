import 'package:flutter/material.dart';

import 'tokens.dart';

/// Builds the NoteLink Material 3 themes from the design tokens.
abstract final class AppTheme {
  static const List<AccentChoice> accents = kAccentChoices;

  static AccentChoice accentByKey(String? key) {
    return accents.firstWhere(
      (choice) => choice.key == key,
      orElse: () => accents.first,
    );
  }

  static ThemeMode resolveMode(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String modeToKey(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  static ThemeData dark(Color accent) => _build(Brightness.dark, accent);

  static ThemeData light(Color accent) => _build(Brightness.light, accent);

  static ThemeData _build(Brightness brightness, Color accent) {
    final bool isDark = brightness == Brightness.dark;
    final Color background = isDark ? AppPalette.darkBackground : AppPalette.lightBackground;
    final Color surface = isDark ? AppPalette.darkSurface : AppPalette.lightSurface;
    final Color card = isDark ? AppPalette.darkCard : AppPalette.lightCard;
    final Color border = isDark ? AppPalette.darkBorder : AppPalette.lightBorder;
    final Color borderStrong = isDark ? AppPalette.darkBorderStrong : AppPalette.lightBorderStrong;
    final Color text = isDark ? AppPalette.darkText : AppPalette.lightText;
    final Color muted = isDark ? AppPalette.darkTextMuted : AppPalette.lightTextMuted;

    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    ).copyWith(
      primary: accent,
      onPrimary: Colors.white,
      secondary: AppPalette.accentBlue,
      onSecondary: Colors.white,
      surface: surface,
      onSurface: text,
      surfaceContainerLowest: background,
      surfaceContainerLow: card,
      surfaceContainer: card,
      surfaceContainerHigh: isDark ? AppPalette.darkCardHover : AppPalette.lightCardHover,
      surfaceContainerHighest: isDark ? AppPalette.darkCardHover : AppPalette.lightCardHover,
      outline: border,
      outlineVariant: border,
      error: AppPalette.danger,
      onError: Colors.white,
    );

    final TextTheme textTheme = _textTheme(text, muted);

    OutlineInputBorder inputBorder(Color color, [double width = 1.0]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      fontFamily: 'Segoe UI',
      textTheme: textTheme,
      visualDensity: VisualDensity.standard,
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0.0,
        centerTitle: false,
        foregroundColor: text,
        titleTextStyle: textTheme.titleMedium,
      ),
      cardTheme: CardThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        elevation: 0.0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: border),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1.0, space: 1.0),
      iconTheme: IconThemeData(color: muted, size: 20.0),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          minimumSize: const Size(0.0, 40.0),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          minimumSize: const Size(0.0, 40.0),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          side: BorderSide(color: borderStrong),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: muted,
          minimumSize: const Size(0.0, 36.0),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: muted,
          highlightColor: accent.withValues(alpha: 0.12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppPalette.darkCard : Colors.white,
        hintStyle: textTheme.bodyMedium?.copyWith(color: isDark ? AppPalette.darkTextFaint : AppPalette.lightTextFaint),
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        border: inputBorder(border),
        enabledBorder: inputBorder(border),
        focusedBorder: inputBorder(accent, 1.5),
        errorBorder: inputBorder(AppPalette.danger),
        focusedErrorBorder: inputBorder(AppPalette.danger, 1.5),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: card,
        selectedColor: accent.withValues(alpha: 0.16),
        side: BorderSide(color: border),
        labelStyle: textTheme.labelMedium?.copyWith(color: muted),
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(color: text),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2.0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.pill)),
        showCheckmark: false,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: muted,
        textColor: text,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? AppPalette.darkSurface : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: BorderSide(color: border),
        ),
        titleTextStyle: textTheme.titleLarge?.copyWith(color: text),
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: muted),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? AppPalette.darkCardHover : const Color(0xFF1B1E24),
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        elevation: 8.0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        insetPadding: const EdgeInsets.all(AppSpacing.xl),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? AppPalette.darkCardHover : const Color(0xFF1B1E24),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: borderStrong),
        ),
        textStyle: textTheme.bodySmall?.copyWith(color: Colors.white),
        waitDuration: const Duration(milliseconds: 500),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => muted.withValues(alpha: states.contains(WidgetState.hovered) ? 0.55 : 0.28),
        ),
        radius: const Radius.circular(AppRadius.pill),
        thickness: const WidgetStatePropertyAll<double>(8.0),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: isDark ? AppPalette.darkCard : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 12.0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: border),
        ),
        textStyle: textTheme.bodyMedium?.copyWith(color: text),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          side: WidgetStatePropertyAll<BorderSide>(BorderSide(color: border)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? accent.withValues(alpha: 0.16) : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? accent : muted,
          ),
        ),
      ),
    );
  }

  static TextTheme _textTheme(Color text, Color muted) {
    return TextTheme(
      displaySmall: TextStyle(fontSize: 34.0, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: text),
      headlineMedium: TextStyle(fontSize: 26.0, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: text),
      headlineSmall: TextStyle(fontSize: 22.0, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: text),
      titleLarge: TextStyle(fontSize: 18.0, fontWeight: FontWeight.w600, color: text),
      titleMedium: TextStyle(fontSize: 15.0, fontWeight: FontWeight.w600, color: text),
      titleSmall: TextStyle(fontSize: 13.0, fontWeight: FontWeight.w600, color: text),
      bodyLarge: TextStyle(fontSize: 15.0, height: 1.45, color: text),
      bodyMedium: TextStyle(fontSize: 13.5, height: 1.45, color: muted),
      bodySmall: TextStyle(fontSize: 12.0, height: 1.35, color: muted),
      labelLarge: TextStyle(fontSize: 13.0, fontWeight: FontWeight.w600, color: text),
      labelMedium: TextStyle(fontSize: 12.0, fontWeight: FontWeight.w500, color: muted),
      labelSmall: TextStyle(fontSize: 11.0, fontWeight: FontWeight.w500, color: muted),
    );
  }
}
