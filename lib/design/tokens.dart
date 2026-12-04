import 'package:flutter/material.dart';

/// Design tokens for NoteLink.
///
/// Every color, spacing, radius, duration and shadow used by the interface is
/// declared here so the product stays visually consistent and themeable.
abstract final class AppPalette {
  // Brand
  static const Color accentRed = Color(0xFFE5484D);
  static const Color accentBlue = Color(0xFF4C8DFF);
  static const Color accentViolet = Color(0xFF8B5CF6);
  static const Color accentGreen = Color(0xFF22C55E);
  static const Color accentAmber = Color(0xFFF59E0B);
  static const Color accentTeal = Color(0xFF14B8A6);

  // Dark surfaces
  static const Color darkBackground = Color(0xFF0A0B0D);
  static const Color darkSurface = Color(0xFF111318);
  static const Color darkCard = Color(0xFF16191E);
  static const Color darkCardHover = Color(0xFF1C2027);
  static const Color darkBorder = Color(0xFF252A32);
  static const Color darkBorderStrong = Color(0xFF343B46);
  static const Color darkText = Color(0xFFF3F4F6);
  static const Color darkTextMuted = Color(0xFF98A1AD);
  static const Color darkTextFaint = Color(0xFF6A7380);

  // Light surfaces
  static const Color lightBackground = Color(0xFFF5F6F8);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightCardHover = Color(0xFFFBFBFD);
  static const Color lightBorder = Color(0xFFE5E7EB);
  static const Color lightBorderStrong = Color(0xFFD1D5DB);
  static const Color lightText = Color(0xFF14161A);
  static const Color lightTextMuted = Color(0xFF5A6270);
  static const Color lightTextFaint = Color(0xFF8A919C);

  // Status
  static const Color success = Color(0xFF2FBF71);
  static const Color warning = Color(0xFFF5A524);
  static const Color danger = Color(0xFFE5484D);
  static const Color info = Color(0xFF4C8DFF);
}

/// One selectable accent color.
class AccentChoice {
  const AccentChoice({required this.key, required this.label, required this.color});

  final String key;
  final String label;
  final Color color;
}

/// All accents offered in Settings.
const List<AccentChoice> kAccentChoices = <AccentChoice>[
  AccentChoice(key: 'crimson', label: 'Crimson', color: AppPalette.accentRed),
  AccentChoice(key: 'ocean', label: 'Ocean', color: AppPalette.accentBlue),
  AccentChoice(key: 'violet', label: 'Violet', color: AppPalette.accentViolet),
  AccentChoice(key: 'emerald', label: 'Emerald', color: AppPalette.accentGreen),
  AccentChoice(key: 'amber', label: 'Amber', color: AppPalette.accentAmber),
  AccentChoice(key: 'teal', label: 'Teal', color: AppPalette.accentTeal),
];

abstract final class AppSpacing {
  static const double xxs = 4.0;
  static const double xs = 8.0;
  static const double sm = 12.0;
  static const double md = 16.0;
  static const double lg = 20.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
  static const double xxxl = 48.0;
}

abstract final class AppRadius {
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double pill = 999.0;
}

abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 110);
  static const Duration base = Duration(milliseconds: 190);
  static const Duration slow = Duration(milliseconds: 320);
  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutQuint;
}

/// Card sizes offered by the notes grid.
enum NoteCardSize { small, medium, large }

extension NoteCardSizeX on NoteCardSize {
  String get label {
    switch (this) {
      case NoteCardSize.small:
        return 'Small';
      case NoteCardSize.medium:
        return 'Medium';
      case NoteCardSize.large:
        return 'Large';
    }
  }

  double get minWidth {
    switch (this) {
      case NoteCardSize.small:
        return 172.0;
      case NoteCardSize.medium:
        return 228.0;
      case NoteCardSize.large:
        return 300.0;
    }
  }

  double get maxWidth {
    switch (this) {
      case NoteCardSize.small:
        return 240.0;
      case NoteCardSize.medium:
        return 320.0;
      case NoteCardSize.large:
        return 400.0;
    }
  }

  double get extent {
    switch (this) {
      case NoteCardSize.small:
        return 168.0;
      case NoteCardSize.medium:
        return 214.0;
      case NoteCardSize.large:
        return 268.0;
    }
  }
}
