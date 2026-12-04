import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/note.dart';
import '../../domain/entities/organization.dart';
import '../../domain/entities/paired_device.dart';
import '../../domain/repositories/note_repository.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../domain/repositories/sync_repository.dart';
import '../dao/note_links_dao.dart';
import '../dao/note_meta_dao.dart';
import '../dao/notes_dao.dart';
import '../database/app_database.dart';

/// Production implementation of the repositories backed by Drift and
/// SharedPreferences.
///
/// Note writes are the single funnel for the activity timeline and revision
/// history: every saved note records an activity (throttled for edits) and,
/// when its content changed, keeps the previous version as a revision.
class AppRepositoryImpl
    implements NoteRepository, SettingsRepository, SyncRepository {
  AppRepositoryImpl({
    required AppDatabase database,
    required NotesDao dao,
    required NoteMetaDao meta,
    NoteLinksDao? links,
  })  : _database = database,
        _dao = dao,
        _meta = meta,
        _links = links;

  // ignore: unused_field
  final AppDatabase _database;
  final NotesDao _dao;
  final NoteMetaDao _meta;
  final NoteLinksDao? _links;

  @override
  Stream<List<Note>> watchActiveNotes() => _dao.watchActiveNotes();

  @override
  Stream<List<Note>> watchArchivedNotes() => _dao.watchArchivedNotes();

  @override
  Stream<List<Note>> watchDeletedNotes() => _dao.watchDeletedNotes();

  @override
  Stream<List<Note>> watchAllNotes() => _dao.watchAllNotes();

  @override
  Future<Note?> getNote(String id) => _dao.getNote(id);

  @override
  Future<void> save(Note note) async {
    final Note? existing = await _dao.getNote(note.id);
    await _dao.save(note);

    if (note.isDeleted) {
      return;
    }
    final bool contentChanged = existing == null ||
        existing.title != note.title ||
        existing.content != note.content;
    if (existing != null && contentChanged) {
      await _meta.recordRevision(
        noteId: existing.id,
        title: existing.title,
        content: existing.content,
        occurredAt: DateTime.now(),
      );
    }
    await _meta.recordActivity(
      type: existing == null ? ActivityType.noteCreated : ActivityType.noteEdited,
      entityId: note.id,
      title: note.title.trim().isEmpty ? 'Untitled note' : note.title.trim(),
      deviceId: note.deviceId,
    );
  }

  @override
  Future<void> markSyncFailed(String id) => _dao.markSyncFailed(id);

  @override
  Future<void> markSynced(String id) => _dao.markSynced(id);

  @override
  Future<void> setPinned(String id, bool value) => _dao.setPinned(id, value);

  @override
  Future<void> setFavorite(String id, bool value) => _dao.setFavorite(id, value);

  @override
  Future<void> setArchived(String id, bool value) async {
    await _dao.setArchived(id, value);
    final Note? note = await _dao.getNote(id);
    await _meta.recordActivity(
      type: value ? ActivityType.noteArchived : ActivityType.noteUnarchived,
      entityId: id,
      title: _label(note),
      deviceId: note?.deviceId,
    );
  }

  @override
  Future<void> setColor(String id, int? color) => _dao.setColor(id, color);

  @override
  Future<void> setCategory(String id, String? categoryId) => _dao.setCategory(id, categoryId);

  @override
  Future<void> setReminder(String id, DateTime? at) => _dao.setReminder(id, at);

  @override
  Future<void> softDelete(String id) async {
    await _dao.softDelete(id);
    final Note? note = await _dao.getNote(id);
    await _meta.recordActivity(
      type: ActivityType.noteDeleted,
      entityId: id,
      title: _label(note),
      deviceId: note?.deviceId,
    );
  }

  @override
  Future<void> restore(String id) async {
    await _dao.restore(id);
    final Note? note = await _dao.getNote(id);
    await _meta.recordActivity(
      type: ActivityType.noteRestored,
      entityId: id,
      title: _label(note),
      deviceId: note?.deviceId,
    );
  }

  @override
  Future<void> purge(String id) async {
    await _dao.purge(id);
    await _meta.deleteMetaForNote(id);
    await _links?.deleteForNote(id);
  }

  @override
  Future<int> emptyTrash() async {
    final List<Note> trashed = await _dao.watchDeletedNotes().first;
    final int removed = await _dao.emptyTrash();
    for (final Note note in trashed) {
      await _meta.deleteMetaForNote(note.id);
      await _links?.deleteForNote(note.id);
    }
    return removed;
  }

  @override
  Future<List<Note>> getPendingNotes() async {
    return _dao.getPendingNotes();
  }

  static String _label(Note? note) {
    final String title = note?.title.trim() ?? '';
    return title.isEmpty ? 'Untitled note' : title;
  }

  // ---------------------------------------------------------------------------
  // Settings
  // ---------------------------------------------------------------------------

  @override
  Future<String?> getString(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  @override
  Future<void> setString(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  @override
  Future<bool> getBool(String key, {required bool defaultValue}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key) ?? defaultValue;
  }

  @override
  Future<void> setBool(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  // ---------------------------------------------------------------------------
  // Paired devices
  // ---------------------------------------------------------------------------

  @override
  Future<PairedDevice?> getPairedDevice(String deviceId) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('pairing_token_$deviceId');
    if (token == null) {
      return null;
    }
    final deviceName = prefs.getString('device_name_$deviceId') ?? 'Device';
    return PairedDevice(
      deviceId: deviceId,
      deviceName: deviceName,
      token: token,
    );
  }

  @override
  Future<void> savePairedDevice(PairedDevice device) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pairing_token_${device.deviceId}', device.token);
    await prefs.setString('device_name_${device.deviceId}', device.deviceName);
  }

  @override
  Future<void> removePairedDevice(String deviceId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('pairing_token_$deviceId');
    await prefs.remove('device_name_$deviceId');
  }

  @override
  Future<List<PairedDevice>> listPairedDevices() async {
    final prefs = await SharedPreferences.getInstance();
    final devices = <PairedDevice>[];
    for (final key in prefs.getKeys()) {
      if (!key.startsWith('pairing_token_')) {
        continue;
      }
      final deviceId = key.substring('pairing_token_'.length);
      final token = prefs.getString(key);
      if (token == null) {
        continue;
      }
      devices.add(
        PairedDevice(
          deviceId: deviceId,
          deviceName: prefs.getString('device_name_$deviceId') ?? 'Device',
          token: token,
        ),
      );
    }
    return devices;
  }
}
