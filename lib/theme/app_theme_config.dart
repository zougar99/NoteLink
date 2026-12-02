import 'package:flutter/material.dart';

import 'package:note_link/theme/app_theme.dart';

/// Application theme configuration for NoteLink.
abstract final class AppTheme {
  static const String supportedLight = 'light';
  static const String supportedDark = 'dark';

  static ThemeData get dark => NoteLinkTheme.dark();

  static ThemeData get light => NoteLinkTheme.light();

  static ThemeMode resolveTheme(String? selection) {
    if (selection == null) {
      return ThemeMode.system;
    }
    if (selection == supportedLight || selection == supportedDark) {
      return selection == supportedLight ? ThemeMode.light : ThemeMode.dark;
    }
    return ThemeMode.system;
  }
}
