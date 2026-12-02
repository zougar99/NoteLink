import 'package:flutter/material.dart';

/// NoteLink visual language: black surfaces, charcoal cards, red accent,
/// subtle blue secondary accent, light + dark themes.
abstract final class NoteLinkColors {
  static const Color background = Color(0xFF0A0A0C);
  static const Color surface = Color(0xFF141416);
  static const Color card = Color(0xFF1C1C20);
  static const Color cardBorder = Color(0xFF2A2A30);
  static const Color textPrimary = Color(0xFFF5F5F7);
  static const Color textSecondary = Color(0xFF9E9EA8);
  static const Color accentRed = Color(0xFFE53935);
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
}

abstract final class NoteLinkRadii {
  static const double card = 16.0;
  static const double button = 12.0;
  static const double input = 12.0;
}

class NoteLinkTheme {
  static ThemeData light() {
    return _base(Brightness.light);
  }

  static ThemeData dark() {
    return _base(Brightness.dark);
  }

  static ThemeData _base(Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: NoteLinkColors.accentRed,
        brightness: brightness,
        primary: NoteLinkColors.accentRed,
        surface: isDark ? NoteLinkColors.surface : const Color(0xFFF7F7F9),
        onSurface: isDark ? NoteLinkColors.textPrimary : const Color(0xFF141416),
        onPrimary: Colors.white,
      ),
      scaffoldBackgroundColor: isDark ? NoteLinkColors.background : const Color(0xFFF7F7F9),
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? NoteLinkColors.background : Colors.white,
        foregroundColor: NoteLinkColors.textPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: isDark ? NoteLinkColors.card : Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NoteLinkRadii.card),
          side: BorderSide(color: NoteLinkColors.cardBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(NoteLinkRadii.input),
          borderSide: BorderSide(color: NoteLinkColors.cardBorder),
        ),
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: NoteLinkColors.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(NoteLinkRadii.input),
          borderSide: BorderSide(color: NoteLinkColors.accentRed, width: 2.0),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? NoteLinkColors.surface : const Color(0xFF141416),
        contentTextStyle: TextStyle(color: NoteLinkColors.textPrimary),
      ),
      dividerTheme: DividerThemeData(color: NoteLinkColors.cardBorder),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: NoteLinkColors.accentRed),
    );
  }
}
