import 'package:drift/drift.dart';

import '../../domain/entities/note.dart';
import '../database/app_database.dart';
import 'notes_dao.dart';

/// Links between notes ("related notes").
class NoteLinksDao {
  NoteLinksDao(this.database, this.notesDao);

  final AppDatabase database;
  final NotesDao notesDao;

  /// Notes this note links to.
  Stream<List<Note>> watchLinkedNotes(String noteId) {
    final query = database.select(database.notes).join(<Join<HasResultSet, dynamic>>[
      innerJoin(database.noteLinks, database.noteLinks.linkedNoteId.equalsExp(database.notes.id)),
    ])
      ..where(database.noteLinks.noteId.equals(noteId) & database.notes.deletedAt.isNull());
    return query.watch().map(
          (List<TypedResult> rows) => rows
              .map((TypedResult row) => notesDao.noteFromRow(row.readTable(database.notes)))
              .toList(growable: false),
        );
  }

  /// Notes that link to this note (backlinks).
  Stream<List<Note>> watchBacklinks(String noteId) {
    final query = database.select(database.notes).join(<Join<HasResultSet, dynamic>>[
      innerJoin(database.noteLinks, database.noteLinks.noteId.equalsExp(database.notes.id)),
    ])
      ..where(database.noteLinks.linkedNoteId.equals(noteId) & database.notes.deletedAt.isNull());
    return query.watch().map(
          (List<TypedResult> rows) => rows
              .map((TypedResult row) => notesDao.noteFromRow(row.readTable(database.notes)))
              .toList(growable: false),
        );
  }

  Future<void> addLink(String noteId, String linkedNoteId) async {
    if (noteId == linkedNoteId) {
      return;
    }
    await database.into(database.noteLinks).insert(
          NoteLinksCompanion.insert(
            noteId: noteId,
            linkedNoteId: linkedNoteId,
            createdAt: Value<DateTime?>(DateTime.now()),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> removeLink(String noteId, String linkedNoteId) {
    return (database.delete(database.noteLinks)
          ..where(
            (l) => l.noteId.equals(noteId) & l.linkedNoteId.equals(linkedNoteId),
          ))
        .go();
  }

  /// Replaces the outgoing links of a note with [linkedNoteIds] (used by sync).
  Future<void> replaceLinks(String noteId, Iterable<String> linkedNoteIds) {
    return database.transaction(() async {
      await (database.delete(database.noteLinks)..where((l) => l.noteId.equals(noteId))).go();
      for (final String linkedId in linkedNoteIds.toSet()) {
        if (linkedId.isEmpty || linkedId == noteId) {
          continue;
        }
        await database.into(database.noteLinks).insert(
              NoteLinksCompanion.insert(
                noteId: noteId,
                linkedNoteId: linkedId,
                createdAt: Value<DateTime?>(DateTime.now()),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
    });
  }

  /// Removes every link pointing at, or from, a note (used when purging).
  Future<void> deleteForNote(String noteId) {
    return (database.delete(database.noteLinks)
          ..where((l) => l.noteId.equals(noteId) | l.linkedNoteId.equals(noteId)))
        .go();
  }
}
