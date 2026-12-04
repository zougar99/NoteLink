import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/tokens.dart';
import 'app_providers.dart';

/// User preferences that shape the interface and are persisted locally.
@immutable
class AppSettings {
  const AppSettings({
    required this.themeMode,
    required this.accentKey,
    required this.cardSize,
    required this.gridView,
  });

  const AppSettings.defaults()
      : themeMode = ThemeMode.dark,
        accentKey = 'crimson',
        cardSize = NoteCardSize.medium,
        gridView = true;

  final ThemeMode themeMode;
  final String accentKey;
  final NoteCardSize cardSize;
  final bool gridView;

  AppSettings copyWith({
    ThemeMode? themeMode,
    String? accentKey,
    NoteCardSize? cardSize,
    bool? gridView,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      accentKey: accentKey ?? this.accentKey,
      cardSize: cardSize ?? this.cardSize,
      gridView: gridView ?? this.gridView,
    );
  }
}

/// Keys used in SharedPreferences.
abstract final class SettingsKeys {
  static const String theme = 'appearance.theme';
  static const String accent = 'appearance.accent';
  static const String cardSize = 'appearance.cardSize';
  static const String gridView = 'appearance.gridView';
}

/// Reads and persists [AppSettings].
class SettingsController extends StateNotifier<AppSettings> {
  SettingsController(this._prefs) : super(_read(_prefs));

  final SharedPreferences _prefs;

  static AppSettings _read(SharedPreferences prefs) {
    final String? theme = prefs.getString(SettingsKeys.theme);
    final String accent = prefs.getString(SettingsKeys.accent) ?? 'crimson';
    final String cardSize = prefs.getString(SettingsKeys.cardSize) ?? 'medium';
    final bool grid = prefs.getBool(SettingsKeys.gridView) ?? true;
    return AppSettings(
      themeMode: AppThemeMode.resolve(theme),
      accentKey: accent,
      cardSize: NoteCardSize.values.firstWhere(
        (size) => size.name == cardSize,
        orElse: () => NoteCardSize.medium,
      ),
      gridView: grid,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setString(SettingsKeys.theme, AppThemeMode.keyOf(mode));
    state = state.copyWith(themeMode: mode);
  }

  Future<void> setAccent(String key) async {
    await _prefs.setString(SettingsKeys.accent, key);
    state = state.copyWith(accentKey: key);
  }

  Future<void> setCardSize(NoteCardSize size) async {
    await _prefs.setString(SettingsKeys.cardSize, size.name);
    state = state.copyWith(cardSize: size);
  }

  Future<void> setGridView(bool value) async {
    await _prefs.setBool(SettingsKeys.gridView, value);
    state = state.copyWith(gridView: value);
  }
}

/// Small helper so preferences do not depend on the theme builder.
abstract final class AppThemeMode {
  static ThemeMode resolve(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String keyOf(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }
}

/// Persisted application settings.
final StateNotifierProvider<SettingsController, AppSettings> settingsProvider =
    StateNotifierProvider<SettingsController, AppSettings>((ref) {
  return SettingsController(ref.watch(sharedPreferencesProvider));
});
