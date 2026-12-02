import '../entities/note.dart';

/// Local persistence of notes.
abstract class NoteRepository {
  /// Emits the active (non deleted) notes, most recently updated first.
  Stream<List<Note>> watchActiveNotes();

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

  /// Soft deletes a note and queues a delete operation for synchronization.
  Future<void> softDelete(String id);

  /// Permanently removes a tombstoned note.
  Future<void> purge(String id);

  /// Returns the notes that are still pending synchronization.
  Future<List<Note>> getPendingNotes();
}
