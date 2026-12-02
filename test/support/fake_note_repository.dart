import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/sync_status.dart';
import 'package:note_link/domain/repositories/note_repository.dart';

/// In-memory NoteRepository for tests.
class FakeNoteRepository implements NoteRepository {
  final Map<String, Note> _notes = <String, Note>{};

  @override
  Stream<List<Note>> watchActiveNotes() => Stream<List<Note>>.value(activeNotes);

  @override
  Stream<List<Note>> watchAllNotes() => Stream<List<Note>>.value(allNotes);

  List<Note> get activeNotes => _notes.values.where((n) => !n.isDeleted).toList();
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
  Future<void> softDelete(String id) async {
    final Note? n = _notes[id];
    if (n != null) _notes[id] = n.copyWith(isDeleted: true, syncStatus: SyncStatus.pending);
  }

  @override
  Future<void> purge(String id) async {
    _notes.remove(id);
  }

  @override
  Future<List<Note>> getPendingNotes() async {
    return _notes.values
        .where((n) => n.syncStatus != SyncStatus.synced || n.isDeleted)
        .toList(growable: false);
  }

  Note? note(String id) => _notes[id];
}
