import '../entities/note.dart';

/// Local persistence of notes.
abstract class NoteRepository {
  /// Emits the active (not deleted, not archived) notes, pinned first.
  Stream<List<Note>> watchActiveNotes();

  /// Emits archived notes (never deleted ones).
  Stream<List<Note>> watchArchivedNotes();

  /// Emits trashed (soft deleted) notes, newest first.
  Stream<List<Note>> watchDeletedNotes();

  /// Emits every known note including tombstones, most recently updated first.
  Stream<List<Note>> watchAllNotes();

  /// Returns a single note by id, or null when it is unknown.
  Future<Note?> getNote(String id);

  /// Persists a locally created or edited note.
  Future<void> save(Note note);

  /// Marks a note as failed to sync without touching its content.
  Future<void> markSyncFailed(String id);

  /// Marks a locally saved note as synchronized.
  Future<void> markSynced(String id);

  /// Pins or unpins a note.
  Future<void> setPinned(String id, bool value);

  /// Stars or unstars a note.
  Future<void> setFavorite(String id, bool value);

  /// Archives or unarchives a note.
  Future<void> setArchived(String id, bool value);

  /// Sets (or clears, when null) the note card color.
  Future<void> setColor(String id, int? color);

  /// Assigns a category (or clears it when null).
  Future<void> setCategory(String id, String? categoryId);

  /// Sets (or clears, when null) the note reminder time.
  Future<void> setReminder(String id, DateTime? at);

  /// Soft deletes a note and queues a delete operation for synchronization.
  Future<void> softDelete(String id);

  /// Restores a trashed note.
  Future<void> restore(String id);

  /// Permanently removes a tombstoned note.
  Future<void> purge(String id);

  /// Permanently removes every trashed note.
  Future<int> emptyTrash();

  /// Returns the notes that are still pending synchronization.
  Future<List<Note>> getPendingNotes();
}
