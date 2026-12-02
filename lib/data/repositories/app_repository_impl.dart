import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/note.dart';
import '../../domain/entities/paired_device.dart';
import '../../domain/repositories/note_repository.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../domain/repositories/sync_repository.dart';
import '../dao/notes_dao.dart';
import '../database/app_database.dart';

/// Production implementation of the repositories backed by Drift and
/// SharedPreferences.
class AppRepositoryImpl
    implements NoteRepository, SettingsRepository, SyncRepository {
  AppRepositoryImpl({required AppDatabase database, required NotesDao dao}) : _dao = dao;

  final NotesDao _dao;

  @override
  Stream<List<Note>> watchActiveNotes() => _dao.watchActiveNotes();

  @override
  Stream<List<Note>> watchAllNotes() => _dao.watchAllNotes();

  @override
  Future<Note?> getNote(String id) => _dao.getNote(id);

  @override
  Future<void> save(Note note) {
    return _dao.save(note);
  }

  @override
  Future<void> markSyncFailed(String id) => _dao.markSyncFailed(id);

  @override
  Future<void> markSynced(String id) => _dao.markSynced(id);

  @override
  Future<void> softDelete(String id) => _dao.softDelete(id);

  @override
  Future<void> purge(String id) => _dao.purge(id);

  @override
  Future<List<Note>> getPendingNotes() async {
    return _dao.getPendingNotes();
  }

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
