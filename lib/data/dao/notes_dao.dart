import 'package:drift/drift.dart';

import '../../domain/entities/note.dart';
import '../../domain/entities/sync_status.dart';
import '../database/app_database.dart';

/// Hand written Data Access Object for notes.
///
/// Uses Drift's reactive generated queries and wraps them in domain friendly
/// streams and commands. All multi-statement operations run inside
/// transactions so notes are never left in a partially applied state.
class NotesDao {
  NotesDao(this.database);

  final AppDatabase database;

  Note _toNote(NoteRow row) {
    return Note(
      id: row.id,
      title: row.title,
      content: row.content,
      createdAt: row.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: row.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      deviceId: row.deviceId ?? '',
      syncStatus: SyncStatus.fromValue(row.syncStatus ?? SyncStatus.synced.value),
      isDeleted: row.deletedAt != null,
    );
  }

  NoteRow _toRow(Note note) {
    return NoteRow(
      id: note.id,
      title: note.title,
      content: note.content,
      createdAt: note.createdAt,
      updatedAt: note.updatedAt,
      deviceId: note.deviceId,
      syncStatus: note.syncStatus.value,
      deletedAt: note.isDeleted ? note.updatedAt : null,
    );
  }

  /// Emits the active (non deleted) notes, most recently updated first.
  Stream<List<Note>> watchActiveNotes() {
    final query = database.select(database.notes)
      ..where((n) => n.deletedAt.isNull())
      ..orderBy([(n) => OrderingTerm.desc(n.updatedAt)]);
    return query.watch().map((rows) => rows.map(_toNote).toList(growable: false));
  }

  /// Emits every known note including tombstones, most recently updated first.
  Stream<List<Note>> watchAllNotes() {
    final query = database.select(database.notes)
      ..orderBy([(n) => OrderingTerm.desc(n.updatedAt)]);
    return query.watch().map((rows) => rows.map(_toNote).toList(growable: false));
  }

  /// Returns a single note by id, or null when it is unknown.
  Future<Note?> getNote(String id) async {
    final row = await (database.select(database.notes)
          ..where((n) => n.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _toNote(row);
  }

  /// Persists a note (insert or full replacement) transactionally.
  Future<void> save(Note note) {
    return database.transaction(() async {
      await database.into(database.notes).insertOnConflictUpdate(_toRow(note));
    });
  }

  /// Replaces an existing note by id, or inserts it when missing.
  Future<void> replace(Note note) {
    return database.transaction(() async {
      await database.into(database.notes).insertOnConflictUpdate(_toRow(note));
    });
  }

  Future<void> _setSyncStatus(String id, SyncStatus status) {
    return (database.update(database.notes)
          ..where((t) => t.id.equals(id)))
        .write(NotesCompanion(syncStatus: Value<int>(status.value)));
  }

  /// Marks a note as failed to sync without touching its content.
  Future<void> markSyncFailed(String id) => _setSyncStatus(id, SyncStatus.failed);

  /// Marks a locally saved note as synchronized.
  Future<void> markSynced(String id) => _setSyncStatus(id, SyncStatus.synced);

  /// Soft deletes a note and queues a delete operation for synchronization.
  Future<void> softDelete(String id) {
    return database.transaction(() async {
      final DateTime now = DateTime.now();
      await (database.update(database.notes)
            ..where((t) => t.id.equals(id)))
          .write(
            NotesCompanion(
              deletedAt: Value<DateTime>(now),
              updatedAt: Value<DateTime>(now),
              syncStatus: Value<int>(SyncStatus.pending.value),
            ),
          );
    });
  }

  /// Permanently removes a tombstoned note.
  Future<void> purge(String id) {
    return (database.delete(database.notes)
          ..where((t) => t.id.equals(id)))
        .go();
  }

  /// Returns notes still pending synchronization or marked failed.
  Future<List<Note>> getPendingNotes() async {
    final rows = await (database.select(database.notes)
          ..where(
            (n) =>
                n.syncStatus.equals(SyncStatus.pending.value) |
                n.syncStatus.equals(SyncStatus.failed.value),
          ))
        .get();
    return rows.map(_toNote).toList(growable: false);
  }
}
