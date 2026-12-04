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

  Note noteFromRow(NoteRow row) {
    return Note(
      id: row.id,
      title: row.title,
      content: row.content,
      createdAt: row.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: row.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      deviceId: row.deviceId ?? '',
      syncStatus: SyncStatus.fromValue(row.syncStatus ?? SyncStatus.synced.value),
      isDeleted: row.deletedAt != null,
      isPinned: row.isPinned,
      isFavorite: row.isFavorite,
      isArchived: row.isArchived,
      color: row.color,
      categoryId: row.categoryId,
      reminderAt: row.reminderAt,
      reminderNotified: row.reminderNotified,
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
      isPinned: note.isPinned,
      isFavorite: note.isFavorite,
      isArchived: note.isArchived,
      color: note.color,
      categoryId: note.categoryId,
      reminderAt: note.reminderAt,
      reminderNotified: note.reminderNotified,
    );
  }

  /// Emits the active (not deleted, not archived) notes, most recently updated first.
  Stream<List<Note>> watchActiveNotes() {
    final query = database.select(database.notes)
      ..where((n) => n.deletedAt.isNull() & n.isArchived.equals(false))
      ..orderBy([
        (n) => OrderingTerm.desc(n.isPinned),
        (n) => OrderingTerm.desc(n.updatedAt),
      ]);
    return query.watch().map((rows) => rows.map(noteFromRow).toList(growable: false));
  }

  /// Emits archived notes (never deleted ones).
  Stream<List<Note>> watchArchivedNotes() {
    final query = database.select(database.notes)
      ..where((n) => n.deletedAt.isNull() & n.isArchived.equals(true))
      ..orderBy([(n) => OrderingTerm.desc(n.updatedAt)]);
    return query.watch().map((rows) => rows.map(noteFromRow).toList(growable: false));
  }

  /// Emits notes that are in the trash (soft deleted), newest first.
  Stream<List<Note>> watchDeletedNotes() {
    final query = database.select(database.notes)
      ..where((n) => n.deletedAt.isNotNull())
      ..orderBy([(n) => OrderingTerm.desc(n.deletedAt)]);
    return query.watch().map((rows) => rows.map(noteFromRow).toList(growable: false));
  }

  /// Emits every known note including tombstones, most recently updated first.
  Stream<List<Note>> watchAllNotes() {
    final query = database.select(database.notes)
      ..orderBy([(n) => OrderingTerm.desc(n.updatedAt)]);
    return query.watch().map((rows) => rows.map(noteFromRow).toList(growable: false));
  }

  /// Returns a single note by id, or null when it is unknown.
  Future<Note?> getNote(String id) async {
    final row = await (database.select(database.notes)
          ..where((n) => n.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : noteFromRow(row);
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

  Future<void> _write(String id, NotesCompanion companion) {
    return (database.update(database.notes)..where((t) => t.id.equals(id))).write(companion);
  }

  /// Pins or unpins a note. Organization changes queue a synchronization op.
  Future<void> setPinned(String id, bool value) {
    return _write(
      id,
      NotesCompanion(
        isPinned: Value<bool>(value),
        updatedAt: Value<DateTime>(DateTime.now()),
        syncStatus: Value<int>(SyncStatus.pending.value),
      ),
    );
  }

  Future<void> setFavorite(String id, bool value) {
    return _write(
      id,
      NotesCompanion(
        isFavorite: Value<bool>(value),
        updatedAt: Value<DateTime>(DateTime.now()),
        syncStatus: Value<int>(SyncStatus.pending.value),
      ),
    );
  }

  Future<void> setArchived(String id, bool value) {
    return _write(
      id,
      NotesCompanion(
        isArchived: Value<bool>(value),
        updatedAt: Value<DateTime>(DateTime.now()),
        syncStatus: Value<int>(SyncStatus.pending.value),
      ),
    );
  }

  /// Sets the card color, or clears it when [color] is null.
  Future<void> setColor(String id, int? color) {
    return _write(
      id,
      NotesCompanion(
        color: Value<int?>(color),
        updatedAt: Value<DateTime>(DateTime.now()),
        syncStatus: Value<int>(SyncStatus.pending.value),
      ),
    );
  }

  /// Assigns a category (or clears it when [categoryId] is null).
  Future<void> setCategory(String id, String? categoryId) {
    return _write(
      id,
      NotesCompanion(
        categoryId: Value<String?>(categoryId),
        updatedAt: Value<DateTime>(DateTime.now()),
        syncStatus: Value<int>(SyncStatus.pending.value),
      ),
    );
  }

  /// Sets (or clears) the reminder time and resets its notified flag.
  Future<void> setReminder(String id, DateTime? at) {
    return _write(
      id,
      NotesCompanion(
        reminderAt: Value<DateTime?>(at),
        reminderNotified: const Value<bool>(false),
      ),
    );
  }

  /// Notes with a reminder time in the future, soonest first.
  Stream<List<Note>> watchUpcomingReminders() {
    final query = database.select(database.notes)
      ..where((n) => n.deletedAt.isNull() & n.reminderAt.isNotNull())
      ..orderBy([(n) => OrderingTerm.asc(n.reminderAt)]);
    return query.watch().map((rows) => rows.map(noteFromRow).toList(growable: false));
  }

  /// Reminders whose time has passed and which have not been shown yet.
  Future<List<Note>> getDueReminders(DateTime now) async {
    final rows = await (database.select(database.notes)
          ..where((n) =>
              n.deletedAt.isNull() &
              n.reminderAt.isNotNull() &
              n.reminderAt.isSmallerOrEqualValue(now) &
              n.reminderNotified.equals(false)))
        .get();
    return rows.map(noteFromRow).toList(growable: false);
  }

  Future<void> markReminderNotified(String id) {
    return _write(id, const NotesCompanion(reminderNotified: Value<bool>(true)));
  }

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
              isPinned: const Value<bool>(false),
              syncStatus: Value<int>(SyncStatus.pending.value),
            ),
          );
    });
  }

  /// Restores a trashed note back into the active list.
  Future<void> restore(String id) {
    return database.transaction(() async {
      final DateTime now = DateTime.now();
      await (database.update(database.notes)
            ..where((t) => t.id.equals(id)))
          .write(
            NotesCompanion(
              deletedAt: const Value<DateTime?>(null),
              isArchived: const Value<bool>(false),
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

  /// Permanently removes every trashed note.
  Future<int> emptyTrash() {
    return (database.delete(database.notes)
          ..where((t) => t.deletedAt.isNotNull()))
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
    return rows.map(noteFromRow).toList(growable: false);
  }
}

