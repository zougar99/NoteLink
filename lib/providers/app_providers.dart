import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/dao/notes_dao.dart';
import '../data/database/app_database.dart';
import '../data/repositories/app_repository_impl.dart';
import '../data/sync/local_sync_client.dart';
import '../data/sync/sync_engine.dart';
import '../domain/entities/note.dart';
import '../domain/repositories/note_repository.dart';
import '../services/backup_service.dart';
import '../services/local_notification_service.dart';
import '../services/update_service.dart';
import '../theme/app_theme_config.dart';

/// Drift database, overridden in app bootstrap with a concrete instance.
final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('Overridden in app bootstrap');
});

final Provider<NotesDao> notesDaoProvider = Provider<NotesDao>((ref) {
  return NotesDao(ref.watch(appDatabaseProvider));
});

final Provider<NoteRepository> noteRepositoryProvider = Provider<NoteRepository>((ref) {
  return AppRepositoryImpl(
    database: ref.watch(appDatabaseProvider),
    dao: ref.watch(notesDaoProvider),
  );
});

final Provider<LocalNotificationService> localNotificationServiceProvider =
    Provider<LocalNotificationService>((ref) => LocalNotificationService.instance);

final Provider<BackupService> backupServiceProvider = Provider<BackupService>((ref) => BackupService());

final Provider<UpdateService> updateServiceProvider = Provider<UpdateService>((ref) {
  return UpdateService(owner: 'your-org', repo: 'note-link');
});

/// Local sync engine for Wi-Fi synchronization.
final Provider<LocalSyncEngine> syncEngineProvider = Provider<LocalSyncEngine>((ref) {
  final repository = ref.watch(noteRepositoryProvider);
  return LocalSyncEngine(
    noteRepository: repository,
    client: LocalSyncClient(
      noteRepository: repository,
      onOpReceived: (op, sourceDeviceId) {},
    ),
    server: null,
    isHost: false,
  );
});

final Provider<SharedPreferences> sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('Overridden in app bootstrap');
});

/// User selected theme preference (null means system default).
final Provider<String?> themePreferenceProvider = Provider<String?>((ref) {
  return ref.watch(sharedPreferencesProvider).getString('theme');
});

/// Theme mode resolved from user preference or system default.
final Provider<ThemeMode> themeModeProvider = Provider<ThemeMode>((ref) {
  final String? selection = ref.watch(themePreferenceProvider);
  return AppTheme.resolveTheme(selection);
});

/// Dark theme flag derived from the active theme mode.
final Provider<bool> isDarkThemeProvider = Provider<bool>((ref) {
  return ref.watch(themeModeProvider) == ThemeMode.dark;
});

/// Convenience provider emitting the active notes as a stream.
final StreamProvider<List<Note>> notesProvider = StreamProvider<List<Note>>((ref) {
  return ref.watch(noteRepositoryProvider).watchActiveNotes();
});

/// Convenience provider emitting the active notes as a stream.
final StreamProvider<List<Note>> notesStreamProvider = StreamProvider<List<Note>>((ref) {
  return ref.watch(noteRepositoryProvider).watchActiveNotes();
});

/// Convenience provider exposing the local sync engine connection state.
final Provider<bool> syncConnectionStateProvider = Provider<bool>((ref) => false);
