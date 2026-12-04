import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/sync_status.dart';
import 'package:note_link/domain/repositories/note_repository.dart';

/// In-memory NoteRepository for tests.
class FakeNoteRepository implements NoteRepository {
  final Map<String, Note> _notes = <String, Note>{};

  @override
  Stream<List<Note>> watchActiveNotes() => Stream<List<Note>>.value(activeNotes);

  @override
  Stream<List<Note>> watchArchivedNotes() => Stream<List<Note>>.value(archivedNotes);

  @override
  Stream<List<Note>> watchDeletedNotes() => Stream<List<Note>>.value(trashedNotes);

  @override
  Stream<List<Note>> watchAllNotes() => Stream<List<Note>>.value(allNotes);

  List<Note> get activeNotes => _notes.values
      .where((n) => !n.isDeleted && !n.isArchived)
      .toList();
  List<Note> get archivedNotes =>
      _notes.values.where((n) => !n.isDeleted && n.isArchived).toList();
  List<Note> get trashedNotes => _notes.values.where((n) => n.isDeleted).toList();
  List<Note> get allNotes => _notes.values.toList();

  @override
  Future<Note?> getNote(String id) async => _notes[id];

  @override
  Future<void> save(Note note) async {
    _notes[note.id] = note;
  }

  @override
  Future<void> markSyncFailed(String id) async {
    final Note? n = _notes[id];
    if (n != null) _notes[id] = n.copyWith(syncStatus: SyncStatus.failed);
  }

  @override
  Future<void> markSynced(String id) async {
    final Note? n = _notes[id];
    if (n != null) _notes[id] = n.copyWith(syncStatus: SyncStatus.synced);
  }

  @override
  Future<void> setPinned(String id, bool value) async {
    final Note? n = _notes[id];
    if (n != null) _notes[id] = n.copyWith(isPinned: value, syncStatus: SyncStatus.pending);
  }

  @override
  Future<void> setFavorite(String id, bool value) async {
    final Note? n = _notes[id];
    if (n != null) {
      _notes[id] = n.copyWith(isFavorite: value, syncStatus: SyncStatus.pending);
    }
  }

  @override
  Future<void> setArchived(String id, bool value) async {
    final Note? n = _notes[id];
    if (n != null) {
      _notes[id] = n.copyWith(isArchived: value, syncStatus: SyncStatus.pending);
    }
  }

  @override
  Future<void> setColor(String id, int? color) async {
    final Note? n = _notes[id];
    if (n != null) {
      _notes[id] = n.copyWith(
        color: color,
        clearColor: color == null,
        syncStatus: SyncStatus.pending,
      );
    }
  }

  @override
  Future<void> setCategory(String id, String? categoryId) async {
    final Note? n = _notes[id];
    if (n != null) {
      _notes[id] = n.copyWith(
        categoryId: categoryId,
        clearCategory: categoryId == null,
        syncStatus: SyncStatus.pending,
      );
    }
  }

  @override
  Future<void> setReminder(String id, DateTime? at) async {
    final Note? n = _notes[id];
    if (n != null) {
      _notes[id] = n.copyWith(
        reminderAt: at,
        clearReminder: at == null,
        reminderNotified: false,
        syncStatus: SyncStatus.pending,
      );
    }
  }

  @override
  Future<void> softDelete(String id) async {
    final Note? n = _notes[id];
    if (n != null) _notes[id] = n.copyWith(isDeleted: true, syncStatus: SyncStatus.pending);
  }

  @override
  Future<void> restore(String id) async {
    final Note? n = _notes[id];
    if (n != null) {
      _notes[id] = n.copyWith(isDeleted: false, syncStatus: SyncStatus.pending);
    }
  }

  @override
  Future<void> purge(String id) async {
    _notes.remove(id);
  }

  @override
  Future<int> emptyTrash() async {
    final int count = trashedNotes.length;
    _notes.removeWhere((_, n) => n.isDeleted);
    return count;
  }

  @override
  Future<List<Note>> getPendingNotes() async {
    return _notes.values
        .where((n) => n.syncStatus != SyncStatus.synced || n.isDeleted)
        .toList(growable: false);
  }

  Note? note(String id) => _notes[id];
}
